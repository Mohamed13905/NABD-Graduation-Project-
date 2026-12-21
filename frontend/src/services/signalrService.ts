import { HubConnectionBuilder, HubConnectionState, LogLevel, type HubConnection } from '@microsoft/signalr';
import { api } from '../api';
import type { ConversationStatus } from '../api/types';
import { serverOrigin, settings, usesServer } from './http';

/** What the server sends. Empty after a reconnect, when anything may have changed. */
export interface ConversationChange { conversationId?: string; status?: ConversationStatus }
type Listener = (change: ConversationChange) => void;

const listeners = new Set<Listener>();
let connection: HubConnection | null = null;
let stopMock: (() => void) | null = null;
let retry: ReturnType<typeof setTimeout> | undefined;

const emit = (change: ConversationChange) => listeners.forEach((l) => l(change));

function connect(): void {
  if (!usesServer()) {
    // Demo data: any change in the browser's store counts.
    stopMock ??= api.subscribe(() => emit({}));
    return;
  }
  if (!connection) {
    connection = new HubConnectionBuilder()
      .withUrl(`${serverOrigin()}/hubs/conversations`, { accessTokenFactory: async () => (await settings.accessToken()) ?? '' })
      .withAutomaticReconnect()
      .configureLogging(LogLevel.Warning)
      .build();
    connection.on('ConversationStatusChanged', (e: ConversationChange) => emit(e));
    // Messages may have been missed while away, so read everything again.
    connection.onreconnected(() => emit({}));
    // The server closes the connection when the token expires. Start again while someone listens.
    connection.onclose(() => { if (listeners.size) schedule(); });
  }
  if (connection.state === HubConnectionState.Disconnected) {
    connection.start().then(() => emit({}), () => schedule());
  }
}

function schedule(): void {
  clearTimeout(retry);
  retry = setTimeout(() => { if (listeners.size) connect(); }, 5_000);
}

function disconnect(): void {
  clearTimeout(retry);
  stopMock?.();
  stopMock = null;
  const c = connection;
  connection = null;
  void c?.stop();
}

/** Calls the listener when a conversation's status changes. Call the returned function on unmount. */
export function onConversationStatusChanged(listener: Listener): () => void {
  listeners.add(listener);
  connect();
  return () => {
    listeners.delete(listener);
    if (!listeners.size) disconnect();
  };
}
