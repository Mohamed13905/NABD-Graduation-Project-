import { ApiError, type CaseState, type ReviewCase } from '../types';

export type CaseAction = 'claim' | 'approve' | 'release-edited' | 'request-appointment' | 'reject';

const RELEASE: Record<Exclude<CaseAction, 'claim'>, CaseState> = {
  approve: 'Approved',
  'release-edited': 'ApprovedWithEdits',
  'request-appointment': 'AppointmentRequested',
  reject: 'Rejected',
};

/** Returns the next case, or throws. The original draft is never changed. */
export function applyCaseAction(
  c: ReviewCase,
  action: CaseAction,
  opts: { doctorId: string; rowVersion: number; text?: string; at: string },
): ReviewCase {
  if (c.rowVersion !== opts.rowVersion) throw new ApiError(409, 'Another doctor has updated this case. Reload and try again.');
  const next: ReviewCase = {
    ...c,
    rowVersion: c.rowVersion + 1,
    audit: [...c.audit, { at: opts.at, actorId: opts.doctorId, action }],
  };
  if (action === 'claim') {
    if (c.state !== 'PendingReview') throw new ApiError(409, 'This case is already being reviewed.');
    return { ...next, state: 'InReview', claimedBy: opts.doctorId, acknowledgedAt: c.acknowledgedAt ?? opts.at };
  }
  if (c.state !== 'InReview') throw new ApiError(409, 'Claim the case before acting on it.');
  if (c.claimedBy !== opts.doctorId) throw new ApiError(403, 'Another doctor has claimed this case.');
  const text = opts.text?.trim();
  if ((action === 'release-edited' || action === 'reject') && !text) throw new ApiError(400, 'Text is required.');
  if (action === 'approve' && !c.draft.trim()) throw new ApiError(400, 'There is no draft to approve. Write a reply instead.');
  return {
    ...next,
    state: RELEASE[action],
    releasedText: action === 'approve' ? c.draft : action === 'release-edited' ? text : undefined,
    rejectReason: action === 'reject' ? text : undefined,
  };
}

const RANK = { emergency: 0, urgent: 1, routine: 2 } as const;

/** Most urgent first, then oldest first. */
export const byPriority = (a: ReviewCase, b: ReviewCase) =>
  RANK[a.urgency] - RANK[b.urgency] || a.createdAt.localeCompare(b.createdAt);
