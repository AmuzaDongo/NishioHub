import api from './axios';
import type { SessionDraft } from './admin-sessions-api';
import type { SessionAsset, SessionFeedback, SessionOverview } from './session-details-api';
import type { PageMeta } from './mentor-mentees-api';
export type MentorSessionDraft = SessionDraft & { objectives: string[]; tags: string[] };
export interface MentorSession extends SessionOverview {
  total_price: number; payment_status: string; can_confirm: boolean;
  participants: { id: number; name: string }[]; timezone: string; preview_recording: SessionAsset | null;
}
export interface MentorSessionFilters { q: string; tab: string; program_id: string; format: string; sort: string; direction: string; page: number; per_page: number }
export interface MentorSessionList {
  items: MentorSession[]; meta: PageMeta; timezone: string; capabilities: { schedule: boolean };
  programs: { id: number; title: string }[];
  stats: { total: number; completed: number; upcoming: number; attendees: number; pending: number };
  distribution: { key: string; count: number }[]; trend: { month: string; attendance: number }[];
}
export interface MentorSessionOptions { mentees: { id: number; name: string }[]; programs: { id: number; title: string }[]; categories: { id: number; name: string }[]; timezone: string }
export interface MentorSessionNote { id: number; body: string; created_at: string; updated_at: string; lock_version: number }
export interface MentorSessionAttendee { id: number; user_id: number; name: string; avatar: string | null; can_view?: boolean; attended: boolean | null; recorded_at: string | null }
export type MentorSessionSectionItem = MentorSessionAttendee | MentorSessionNote | SessionAsset | SessionFeedback;
const path = (id: number) => `/mentor/sessions/${id}`;
export const getMentorSessions = async (params: MentorSessionFilters) => (await api.get<MentorSessionList>('/mentor/sessions', { params })).data;
export const getMentorSession = async (id: number) => (await api.get<MentorSession>(path(id))).data;
export const mentorSessionOptions = async (q: string) => (await api.get<MentorSessionOptions>('/mentor/sessions/options', { params: { q } })).data;
export const saveMentorSession = async (id: number | undefined, session: MentorSessionDraft) => (await (id ? api.patch<MentorSession>(path(id), { session }) : api.post<MentorSession>('/mentor/sessions', { session }))).data;
export const setMentorSessionStatus = async (record: MentorSession, status: string) => (await api.patch<MentorSession>(`${path(record.id)}/status`, { session: { status, updated_at: record.updated_at } })).data;
export const mentorSessionSection = async (id: number, section: string, page: number, q: string) => (await api.get<{ items: MentorSessionSectionItem[]; meta: PageMeta }>(`${path(id)}/sections/${section}`, { params: { page, q } })).data;
export const setMentorAttendance = (record: MentorSession, participantId: number, attended: boolean | null) => api.patch(`${path(record.id)}/participants/${participantId}`, { attendance: { attended, updated_at: record.updated_at } });
export const exportMentorSessions = async (params: MentorSessionFilters) => (await api.get<Blob>('/mentor/sessions/export', { params, responseType: 'blob' })).data;
export async function addMentorSessionAsset(id: number, asset: { kind: string; title: string; description: string; url: string; file: File | null }) {
  const body = new FormData(); for (const [key, value] of Object.entries(asset)) if (value !== null && value !== '') body.append(`asset[${key}]`, value);
  return (await api.post<SessionAsset>(`${path(id)}/assets`, body)).data;
}
export const deleteMentorSessionAsset = (id: number, asset: SessionAsset) => api.delete(`${path(id)}/assets/${asset.id}`, { data: { lock_version: asset.lock_version } });
export const mentorAssetLink = async (id: number, asset: number) => (await api.post<{ url: string }>(`${path(id)}/assets/${asset}/access`)).data;
export const mentorAssetFile = async (id: number, asset: number) => (await api.get<Blob>(`${path(id)}/assets/${asset}/file`, { responseType: 'blob' })).data;
export const saveMentorNote = (id: number, body: string, note: MentorSessionNote | null) => note ? api.patch(`${path(id)}/notes/${note.id}`, { note: { body, lock_version: note.lock_version } }) : api.post(`${path(id)}/notes`, { note: { body } });
export const deleteMentorNote = (id: number, note: MentorSessionNote) => api.delete(`${path(id)}/notes/${note.id}`, { data: { lock_version: note.lock_version } });
export async function uploadMentorSessionCover(record: MentorSession, file: File) {
  const body = new FormData(); body.append('cover[file]', file); body.append('cover[updated_at]', record.updated_at);
  return (await api.patch<MentorSession>(`${path(record.id)}/cover`, body)).data;
}

export const mentorSessionFollowUp = async (id: number, message: string, request_key: string) => (await api.post<{ delivered: number; skipped: number }>(`${path(id)}/follow-up`, { follow_up: { message, request_key } })).data;
