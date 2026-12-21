import { api } from '../api';
import type { AppNotification } from '../api/types';
import { request, usesServer } from './http';

/** The signed-in user's own notifications. The server never returns anyone else's. */
export interface NotificationService {
  list(): Promise<AppNotification[]>;
  markRead(id: string): Promise<void>;
}

export const notificationService: NotificationService = {
  // The server also sends the unread count, which the bell works out itself.
  list: async () => (usesServer() ? (await request<{ items: AppNotification[] }>('/notifications')).items : api.notifications()),
  markRead: (id) => (usesServer() ? request<void>(`/notifications/${id}/read`, { method: 'POST' }) : api.markNotificationRead(id)),
};
