import type { MemberExportFormat } from './member-transfer';
import api from './axios';
import type { AdminUser, ImportPreview } from './admin-users-api';
export interface ManagedMentorProfile {
  title: string; bio: string | null; industry: string | null; years_of_experience: number;
  skills: string[]; languages: string[]; mentorship_formats: string[];
  is_verified: boolean; is_published: boolean; accepting_bookings: boolean; version: string;
}
export interface ManagedMentor extends AdminUser {
  status: 'active' | 'inactive' | 'suspended'; profile: ManagedMentorProfile | null; publicly_visible: boolean;
  programs: { id: number; title: string }[]; mentees: number; completed_sessions: number; rating: number | null;
}
export interface MentorFilters { tab: string; skill_id: string; program_id: string; months: string; q: string; status: string; verification: string; visibility: string; sort: string; direction: string; page: number; per_page: number }
export interface MentorsWorkspace {
  items: ManagedMentor[]; meta: { page: number; per_page: number; total: number; total_pages: number };
  stats: { total: number; active: number; verified: number; published: number; missing: number; pending: number; active_sessions: number; active_mentees: number; rating: number | null; review_count: number; total_change: number | null };
  capabilities: { create: boolean; export: boolean; import: boolean; assign: boolean };
  expertise: { name: string; count: number }[];
  trend: { month: string; count: number }[]; months: number; growth_change: number | null; growth_count: number;
  verification: { key: string; name: string; count: number }[];
}
export interface MentorProfileDraft {
  account?: { full_name: string; email: string; phone_number: string; affiliation: string; lock_version?: number; password?: string };
  title: string; bio: string; industry: string; years_of_experience: number; skills: string[]; languages: string[];
  mentorship_formats: string[]; is_published: boolean; accepting_bookings: boolean; version: string | null;
}
export const getAdminMentors = async (params: MentorFilters) => (await api.get<MentorsWorkspace>('/admin/mentors', { params })).data;
export const createAdminMentor = async (profile: MentorProfileDraft) => (await api.post<ManagedMentor>('/admin/mentors', { profile })).data;
export const saveAdminMentorProfile = async (id: number, profile: MentorProfileDraft) => (await api.patch<ManagedMentor>(`/admin/mentors/${id}`, { profile })).data;

export const getMentorOptions = async () => (await api.get<{ skills: { id: number; name: string }[]; programs: { id: number; title: string; status: string }[] }>('/admin/mentors/options')).data;
export const exportMentors = async (filters: MentorFilters, mentor_ids: number[], format: MemberExportFormat = 'csv') => (await api.get<Blob>('/admin/mentors/export', { params: { ...filters, format, ...(mentor_ids.length ? { mentor_ids } : {}) }, responseType: 'blob' })).data;
export const mentorImportTemplate = async () => (await api.get<Blob>('/admin/mentors/import-template', { responseType: 'blob' })).data;
export async function previewMentorImport(file: File) { const body = new FormData(); body.append('file', file); return (await api.post<ImportPreview>('/admin/mentors/import-preview', body)).data; }
export async function importMentors(file: File) { const body = new FormData(); body.append('file', file); return (await api.post<{ imported: number }>('/admin/mentors/import', body)).data; }
export const changeMentorStatus = async (mentors: ManagedMentor[], status: string) => api.post('/admin/mentors/bulk-status', { mentor_ids: mentors.map(mentor => mentor.id), versions: Object.fromEntries(mentors.map(mentor => [mentor.id, mentor.lock_version])), status });
export const assignMentorPrograms = async (mentor: ManagedMentor, program_ids: number[]) => api.patch(`/admin/mentors/${mentor.id}/programs`, { program_ids, lock_version: mentor.lock_version });
export interface MentorSessionRecord { id: number; title: string; program: string | null; scheduled_at: string; attendees: number; status: string; duration: number }
export interface MentorReviewRecord { id: number; name: string; avatar: string | null; rating: number; comment: string; program: string | null; created_at: string }
export interface MentorMenteeRecord { id: number; name: string; email: string; avatar: string | null; status: string; school: string | null; joined_at: string }
export interface MentorProgramRecord { id: number; title: string; description: string; status: string; starts_on: string | null; ends_on: string | null }
export interface MentorActivityRecord { id: number; action: string; actor_name: string; created_at: string }
export interface MentorPerformance { from: string; to: string; mentee_change: number | null; session_change: number | null; rating: number | null; rating_change: number | null; engagement: number | null; trend: { month: string; sessions: number; mentees: number }[] }
export interface MentorDetail {
  mentor: ManagedMentor; location: string; education: { degree: string; institution: string; year: string }[];
  certificates: { title: string; awarded_at: string }[]; application: { id: number; status: string; reviewed_at: string | null } | null; background_checked: boolean | null;
  stats: { mentees: number; sessions: number; programs: number; rating: number | null; review_count: number; engagement: number | null };
  performance: MentorPerformance; sessions: MentorSessionRecord[]; reviews: MentorReviewRecord[];
}
export const getAdminMentor = async (id: number) => (await api.get<MentorDetail>(`/admin/mentors/${id}`)).data;
export type MentorSectionRecord = MentorSessionRecord | MentorReviewRecord | MentorMenteeRecord | MentorProgramRecord | MentorActivityRecord;
export const getMentorRecords = async (id: number, kind: string, page: number, q: string) => (await api.get<{ items: MentorSectionRecord[]; meta: { page: number; per_page: number; total: number; total_pages: number } }>(`/admin/mentors/${id}/records/${kind}`, { params: { page, q } })).data;
export const uploadMentorAvatar = async (mentor: ManagedMentor, file: File) => { const body = new FormData(); body.append('avatar', file); body.append('version', mentor.profile!.version); return (await api.patch<ManagedMentor>(`/admin/mentors/${mentor.id}/avatar`, body)).data; };
