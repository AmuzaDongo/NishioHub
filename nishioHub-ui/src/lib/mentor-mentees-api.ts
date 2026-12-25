import api from './axios';
export type MenteeState = 'active' | 'inactive' | 'graduated' | 'suspended';
export interface MyMentee {
  id: number; name: string; avatar: string | null; school: string | null; grade: string | null;
  status: MenteeState; assigned: boolean; completed_sessions: number; total_sessions: number; progress: number;
  programs: { id: number; title: string; progress: number }[];
}
export interface MenteeListFilters { q: string; status: string; connection: string; program_id: string; sort: string; direction: string; page: number; per_page: number }
export interface PageMeta { page: number; per_page: number; total: number; total_pages: number }
export interface MentorMenteeList {
  mentees: MyMentee[]; meta: PageMeta;
  stats: { total: number; active: number; completed_sessions: number; upcoming_sessions: number };
  statuses: Record<MenteeState, number>; programs: { id: number; title: string }[];
}
export interface MenteeSession { id: number; title: string; status: string; scheduled_at: string; duration: number; updated_at: string }
export interface MenteeReview { id: number; title: string; rating: number; comment: string; created_at: string }
export interface MentorMenteeDetail {
  mentee: MyMentee; timezone: string; capabilities: { message: boolean };
  stats: { total_sessions: number; completed_sessions: number; upcoming_sessions: number; hours_mentored: number; rating: number | null; review_count: number };
  sessions: MenteeSession[];
  programs: { id: number; title: string; description: string; progress: number; completed_at: string | null; starts_on: string | null; ends_on: string | null }[];
  goals: { id: number; title: string; program: string; progress: number; completed: boolean; target_date: string | null }[];
}
export const getMyMentees = async (params: MenteeListFilters) => (await api.get<MentorMenteeList>('/me/mentees', { params })).data;
export const getMyMentee = async (id: string) => (await api.get<MentorMenteeDetail>(`/me/mentees/${id}`)).data;
export const getMyMenteeRecords = async <T extends MenteeSession | MenteeReview>(id: string, kind: string, params: { page: number; q: string; status: string }) => (await api.get<{ items: T[]; meta: PageMeta }>(`/me/mentees/${id}/records/${kind}`, { params })).data;
