// Local stand-ins for Gemini, Qdrant and the NABD backend, so the real n8n nodes can run without accounts.
// The model is scripted by marks such as [[assess]] in the patient's message. Its medical quality is NOT tested here.
import { createServer } from 'node:http';

const SIZE = 3072;
const json = (res, status, body, headers = {}) => { res.writeHead(status, { 'Content-Type': 'application/json', ...headers }); res.end(JSON.stringify(body)); };
async function read(req) { const parts = []; for await (const p of req) parts.push(p); return Buffer.concat(parts); }
function listen(port, handler) {
  return new Promise(done => {
    const server = createServer(async (req, res) => {
      try { await handler(req, res, new URL(req.url, 'http://x'), await read(req)); } catch (e) { json(res, 500, { error: { message: String(e.stack) } }); }
    });
    server.listen(port, '127.0.0.1', () => done(server));
  });
}

/** Similar words give similar vectors, so search really ranks passages. */
function embed(text) {
  const v = new Array(SIZE).fill(0);
  for (const word of String(text).toLowerCase().match(/[\p{L}\p{N}]+/gu) ?? ['']) {
    let h = 2166136261;
    for (const c of word) h = Math.imul(h ^ c.codePointAt(0), 16777619) >>> 0;
    v[h % SIZE] += 1;
  }
  const length = Math.hypot(...v) || 1;
  return v.map(x => x / length);
}

export const gemini = { requests: [], down: false, media: 'Blood pressure 150/95 is visible.' };
export const startGemini = port => listen(port, async (req, res, url, raw) => {
  if (url.pathname.startsWith('/upload/')) {
    if (url.searchParams.has('done')) return json(res, 200, { file: { name: 'files/1', uri: 'https://files/1', mimeType: 'audio/ogg', state: 'ACTIVE' } });
    return json(res, 200, {}, { 'x-goog-upload-url': `http://127.0.0.1:${port}/upload/v1beta/files?done=1` });
  }
  const body = raw.length ? JSON.parse(raw) : {};
  const action = url.pathname.split(':').pop();
  if (action === 'embedContent') return json(res, 200, { embedding: { values: embed(body.content.parts[0].text) } });
  if (action === 'batchEmbedContents') return json(res, 200, { embeddings: body.requests.map(r => ({ values: embed(r.content.parts[0].text) })) });
  if (!action.endsWith('enerateContent')) return json(res, 404, { error: { message: url.pathname } });
  gemini.requests.push(body);
  if (gemini.down) return json(res, 400, { error: { code: 400, message: 'Gemini is switched off for this test.' } });
  const parts = answer(body);
  const reply = { candidates: [{ content: { role: 'model', parts }, finishReason: 'STOP', index: 0 }], usageMetadata: { promptTokenCount: 1, candidatesTokenCount: 1, totalTokenCount: 2 } };
  if (action === 'streamGenerateContent') { res.writeHead(200, { 'Content-Type': 'text/event-stream' }); return res.end(`data: ${JSON.stringify(reply)}\r\n\r\n`); }
  json(res, 200, reply);
});

function answer(body) {
  const contents = body.contents ?? [];
  const all = contents.flatMap(c => c.parts);
  if (all.some(p => p.inlineData || p.fileData || p.inline_data || p.file_data)) return [{ text: gemini.media }];
  const system = JSON.stringify(body.systemInstruction ?? '') + JSON.stringify(contents);
  const text = all.map(p => p.text ?? '').join('\n');
  if (system.includes('responseForPatient')) {
    if (text.includes('[[bad-summary]]')) return [{ text: 'not json' }];
    const dose = text.includes('[[dose-summary]]') ? ' Take 500 mg of metformin twice a day.' : '';
    return [{ text: '```json\n' + JSON.stringify({
      overview: 'ملخص المحادثة', preliminaryAssessment: 'تقييم مبدئي', responseForPatient: `Please rest and see a doctor.${dose}`,
      symptoms: ['headache'], medicalHistory: [], answers: ['two days'], measurements: ['150/95'], recommendations: ['rest'], warningSigns: [], urgency: 'routine',
    }) + '\n```' }];
  }
  const last = text.split('NEW PATIENT MESSAGE').pop();
  const say = o => [{ text: JSON.stringify({ kind: 'question', urgency: 'routine', warningSigns: [], ...o }) }];
  if (last.includes('[[bad-json]]')) return [{ text: 'You surely have diabetes.' }];
  if (last.includes('[[out-of-scope]]')) return say({ kind: 'out_of_scope', reply: 'This conversation covers one specialty only.' });
  if (last.includes('[[urgent]]')) return say({ urgency: 'emergency', reply: 'Keep waiting.', warningSigns: ['model saw danger'] });
  if (last.includes('[[unsupported]]')) return say({ kind: 'assessment', reply: 'You may have an illness I read about somewhere.', sources: [{ fileName: 'invented.pdf' }] });
  const found = all.find(p => p.functionResponse)?.functionResponse;
  const tool = body.tools?.[0]?.functionDeclarations?.[0]?.name;
  if (last.includes('[[search]]') || last.includes('[[assess]]') || last.includes('[[dose]]')) {
    if (!found) return [{ functionCall: { name: tool, args: { input: last.replace(/\[\[.*?\]\]/g, '').trim() } } }];
    const dose = last.includes('[[dose]]') ? ' Take 500 mg of metformin.' : '';
    return say({ kind: 'assessment', reply: `From the documents: ${JSON.stringify(found.response).slice(0, 3000)}${dose}` });
  }
  return say({ reply: 'When did the symptoms start?' });
}

