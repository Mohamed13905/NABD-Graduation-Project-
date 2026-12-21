import { ApiError, type CaseState, type ReviewAction, type ReviewCase } from '../types';

const NEXT: Record<ReviewAction, CaseState> = {
  confirm: 'confirmed',
  edit: 'edited',
  'request-appointment': 'appointment_required',
};

/** Returns the reviewed case, or throws. The AI response in `draft` is never changed. */
export function applyCaseAction(
  c: ReviewCase,
  action: ReviewAction,
  opts: { doctorId: string; rowVersion: string; text?: string; at: string },
): ReviewCase {
  if (c.rowVersion !== opts.rowVersion) throw new ApiError(409, 'Another doctor has updated this case. Reload and try again.');
  if (c.state !== 'pending_doctor_review') throw new ApiError(409, 'This case has already been reviewed.');
  const text = opts.text?.trim() ?? '';
  if (action === 'confirm' && !c.draft.trim()) throw new ApiError(400, 'There is no AI response to confirm. Edit it instead.');
  if (action === 'edit' && (!text || text === c.draft.trim())) throw new ApiError(400, 'Change the response before sending it.');
  if (action === 'request-appointment' && !text) throw new ApiError(400, 'Give a reason for the appointment.');
  return {
    ...c,
    state: NEXT[action],
    editedResponse: action === 'edit' ? text : undefined,
    decision: { action, doctorId: opts.doctorId, at: opts.at, reason: action === 'request-appointment' ? text : undefined },
    rowVersion: String(Number(c.rowVersion) + 1),
    audit: [...c.audit, { at: opts.at, actorId: opts.doctorId, action }],
  };
}

/** The only text a patient may see for a case. */
export function releasedText(c: ReviewCase): string | undefined {
  if (c.state === 'confirmed') return c.draft || undefined;
  if (c.state === 'edited') return c.editedResponse;
  return undefined;
}

const RANK = { emergency: 0, urgent: 1, routine: 2 } as const;

/** Waiting cases first, most urgent then oldest. */
export const byPriority = (a: ReviewCase, b: ReviewCase) =>
  Number(a.state !== 'pending_doctor_review') - Number(b.state !== 'pending_doctor_review') || RANK[a.urgency] - RANK[b.urgency] || a.createdAt.localeCompare(b.createdAt);
