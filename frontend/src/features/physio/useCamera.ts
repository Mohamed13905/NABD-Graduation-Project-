import { useEffect, useRef, useState } from 'react';
import { tk } from '../../i18n';

export type CameraState = 'idle' | 'requesting' | 'granted' | 'denied' | 'unavailable';
export const CAMERA_LABEL: Record<CameraState, string> = {
  idle: tk('Not requested'),
  requesting: tk('Waiting for permission…'),
  granted: tk('Allowed'),
  denied: tk('Blocked. Allow the camera in browser settings.'),
  unavailable: tk('No camera available'),
};

/** The webcam picture for one <video>. It stays on this screen: nothing is recorded or sent. */
export function useCamera() {
  const [state, setState] = useState<CameraState>('idle');
  const [stream, setStream] = useState<MediaStream | null>(null);
  const video = useRef<HTMLVideoElement>(null);
  const run = useRef(0);
  useEffect(() => { if (video.current) video.current.srcObject = stream; return () => stream?.getTracks().forEach((x) => x.stop()); }, [stream]);
  // A permission answer that comes after leaving must not turn the camera on.
  useEffect(() => () => { run.current += 1; }, []);
  const start = async () => {
    const mine = ++run.current;
    setState('requesting');
    try {
      const s = await navigator.mediaDevices.getUserMedia({ video: true });
      if (mine !== run.current) return s.getTracks().forEach((x) => x.stop());
      // The camera was unplugged or taken away.
      s.getTracks().forEach((x) => x.addEventListener?.('ended', () => { if (mine === run.current) { setStream(null); setState('unavailable'); } }));
      setStream(s);
      setState('granted');
    } catch (e) {
      if (mine === run.current) setState((e as Error).name === 'NotAllowedError' ? 'denied' : 'unavailable');
    }
  };
  const stop = () => { run.current += 1; setStream(null); setState('idle'); };
  return { state, video, start, stop };
}
