import { api, type Article } from '../api';
import { request, settings, usesServer } from './http';

/** What a doctor writes. A missing specialty is general preventive care. The cover is a data: address for a new image. */
export interface ArticleInput {
  id?: string;
  specialtyKey: string | null;
  titleEn: string;
  titleAr: string;
  bodyEn: string;
  bodyAr: string;
  cover?: string;
}

/** Health articles. Everyone reads them; doctors publish, edit and delete their own. */
export interface ArticlesService {
  list(): Promise<Article[]>;
  save(input: ArticleInput): Promise<Article>;
  remove(id: string): Promise<void>;
}

/** The first 110 characters, for article cards. */
export const excerpt = (body: string) => (body.length > 110 ? `${body.slice(0, 110)}…` : body);

export const mockArticles: ArticlesService = {
  list: () => api.articles(),
  save: (a) => api.saveArticle({ ...a, excerptEn: excerpt(a.bodyEn), excerptAr: excerpt(a.bodyAr) }),
  remove: (id) => api.deleteArticle(id),
};

interface ServerArticle {
  id: string; specialtyKey?: string | null; authorDoctorId: string; titleEn: string; titleAr: string; bodyEn: string; bodyAr: string;
  publishedAt: string; coverUrl?: string | null;
}

export const fromServerArticle = (a: ServerArticle): Article => ({
  id: a.id, specialtyKey: a.specialtyKey ?? null, authorId: a.authorDoctorId, titleEn: a.titleEn, titleAr: a.titleAr,
  bodyEn: a.bodyEn, bodyAr: a.bodyAr, excerptEn: excerpt(a.bodyEn), excerptAr: excerpt(a.bodyAr), createdAt: a.publishedAt,
  // Covers are public images, so an <img> can load them directly.
  cover: a.coverUrl ? `${settings.baseUrl}${a.coverUrl}` : undefined,
});

export const httpArticles: ArticlesService = {
  list: async () => (await request<ServerArticle[]>('/articles')).map(fromServerArticle),
  save: async ({ id, cover, ...rest }) => {
    // Only a new image is sent. The server keeps the current cover for anything else.
    const body = JSON.stringify({ ...rest, cover: cover?.startsWith('data:') ? cover : null });
    return fromServerArticle(await request<ServerArticle>(id ? `/articles/${id}` : '/articles', { method: id ? 'PUT' : 'POST', body }));
  },
  remove: (id) => request<void>(`/articles/${id}`, { method: 'DELETE' }),
};

const pick = (): ArticlesService => (usesServer() ? httpArticles : mockArticles);

export const articlesService: ArticlesService = {
  list: () => pick().list(),
  save: (input) => pick().save(input),
  remove: (id) => pick().remove(id),
};
