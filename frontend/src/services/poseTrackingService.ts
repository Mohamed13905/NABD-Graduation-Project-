/** What the tracker reports while the patient moves. Every field is optional. */
export interface PoseUpdate {
  /** Correct reps counted so far in this set. */
  reps?: number;
  /** Advice to show now, in both languages. */
  cue?: { en: string; ar: string };
  /** Share of reps done correctly, 0 to 100. */
  formScore?: number;
}

export interface PoseTracker {
  /** Follows the person in `video` and may draw on `overlay`, which covers it. Returns the function that stops it. */
  track(o: { video: HTMLVideoElement; overlay: HTMLCanvasElement; exerciseKey: string; onUpdate: (u: PoseUpdate) => void }): () => void;
}

// PLACEHOLDER: no pose model is connected, so patients count reps themselves and nothing judges their form.
let tracker: PoseTracker | null = null;

/** Connects a pose model, such as MediaPipe Pose Landmarker. The exercise workspace needs no other change. */
export const connectPoseTracker = (t: PoseTracker | null) => { tracker = t; };
export const poseTracker = () => tracker;
