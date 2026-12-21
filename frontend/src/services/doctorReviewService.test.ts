import { describe, expect, it } from 'vitest';
import { fromServerReview, type ServerReview } from './doctorReviewService';

const server: ServerReview = {
  conversationId: 'cv1', patientId: 'p1', patientNameEn: 'Mona Ali', patientNameAr: 'منى علي', specialtyKey: 'cardiology',
  status: 'edited', urgency: 'routine', isEmergency: false, endedAt: '2026-12-21T10:00:00Z', hasAiSummary: true,
  summary: 'Tired for two weeks', assessment: 'Possible anaemia', aiResponse: 'Rest and drink water.',
  recommendations: ['Blood count'], warningSigns: ['Fainting'], editedResponse: 'Please have a blood test.',
  decision: { action: 'edit_ai_response', doctorId: 'd1', at: '2026-12-21T11:00:00Z', reason: null },
  appointmentId: null, acknowledgedAt: null, rowVersion: 'AAAAAAAAB9E=',
  messages: [{ id: 'm1', role: 'patient', kind: 'text', text: 'I am tired', attachment: null, sentAt: '2026-12-21T09:59:00Z' }],
  sources: [{ fileName: 'guide.pdf', excerpt: 'A passage' }],
};

describe('doctorReviewService', () => {
  it('reads the server’s review item, keeping the AI response and the doctor’s text apart', () => {
    const c = fromServerReview(server);
    expect(c).toMatchObject({
      id: 'cv1', conversationId: 'cv1', state: 'edited', createdAt: server.endedAt, summary: 'Tired for two weeks',
      assessment: 'Possible anaemia', draft: 'Rest and drink water.', editedResponse: 'Please have a blood test.',
      decision: { action: 'edit', doctorId: 'd1' }, rowVersion: 'AAAAAAAAB9E=',
      sources: [{ specialty: 'cardiology', fileName: 'guide.pdf', excerpt: 'A passage' }],
    });
    expect(c.messages).toHaveLength(1);
    expect(fromServerReview({ ...server, decision: { ...server.decision!, action: 'request_patient_appointment', reason: 'Exam' } }).decision)
      .toMatchObject({ action: 'request-appointment', reason: 'Exam' });
  });
});
