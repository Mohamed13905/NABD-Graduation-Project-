import { mockApi } from './mock';

/** The app's only data source. Milestone 2 adds an HTTP version with the same shape. */
export const api = mockApi;
export * from './types';
export { toAttachment } from './mock';
