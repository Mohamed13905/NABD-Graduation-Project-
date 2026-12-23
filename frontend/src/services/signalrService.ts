import { HubConnectionBuilder, HubConnectionState, LogLevel, type HubConnection } from '@microsoft/signalr';
import { api } from '../api';
import type { ConversationStatus } from '../api/types';
import { serverOrigin, settings, usesServer } from './http';

/** Messages carry ids, statuses and times only. Read the data again through the API after each one. */
export interface LiveChange {
  conversationId?: string; status?: ConversationStatus; notificationId?: string; appointmentId?: string;
  patientId?: string; doctorId?: string; messageId?: string; isFromDoctor?: boolean;
  /** Receipts name the messages they are about, and need no new read. */
  messageIds?: string[]; deliveredAt?: string; readAt?: string; readByUserId?: string;
}
type Listener = (change: LiveChange) => void;
type HubName = 'conversations' | 'notifications' | 'queue' | 'chat';

interface Hub {
  listeners: Map<Listener, string[]>;
  events: Set<string>;
  connection: HubConnection | null;
  stopMock: (() => void) | null;
  retry?: ReturnType<typeof setTimeout>;
}

const hubs: Record<HubName, Hub> = {
  conversations: { listeners: new Map(), events: new Set(), connection: null, stopMock: null },
  notifications: { listeners: new Map(), events: new Set(), connection: null, stopMock: null },
  queue: { listeners: new Map(), events: new Set(), connection: null, stopMock: null },
  chat: { listeners: new Map(), events: new Set(), connection: null, stopMock: null },
};

/** Calls every listener of the hub that asked for this event. An empty event means "anything may have changed". */
function emit(hub: Hub, event: string, change: LiveChange): void {
  hub.listeners.forEach((events, listener) => { if (!event || events.includes(event)) listener(change); });
}

function connect(name: HubName): void {
  const hub = hubs[name];
  if (!usesServer()) {
    // Demo data: any change in the browser's store counts.
    hub.stopMock ??= api.subscribe(() => emit(hub, '', {}));
    return;
  }
  if (!hub.connection) {
    const connection = new HubConnectionBuilder()
      .withUrl(`${serverOrigin()}/hubs/${name}`, { accessTokenFactory: async () => (await settings.accessToken()) ?? '' })
      .withAutomaticReconnect()
      .configureLogging(LogLevel.Warning)
      .build();
    // Messages may have been missed while away, so read everything again.
    connection.onreconnected(() => emit(hub, '', {}));
    // The server closes the connection when the token expires. Start again while someone listens.
    connection.onclose(() => { if (hub.listeners.size) schedule(name); });
    hub.connection = connection;
    hub.events.clear();
  }
  const connection = hub.connection;
  hub.listeners.forEach((events) => events.forEach((event) => {
    if (hub.events.has(event)) return;
    hub.events.add(event);
    connection.on(event, (change: LiveChange) => emit(hub, event, change ?? {}));
  }));
  if (connection.state === HubConnectionState.Disconnected) connection.start().then(() => emit(hub, '', {}), () => schedule(name));
}

function schedule(name: HubName): void {
  const hub = hubs[name];
  clearTimeout(hub.retry);
  hub.retry = setTimeout(() => { if (hub.listeners.size) connect(name); }, 5_000);
}

function disconnect(name: HubName): void {
  const hub = hubs[name];
  clearTimeout(hub.retry);
  hub.stopMock?.();
  hub.stopMock = null;
  const c = hub.connection;
  hub.connection = null;
  void c?.stop();
}

/**
 * Connects again as the user now signed in. A connection keeps the identity it started with,
 * so call this when the signed-in user changes. Screens that are still listening stay subscribed.
 */
export function resetLive(): void {
  (Object.keys(hubs) as HubName[]).forEach((name) => {
    disconnect(name);
    if (hubs[name].listeners.size) connect(name);
  });
}

function listen(name: HubName, events: string[], listener: Listener): () => void {
  const hub = hubs[name];
  const own: Listener = (change) => listener(change);
  hub.listeners.set(own, events);
  connect(name);
  return () => {
    hub.listeners.delete(own);
    if (!hub.listeners.size) disconnect(name);
  };
}

/** Patient: a conversation's status changed. Call the returned function on unmount. */
export const onConversationStatusChanged = (listener: Listener) => listen('conversations', ['ConversationStatusChanged'], listener);

/** Doctor or admin: the AI Review list changed, or an emergency was raised or answered. */
export const onReviewQueueChanged = (listener: Listener) => listen('conversations', ['ReviewCreated', 'ReviewUpdated', 'EmergencyRaised', 'EmergencyAcknowledged'], listener);

/** A new notification for the signed-in user, or a booking or payment of theirs changed. */
export const onNotificationCreated = (listener: Listener) => listen('notifications', ['NotificationCreated', 'AppointmentUpdated', 'PaymentUpdated'], listener);

/** Today's line changed for a doctor this user is waiting for, sees patients for, or (admins) runs. */
export const onQueueChanged = (listener: Listener) => listen('queue', ['QueueUpdated'], listener);

/** A booking or payment of this user changed, such as a payment confirmed by Paymob. */
export const onBookingChanged = (listener: Listener) => listen('notifications', ['AppointmentUpdated', 'PaymentUpdated'], listener);

/** Patient or doctor: a message was sent in one of their conversations. Read the thread again. */
export const onMessageCreated = (listener: Listener) => listen('chat', ['MessageCreated'], listener);

/** Messages were delivered or read. Has messageIds, and readAt or deliveredAt, except after connecting again. */
export const onReceipt = (listener: Listener) => listen('chat', ['MessageDelivered', 'MessagesRead'], listener);
