import '@testing-library/jest-dom/vitest';
import { cleanup } from '@testing-library/react';
import { afterEach } from 'vitest';

afterEach(cleanup);
// Recent Chrome returns a Promise here, so an effect must not return it.
Element.prototype.scrollIntoView = () => Promise.resolve() as unknown as void;
window.scrollTo = () => {};
// jsdom files have no readable bytes here, so previews get a fixed address.
URL.createObjectURL = () => 'blob:test';
