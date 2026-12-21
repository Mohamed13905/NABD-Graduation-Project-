import { useEffect, useState } from 'react';
import { request, settings, usesServer } from './http';

/** Files on the server need the sign-in token, which an <img> or a link cannot send. */
const isProtected = (url?: string) => !!url && usesServer() && url.startsWith(`${settings.baseUrl}/files/`);

/**
 * An address the browser can show for a chat file. Server files are fetched with the token into a local copy,
 * which is freed when the component goes away. Other addresses are returned as they are.
 */
export function useFileUrl(url?: string): string | undefined {
  const locked = isProtected(url);
  const [local, setLocal] = useState<{ from: string; url: string } | null>(null);
  useEffect(() => {
    if (!locked || !url) return;
    let made: string | undefined;
    let live = true;
    request<Blob>(url.slice(settings.baseUrl.length), { blob: true }).then((b) => {
      made = URL.createObjectURL(b);
      if (live) setLocal({ from: url, url: made });
      else URL.revokeObjectURL(made);
    }, () => undefined);
    return () => { live = false; if (made) URL.revokeObjectURL(made); };
  }, [locked, url]);
  if (!locked) return url;
  return local && local.from === url ? local.url : undefined;
}
