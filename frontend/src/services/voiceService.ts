import type { Lang } from '../api/types';

/** A finished voice note, ready to play, transcribe or upload as multipart/form-data. */
export interface VoiceRecording {
  file: File;
  durationSec: number;
}

/** Turns a voice note into text. */
export type Transcriber = (recording: VoiceRecording, lang: Lang) => Promise<string>;

// PLACEHOLDER: no speech-to-text endpoint exists yet. Uploading works already, through aiChatService and messagesService.
let transcriber: Transcriber | null = null;

/** Connects a speech-to-text service. Its text is then sent together with every voice note. */
export const connectTranscriber = (t: Transcriber | null) => { transcriber = t; };

/** The spoken text, or nothing when no service is connected or it fails. The voice note is sent either way. */
export async function transcribe(recording: VoiceRecording, lang: Lang): Promise<string> {
  try {
    return transcriber ? (await transcriber(recording, lang)).trim() : '';
  } catch {
    return '';
  }
}
