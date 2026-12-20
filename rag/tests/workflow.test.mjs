// Imports the workflow into a real n8n and calls its webhooks. Gemini, Qdrant and NABD are local stand-ins.
// Run: N8N_BIN=<path to n8n/bin/n8n> node --test rag/tests/workflow.test.mjs
import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { randomBytes, randomUUID } from 'node:crypto';
import { mkdtempSync, readFileSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { after, before, test } from 'node:test';
import { backend, gemini, qdrant, startBackend, startGemini, startQdrant } from './stand-ins.mjs';

const PORT = 5799, GEMINI = 5801, QDRANT = 5802, BACKEND = 5803;
const N8N = `http://127.0.0.1:${PORT}`;
const CALLBACK = `http://127.0.0.1:${BACKEND}/api/webhooks/n8n`;
const SECRET = randomBytes(24).toString('hex');
const HEART = { specialtyId: randomUUID(), specialtyName: 'Cardiology', qdrantCollectionName: 'nabd_cardiology' };
const SKIN = { specialtyId: randomUUID(), specialtyName: 'Dermatology', qdrantCollectionName: 'nabd_dermatology' };
// Never written in the workflow file. It stands for a specialty an admin adds later.
const EYES = { specialtyId: randomUUID(), specialtyName: 'Ophthalmology', qdrantCollectionName: 'nabd_ophthalmology' };
let n8n, servers, cookie = '';
const log = [];

async function rest(method, path, body) {
  const r = await fetch(`${N8N}/rest${path}`, { method, headers: { 'Content-Type': 'application/json', cookie, 'browser-id': 'nabd-test' }, body: body && JSON.stringify(body) });
  const set = r.headers.getSetCookie().map(c => c.split(';')[0]).join('; ');
  if (set) cookie = set;
  const text = await r.text();
  if (!r.ok) throw new Error(`${method} ${path}: ${r.status} ${text.slice(0, 600)}`);
  return JSON.parse(text).data;
}
async function until(check, what, seconds = 60) {
  for (let i = 0; i < seconds * 5; i++) { const value = await check(); if (value) return value; await new Promise(r => setTimeout(r, 200)); }
  throw new Error(`Timed out: ${what}\n${log.slice(-30).join('')}`);
}
async function call(path, body, secret = SECRET) {
  const r = await fetch(`${N8N}/webhook/nabd/${path}`, { method: 'POST', headers: { 'Content-Type': 'application/json', ...(secret && { 'X-NABD-Webhook-Secret': secret }) }, body: JSON.stringify(body) });
  const text = await r.text();
  let json; try { json = JSON.parse(text); } catch { json = { text }; }
  return { ...json, http: r.status };
}
const conversation = (specialty, patientId = randomUUID()) => ({ conversationId: randomUUID(), patientId, ...specialty, language: 'en' });
const say = (c, message, more) => call('chat', { ...c, messageId: randomUUID(), message, ...more });
const end = (c, more) => call('end-conversation', { conversationId: c.conversationId, patientId: c.patientId, specialtyId: c.specialtyId, specialtyName: c.specialtyName, language: c.language, ...more });
const review = (c, action, more) => call('doctor-review', { conversationId: c.conversationId, patientId: c.patientId, specialtyId: c.specialtyId, doctorId: randomUUID(), action, ...more });

/** The smallest PDF that holds real text. */
function pdf(text) {
  const lines = text.match(/.{1,80}(\s|$)/g).map(l => `(${l.trim().replace(/[()\\]/g, '\\$&')}) Tj T*`).join('\n');
  const stream = `BT /F1 11 Tf 14 TL 40 780 Td\n${lines}\nET`;
  const objects = ['<< /Type /Catalog /Pages 2 0 R >>', '<< /Type /Pages /Kids [3 0 R] /Count 1 >>',
    '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] /Contents 4 0 R /Resources << /Font << /F1 5 0 R >> >> >>',
    `<< /Length ${stream.length} >>\nstream\n${stream}\nendstream`, '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>'];
  let out = '%PDF-1.4\n';
  const offsets = objects.map((o, i) => { const at = out.length; out += `${i + 1} 0 obj\n${o}\nendobj\n`; return at; });
  const xref = out.length;
  out += `xref\n0 6\n0000000000 65535 f \n${offsets.map(o => `${String(o).padStart(10, '0')} 00000 n \n`).join('')}trailer << /Size 6 /Root 1 0 R >>\nstartxref\n${xref}\n%%EOF`;
  return Buffer.from(out, 'latin1').toString('base64');
}
const load = (specialty, documentId, text) => call('ingest', { ...specialty, file: { documentId, fileName: `${documentId}.pdf`, base64: pdf(text) } });

before(async () => {
  servers = await Promise.all([startGemini(GEMINI), startQdrant(QDRANT), startBackend(BACKEND)]);
  const home = mkdtempSync(join(tmpdir(), 'nabd-n8n-'));
  n8n = spawn(process.execPath, [process.env.N8N_BIN, 'start'], { env: {
    ...process.env, N8N_USER_FOLDER: home, N8N_PORT: String(PORT), N8N_LISTEN_ADDRESS: '127.0.0.1', N8N_RUNNERS_BROKER_PORT: '5798', N8N_DIAGNOSTICS_ENABLED: 'false',
    N8N_VERSION_NOTIFICATIONS_ENABLED: 'false', N8N_TEMPLATES_ENABLED: 'false', N8N_PERSONALIZATION_ENABLED: 'false', N8N_SECURE_COOKIE: 'false',
    N8N_PAYLOAD_SIZE_MAX: '16', N8N_LOG_LEVEL: 'info',
  } });
  for (const stream of [n8n.stdout, n8n.stderr]) stream.on('data', d => log.push(String(d)));
  await until(() => fetch(`${N8N}/healthz/readiness`).then(r => r.ok, () => false), 'n8n did not start', 120);
  await until(() => rest('POST', '/owner/setup', { email: 'test@example.com', firstName: 'T', lastName: 'T', password: `A1${randomBytes(12).toString('hex')}` }).catch(e => { if (/ 40[0-9] /.test(e.message)) throw e; }), 'owner setup');

  // Like a person would: credentials get their own new ids, and the workflow finds them by name.
  for (const [name, type, data] of [
    ['NABD webhook secret', 'httpHeaderAuth', { name: 'X-NABD-Webhook-Secret', value: SECRET }],
    ['NABD Gemini', 'googlePalmApi', { host: `http://127.0.0.1:${GEMINI}`, apiKey: 'test' }],
    ['NABD Qdrant', 'qdrantApi', { qdrantUrl: `http://127.0.0.1:${QDRANT}`, apiKey: 'test-qdrant-key' }],
  ]) await rest('POST', '/credentials', { name, type, data });

  const workflow = JSON.parse(readFileSync(new URL('../workflows/Final_RAG_NABD.json', import.meta.url), 'utf8'));
  const node = name => workflow.nodes.find(n => n.name === name);
  node('NABD Settings').parameters.assignments.assignments[0].value = `http://127.0.0.1:${QDRANT}`;
  // Google sign-in cannot be faked, so only these two nodes are replaced. Everything around them is the real file.
  const fake = (name, jsCode) => Object.assign(node(name), { type: 'n8n-nodes-base.code', typeVersion: 2, parameters: { jsCode }, credentials: undefined });
  fake('Search files and folders', `return [
    { json: { id: 'drive-1', name: 'eyes.pdf', mimeType: 'application/pdf' } }, { json: { id: 'drive-1', name: 'eyes.pdf', mimeType: 'application/pdf' } },
    { json: { id: 'notes', name: 'notes.txt', mimeType: 'text/plain' } }, { json: { id: 'drive-bad', name: 'broken.pdf', mimeType: 'application/pdf' } }];`);
  fake('Download file', `const f = $input.first().json; if (f.documentId === 'drive-bad') throw new Error('Download failed');
    return [{ json: f, binary: { data: { data: '${pdf('MARKER-EYES Dry eyes improve with regular breaks from screens.')}', mimeType: 'application/pdf', fileName: 'eyes.pdf' } } }];`);
  const wait = node('Wait Between Files').parameters;
  assert.match(wait.amount, /65/);
  wait.amount = wait.amount.replace('65', '1');

  const saved = await rest('POST', '/workflows', workflow);
  await rest('POST', `/workflows/${saved.id}/run`, { workflowData: saved, triggerToStartFrom: { name: 'When clicking ‘Execute workflow’' }, startNodes: [] });
  const me = await rest('GET', '/projects/personal');
  await until(async () => (await rest('GET', `/projects/${me.id}/data-tables`)).data.some(t => t.name === 'NABD_MEMORY'), 'the MEMORY table', 20);
  await rest('POST', `/workflows/${saved.id}/activate`, { versionId: saved.versionId, name: '', description: '' });
  await until(async () => (await call('chat', {})).http === 400, 'the webhooks', 20);

  const [heart, skin, eyes] = await Promise.all([
    load(HEART, 'heart-guide', 'MARKER-HEART High blood pressure: cut down on salt, measure the pressure at home and see a doctor if it stays high.'),
    load(SKIN, 'skin-guide', 'MARKER-SKIN Eczema rash: keep the skin moist and avoid strong soap. High blood pressure is not a skin condition.'),
    call('ingest', EYES),
  ]);
  assert.deepEqual([heart.http, heart.stored, skin.http, skin.stored, eyes.http, eyes.stored], [200, 1, 200, 1, 200, 0], JSON.stringify({ heart, skin, eyes }));
}, { timeout: 170_000 });

after(async () => {
  if (process.env.N8N_TEST_LOG) writeFileSync(process.env.N8N_TEST_LOG, log.join(''));
  n8n?.kill();
  for (const s of servers ?? []) { s.close(); s.closeAllConnections(); }
});

test('1. Specialty isolation', async () => {
  for (const [own, marker, foreign] of [[HEART, 'MARKER-HEART', 'MARKER-SKIN'], [SKIN, 'MARKER-SKIN', 'MARKER-HEART']]) {
    const from = qdrant.searches.length;
    const r = await say(conversation(own), '[[assess]] high blood pressure and eczema rash');
    assert.deepEqual([r.http, r.kind], [200, 'assessment'], JSON.stringify(r));
    assert.ok(r.reply.includes(marker) && !r.reply.includes(foreign));
    assert.ok(r.sources.length > 0 && r.sources.every(s => s.specialtyId === own.specialtyId && s.fileName.endsWith('-guide.pdf')));
    const searches = qdrant.searches.slice(from);
    assert.ok(searches.length > 0 && searches.every(s => s.collection === own.qdrantCollectionName && s.filter.must[0].match.value === own.specialtyId));
  }
  // Even with the wrong collection name, the filter on the specialty returns nothing from another specialty.
  const crossed = await say(conversation({ ...HEART, qdrantCollectionName: SKIN.qdrantCollectionName }), '[[assess]] eczema rash');
  assert.deepEqual([crossed.kind, crossed.sources.length], ['no_knowledge', 0]);
  assert.ok(!JSON.stringify(crossed).includes('MARKER'));
  // A passage with the wrong tag inside the right collection is filtered out as well.
  const points = qdrant.collections.get(HEART.qdrantCollectionName).points;
  const stray = structuredClone([...points.values()][0]);
  stray.payload.metadata.specialtyId = SKIN.specialtyId; stray.payload.content = 'MARKER-STRAY high blood pressure';
  points.set('stray', { ...stray, id: 'stray' });
  assert.ok(!JSON.stringify(await say(conversation(HEART), '[[assess]] high blood pressure')).includes('MARKER-STRAY'));
  const refused = await load(HEART, 'more', 'More text');
  assert.deepEqual([refused.http, refused.error.code], [409, 'specialty.collection_in_use']);
  points.delete('stray');
  assert.equal((await load(SKIN.specialtyId ? { ...SKIN, qdrantCollectionName: HEART.qdrantCollectionName } : SKIN, 'x', 'Wrong place')).error.code, 'specialty.collection_in_use');
});

test('2. Specialty switching', async () => {
  const c = conversation(HEART);
  assert.equal((await say(c, 'I have a headache')).kind, 'question');
  const asked = gemini.requests.length;
  for (const change of [SKIN, { specialtyId: SKIN.specialtyId }, { qdrantCollectionName: SKIN.qdrantCollectionName }]) {
    const r = await say({ ...c, ...change }, 'and my skin?');
    assert.deepEqual([r.http, r.error.code], [409, 'conversation.specialty_locked']);
    assert.match(r.error.message, /start a new conversation/);
  }
  assert.equal(gemini.requests.length, asked, 'the AI must not be asked');
  const outside = await say(c, '[[out-of-scope]] my skin is red');
  assert.deepEqual([outside.http, outside.kind, outside.sources.length], [200, 'out_of_scope', 0]);
  assert.equal((await say(conversation(SKIN, c.patientId), 'my skin is red')).http, 200);
  const prompt = JSON.stringify(gemini.requests.at(-1));
  assert.ok(prompt.includes('Dermatology') && !prompt.includes('Cardiology'));
});

test('3. Conversation isolation', async () => {
  const patient = randomUUID();
  const chats = [conversation(HEART, patient), conversation(HEART, patient), conversation(SKIN, patient), conversation(HEART)];
  await Promise.all(chats.map((c, i) => say(c, `My private note is SECRET-${i}`)));
  for (const [i, c] of chats.entries()) {
    await say(c, `What did I say? ASK-${i}`);
    const seen = JSON.stringify(gemini.requests.find(r => JSON.stringify(r).includes(`ASK-${i}`)));
    assert.ok(seen.includes(`SECRET-${i}`), 'the conversation remembers its own messages');
    for (const j of [0, 1, 2, 3]) if (j !== i) assert.ok(!seen.includes(`SECRET-${j}`), `chat ${i} saw chat ${j}`);
  }
  // A repeated message returns the same answer and is neither stored nor asked twice.
  const c = chats[0];
  const twice = { ...c, messageId: randomUUID(), message: 'A repeated message' };
  const first = await call('chat', twice), asked = gemini.requests.length;
  assert.deepEqual(await call('chat', twice), first);
  assert.equal(gemini.requests.length, asked);
  assert.equal((await end(c)).transcript.filter(l => l.text === 'A repeated message').length, 1);
});

test('4. End conversation', async () => {
  const c = conversation(HEART);
  assert.equal((await end(c)).error.code, 'conversation.empty');
  await say(c, 'Headache for two days, {curly} "quotes" and 150/95');
  await say(c, '[[assess]] high blood pressure');
  const r = await end(c);
  assert.deepEqual([r.status, r.event, r.hasAiSummary, r.specialtyName, r.patientId], ['pending_doctor_review', 'conversation_ended', true, 'Cardiology', c.patientId], JSON.stringify(r));
  assert.deepEqual(r.transcript.map(l => l.role), ['patient', 'assistant', 'patient', 'assistant']);
  assert.ok(r.transcript.every(l => !Number.isNaN(Date.parse(l.at))) && r.transcript[0].text.includes('{curly}'));
  assert.ok(r.symptoms.length && r.measurements.length && r.responseForPatient && r.sources.length && r.patientMessage.en && r.endedAt);
  const late = await say(c, 'One more thing');
  assert.deepEqual([late.status, late.error.code], ['pending_doctor_review', 'conversation.ended']);
  const asked = gemini.requests.length;
  assert.deepEqual(await end(c), r, 'ending twice gives the same review item');
  assert.equal(gemini.requests.length, asked);

  // With a callback, the patient gets an answer at once and NABD gets the review item afterwards.
  const d = conversation(HEART);
  await say(d, 'Headache');
  const fast = await end(d, { callbackUrl: `${CALLBACK}/case-summary` });
  assert.deepEqual([fast.status, fast.patientMessage.en.startsWith('Your conversation has ended.')], ['pending_doctor_review', true]);
  const sent = await until(() => backend.calls.find(x => x.body.conversationId === d.conversationId), 'the callback', 15);
  assert.deepEqual([sent.path, sent.secret, sent.body.hasAiSummary, !!sent.key], ['/api/webhooks/n8n/case-summary', SECRET, true, true]);

  // Without a usable AI summary, the doctor still gets the transcript, and a retry can repair it.
  const e = conversation(HEART);
  await say(e, '[[bad-summary]] Headache');
  const bare = await end(e);
  assert.deepEqual([bare.status, bare.hasAiSummary, bare.transcript.length], ['pending_doctor_review', false, 2]);
  assert.equal((await review(e, 'confirm_ai_response')).error.code, 'review.no_ai_response');
  const own = await end(e, { transcript: [{ role: 'patient', text: 'Headache from NABD', at: '2026-12-20T10:00:00Z' }] });
  assert.deepEqual([own.hasAiSummary, own.transcript[0].text], [true, 'Headache from NABD']);
  const f = conversation(HEART);
  await say(f, '[[dose-summary]] Headache');
  const dosed = await end(f);
  assert.deepEqual([dosed.safetyFilterApplied, dosed.responseForPatient], [true, '']);
});

async function ended() { const c = conversation(HEART); await say(c, 'I have a headache'); return [c, await end(c)]; }

test('5. Doctor confirmation', async () => {
  const open = conversation(HEART);
  await say(open, 'Headache');
  assert.equal((await review(open, 'confirm_ai_response')).error.code, 'review.not_pending');
  const [c, item] = await ended();
  const doctorId = randomUUID();
  const r = await review(c, 'confirm_ai_response', { doctorId, callbackUrl: `${CALLBACK}/review` });
  assert.equal(r.status, 'confirmed');
  assert.equal(r.patientNotification.messageEn, 'Your conversation has been reviewed by the doctor. The doctor has confirmed the information and guidance provided by NABD AI.');
  assert.deepEqual([r.patientNotification.response, r.record.originalAiResponse, r.record.doctorId], [item.responseForPatient, item.responseForPatient, doctorId]);
  assert.ok(Date.parse(r.record.reviewedAt));
  const sent = await until(() => backend.calls.find(x => x.path.endsWith('/review')), 'the callback', 15);
  assert.equal(sent.body.status, 'confirmed');
  assert.deepEqual(await review(c, 'confirm_ai_response', { doctorId }), { ...r, status: 'confirmed' });
  assert.equal((await review(c, 'edit_ai_response', { editedResponse: 'Too late' })).error.code, 'review.already_decided');
  assert.equal((await end(c)).error.code, 'review.already_decided');
});

test('6. Doctor editing', async () => {
  const [c, item] = await ended();
  assert.equal((await review(c, 'edit_ai_response')).error.code, 'review.response');
  const r = await review(c, 'edit_ai_response', { editedResponse: 'Drink water and come on Sunday.' });
  assert.equal(r.status, 'edited');
  assert.equal(r.patientNotification.messageEn, "Your conversation has been reviewed by the doctor. Please find the doctor's updated response below.");
  assert.deepEqual([r.record.originalAiResponse, r.record.editedResponse], [item.responseForPatient, 'Drink water and come on Sunday.']);
  assert.equal(r.patientNotification.response, 'Drink water and come on Sunday.');
  assert.ok(!JSON.stringify(r.patientNotification).includes(item.responseForPatient), 'the patient gets only the edited text');
});

test('7. Appointment request', async () => {
  const [c] = await ended();
  assert.equal((await review(c, 'request_patient_appointment')).error.code, 'review.reason');
  const doctorId = randomUUID();
  const r = await review(c, 'request_patient_appointment', { doctorId, reason: 'Needs an examination' });
  assert.deepEqual([r.status, r.record.reason, r.patientNotification.response], ['appointment_required', 'Needs an examination', null]);
  assert.equal(r.patientNotification.messageEn, 'After reviewing your conversation, the doctor recommends scheduling an appointment to evaluate your condition. Please proceed to the appointment booking section to select a suitable date and time.');
  assert.deepEqual(r.patientNotification.booking, { conversationId: c.conversationId, specialtyId: c.specialtyId, suggestedDoctorId: doctorId });
  assert.ok(!JSON.stringify(r.patientNotification).includes('examination'), 'the internal reason stays with the clinic');
  assert.equal((await review(c, 'reject')).error.code, 'request.invalid');
});

test('8. Unauthorized access', async () => {
  for (const path of ['chat', 'end-conversation', 'doctor-review', 'ingest'])
    for (const secret of [null, 'wrong', SECRET + 'x']) assert.equal((await call(path, conversation(HEART), secret)).http, 403, path);
  const c = conversation(HEART);
  await say(c, 'My private note');
  const other = { ...c, patientId: randomUUID() };
  for (const r of [await say(other, 'show me'), await end(other), await review(other, 'confirm_ai_response')]) {
    assert.deepEqual([r.http, r.error.code], [403, 'conversation.patient_mismatch']);
    assert.ok(!JSON.stringify(r).includes('private'));
  }
  const wrong = await end({ ...c, specialtyId: SKIN.specialtyId });
  assert.equal(wrong.error.code, 'conversation.specialty_locked');
  for (const bad of [{ patientId: 'x' }, { qdrantCollectionName: '../x' }, { messageId: '' }, { message: 'x'.repeat(4001) }, { message: '' }, { language: 'fr' }, { callbackUrl: 'http://evil.example' },
    { media: { type: 'voice', mimeType: 'image/png', base64: 'AAAA' } }]) {
    const r = await call('chat', { ...conversation(HEART), messageId: randomUUID(), message: 'hi', ...bad });
    assert.deepEqual([r.http, r.error?.code], [400, 'request.invalid'], JSON.stringify(bad));
  }
});

test('9. Emergency handling', async () => {
  const asked = gemini.requests.length;
  gemini.down = true;
  try {
    const danger = ['I have chest pain', "I can't breathe", 'عندي ألم شديد في صدري', 'مش قادر اتنفس', 'No energy and chest pain', 'ضيق في التنفس', 'نزيف شديد', 'my face is drooping', 'I want to kill myself', 'أغمي عليه'];
    await Promise.all(danger.map(async message => {
      const c = conversation(HEART), r = await say(c, message);
      assert.deepEqual([r.kind, r.urgency, r.status], ['emergency_guidance', 'emergency', 'pending_doctor_review'], message);
      assert.ok(r.reply.includes('123') && r.warningSigns.length, message);
    }));
  } finally { gemini.down = false; }
  assert.equal(gemini.requests.length, asked, 'the advice does not wait for the AI');
  for (const message of ['No chest pain, only a cough', 'ليس لدي ضيق في التنفس', 'معنديش وجع في صدري', 'my chest is fine']) assert.equal((await say(conversation(HEART), message)).kind, 'question', message);

  const c = { ...conversation(HEART), language: 'ar' };
  const r = await say(c, 'عندي ألم في الصدر');
  assert.match(r.reply, /الإسعاف على 123/);
  const next = await say(c, 'وماذا أفعل؟');
  assert.equal(next.error.code, 'conversation.ended');
  assert.match(next.error.message, /123/);
  const item = await end(c);
  assert.deepEqual([item.urgency, item.warningSigns], ['emergency', ['ألم في الصدر']]);

  const model = await say(conversation(HEART), '[[urgent]] something strange');
  assert.deepEqual([model.kind, model.reply.includes('Keep waiting'), model.warningSigns], ['emergency_guidance', false, ['model saw danger']]);
  assert.equal((await say(conversation(HEART), 'It was 190/125 today')).urgency, 'urgent');
});

test('Unsafe, invented or broken AI answers never reach the patient', async () => {
  const cases = { '[[unsupported]]': 'no_knowledge', '[[dose]] high blood pressure': 'no_knowledge' };
  for (const [message, kind] of Object.entries(cases)) {
    const r = await say(conversation(HEART), message);
    assert.deepEqual([r.kind, r.sources.length], [kind, 0], message);
    assert.ok(!/metformin|invented|somewhere/.test(JSON.stringify(r)), message);
  }
  assert.equal((await say(conversation(HEART), '[[dose]] I take 500 mg for high blood pressure')).kind, 'assessment');
  const c = conversation(HEART);
  const bad = await say(c, '[[bad-json]]');
  assert.deepEqual([bad.http, bad.error.code], [502, 'ai.invalid_reply']);
  const message = { ...c, messageId: randomUUID(), message: 'Are you there?' };
  gemini.down = true;
  const down = await call('chat', message).finally(() => { gemini.down = false; });
  assert.deepEqual([down.http, down.error.code], [502, 'ai.unavailable']);
  assert.equal((await call('chat', message)).kind, 'question', 'the same message works on a retry');
  assert.equal((await end(c)).transcript.filter(l => l.text === 'Are you there?').length, 1);
});

test('Voice notes, images and video stills are read before the AI answers', async () => {
  const c = conversation(HEART);
  for (const [type, mimeType] of [['voice', 'audio/ogg'], ['image', 'image/png'], ['video', 'image/jpeg']]) {
    const r = await say(c, `caption ${type}`, { media: { type, mimeType, base64: Buffer.from('file').toString('base64') } });
    assert.equal(r.kind, 'question', JSON.stringify(r));
    assert.ok(JSON.stringify(gemini.requests.at(-1)).includes(gemini.media));
  }
  assert.match((await end(c)).transcript[0].text, /VOICE - PATIENT[\s\S]*150\/95[\s\S]*caption voice/);
  gemini.media = 'I have chest pain';
  const r = await say(conversation(HEART), '', { media: { type: 'voice', mimeType: 'audio/ogg', base64: 'AAAA' } }).finally(() => { gemini.media = 'Nothing.'; });
  assert.equal(r.kind, 'emergency_guidance');
});

test('Documents load into one specialty, replace their earlier version and report failures', async () => {
  assert.equal((await say(conversation(EYES), '[[assess]] dry eyes')).kind, 'no_knowledge', 'a specialty without documents makes no claims');
  await load(SKIN, 'leaflet', 'OLD-TEXT acne advice');
  const again = await load(SKIN, 'leaflet', 'NEW-TEXT acne advice');
  assert.equal(again.stored, 1, JSON.stringify(again));
  const stored = JSON.stringify([...qdrant.collections.get(SKIN.qdrantCollectionName).points.values()].map(p => p.payload));
  assert.ok(stored.includes('NEW-TEXT') && !stored.includes('OLD-TEXT'));
  const unprepared = conversation({ specialtyId: randomUUID(), specialtyName: 'New', qdrantCollectionName: 'nabd_new' });
  assert.equal((await say(unprepared, '[[assess]] anything')).error?.code, 'ai.unavailable', 'a failed search is not called missing knowledge');
  const broken = await call('ingest', { ...SKIN, file: { documentId: 'b', fileName: 'b.pdf', base64: Buffer.from('%PDF-1.4 broken').toString('base64') } });
  assert.deepEqual([broken.http, broken.failed], [422, 1], JSON.stringify(broken));
  assert.equal((await call('ingest', { ...SKIN, driveFolderId: 'folder' })).error.code, 'request.invalid');

  const sync = async () => {
    const before = backend.calls.length;
    const r = await call('ingest', { ...EYES, driveFolderId: 'folder', callbackUrl: `${CALLBACK}/ingestion` });
    assert.deepEqual([r.http, r.accepted], [202, true]);
    return (await until(() => backend.calls.slice(before).find(x => x.path.endsWith('/ingestion')), 'the report', 20)).body;
  };
  const one = await sync();
  assert.deepEqual([one.stored, one.skipped, one.failed], [1, 0, 1], JSON.stringify(one));
  const two = await sync();
  assert.deepEqual([two.stored, two.skipped, two.failed], [0, 1, 1], JSON.stringify(two));
  assert.ok((await say(conversation(EYES), '[[assess]] dry eyes')).reply.includes('MARKER-EYES'));
});
