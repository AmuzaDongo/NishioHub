import api from './axios';
export interface ProgramCatalog {
  stages: { key: string; name: string }[];
  themes: { key: string; name: string }[];
  categories: { id: number; name: string; slug: string }[];
}
export const getProgramCatalog = async () => (await api.get<ProgramCatalog>('/platform/programs/catalog')).data;
export interface ProgramDiscovery { audience_stages: string[]; themes: string[]; featured: boolean }
export interface PublicProgram extends ProgramDiscovery {
  id: number; title: string; description: string; image: string | null; category: string | null; category_id: number | null; stage_labels: Record<string, string>;
  starts_on: string | null; ends_on: string | null; mode: 'online' | 'in_person' | 'hybrid'; target_audience: string;
  objectives: string[]; registration_starts_on: string | null; registration_ends_on: string | null;
}
export const getPublicPrograms = async (params: { q: string; stage: string; category_id?: string; theme: string; page: number; featured: boolean; per_page: number }) =>
  (await api.get<{ items: PublicProgram[]; meta: { page: number; total: number; total_pages: number } }>('/platform/programs', { params })).data;
export interface ProgramPublicDetails {
  benefits: string[]; curriculum: {title:string;description:string;image_url?:string}[];
  requirements: string[]; faqs: {question:string;answer:string}[]; schedule: {title:string;description:string}[];
  duration_label:string; cost_label:string; certificate_label:string; intro_video_url:string;
}
export const emptyProgramPublicDetails: ProgramPublicDetails = {benefits:[],curriculum:[],requirements:[],faqs:[],schedule:[],duration_label:'',cost_label:'',certificate_label:'',intro_video_url:''};
export interface PublicProgramDetail extends PublicProgram {
  public_details: ProgramPublicDetails;
  mentors: {id:number;name:string;title:string;avatar:string|null}[];
  availability: {status:'open'|'upcoming'|'closed'|'full'|'ended';label:string};
}
export const getPublicProgram = async (id: number) => (await api.get<PublicProgramDetail>(`/platform/programs/${id}`)).data;
export const inquireAboutProgram = async (id: number, inquiry: { name: string; email: string; message: string; submission_key: string; interest_type?: 'individual' | 'school' }) =>
  (await api.post<{ reference: string }>(`/platform/programs/${id}/inquiries`, { inquiry })).data;