export const qdrant = { collections: new Map(), searches: [] };
const matches = (filter, payload) => {
  const one = f => f.key.split('.').reduce((o, k) => o?.[k], payload) === f.match.value;
  return (filter?.must ?? []).every(one) && !(filter?.must_not ?? []).some(one);
};
export const startQdrant = port => listen(port, async (req, res, url, raw) => {
  const body = raw.length ? JSON.parse(raw) : {};
  const ok = result => json(res, 200, { result, status: 'ok', time: 0 });
  if (req.headers['api-key'] !== 'test-qdrant-key') return json(res, 403, { status: { error: 'forbidden' } });
  if (url.pathname === '/') return json(res, 200, { title: 'qdrant', version: '1.15.0' });
  const [, , name, rest = '', action = ''] = url.pathname.split('/');
  if (!name) return ok({ collections: [...qdrant.collections.keys()].map(n => ({ name: n })) });
  const c = qdrant.collections.get(name);
  if (!rest && req.method === 'PUT') {
    if (c) return json(res, 409, { status: { error: `Collection ${name} already exists` } });
    qdrant.collections.set(name, { points: new Map(), indexes: new Set(), size: body.vectors.size });
    return ok(true);
  }
  if (rest === 'exists') return ok({ exists: !!c });
  if (!c) return json(res, 404, { status: { error: `Collection ${name} does not exist` } });
  if (!rest) return ok({ status: 'green', config: { params: { vectors: { size: c.size, distance: 'Cosine' } } }, points_count: c.points.size });
  try {
    if (rest === 'index') { c.indexes.add(body.field_name); return ok({ status: 'completed' }); }
    const missing = [...(body.filter?.must ?? []), ...(body.filter?.must_not ?? [])].find(f => !c.indexes.has(f.key));
    if (missing) return json(res, 400, { status: { error: `Index required but not found for "${missing.key}"` } });
    const hits = () => [...c.points.values()].filter(p => matches(body.filter, p.payload));
    if (rest === 'points' && req.method === 'PUT') {
      for (const p of body.points) { if (p.vector.length !== c.size) throw Object.assign(new Error('wrong vector size'), { status: 400 }); c.points.set(p.id, p); }
      return ok({ status: 'completed' });
    }
    if (action === 'count') return ok({ count: hits().length });
    if (action === 'delete') { for (const p of hits()) c.points.delete(p.id); return ok({ status: 'completed' }); }
    if (action === 'search' || action === 'query') {
      const vector = body.vector ?? body.query;
      qdrant.searches.push({ collection: name, filter: body.filter });
      const ranked = hits().map(p => ({ id: p.id, version: 1, payload: p.payload, score: p.vector.reduce((s, x, i) => s + x * vector[i], 0) })).sort((a, b) => b.score - a.score).slice(0, body.limit);
      return ok(action === 'query' ? { points: ranked } : ranked);
    }
  } catch (e) { return json(res, e.status ?? 500, { status: { error: e.message } }); }
  json(res, 404, { status: { error: url.pathname } });
});

export const backend = { calls: [] };
export const startBackend = port => listen(port, async (req, res, url, raw) => {
  backend.calls.push({ path: url.pathname, secret: req.headers['x-nabd-webhook-secret'], key: req.headers['idempotency-key'], body: JSON.parse(raw) });
  json(res, 200, { ok: true });
});
