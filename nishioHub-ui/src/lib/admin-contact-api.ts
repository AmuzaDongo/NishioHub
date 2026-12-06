import api from './axios';
import type { PublicInquiry } from './public-home-api';
export type ContactStatus='open'|'in_progress'|'resolved'|'escalated';
export type ContactPriority='low'|'medium'|'high';
export interface ContactPerson {id:number;name:string;avatar:string|null;super_admin:boolean}
export interface ContactInquiry extends PublicInquiry {ticket_id:string;workflow_status:ContactStatus;priority:ContactPriority;assignee_id:number|null;assignee:ContactPerson|null;restricted:boolean;resolved_at:string|null;safeguarding_reviewed:boolean}
export interface ContactFilters {q?:string;category?:string;status?:string;priority?:string;assignee?:string;from?:string;to?:string;page?:number;per_page?:number;sort?:string}
export interface ContactWorkspace {items:ContactInquiry[];meta:{page:number;per_page:number;total:number;total_pages:number};stats:{total:number;open:number;in_progress:number;resolved:number;escalated:number;resolution_rate:number};assignees:ContactPerson[];categories:string[];capabilities:{restricted:boolean;reply:boolean}}
export interface ContactEntry {id:number;kind:'note'|'reply';body:string;author:string|null;created_at:string;email_status:string|null}
export interface ContactFile {id:number;name:string;size:number;content_type:string}
export interface ContactActivity {id:number;action:string;actor_name:string;changeset:Record<string,unknown>;created_at:string}
export interface ContactDetail {inquiry:ContactInquiry;entries:ContactEntry[];files:ContactFile[];activity:ContactActivity[];activity_total:number;related:{program:Record<string,unknown>|null;event:Record<string,unknown>|null;partnership:Record<string,unknown>|null}}
export interface NewContactInquiry {name:string;email:string;phone_number:string;subject:string;message:string;category:string;priority:ContactPriority;submission_key:string}
export const getContactInquiries=async(params:ContactFilters)=>(await api.get<ContactWorkspace>('/admin/contact-inquiries',{params})).data;
export const getContactInquiry=async(id:number)=>(await api.get<ContactDetail>(`/admin/contact-inquiries/${id}`)).data;
export const updateContactInquiry=async(item:ContactInquiry,inquiry:Partial<Pick<ContactInquiry,'workflow_status'|'priority'|'assignee_id'|'category'>>)=>(await api.patch<ContactDetail>(`/admin/contact-inquiries/${item.id}`,{inquiry,lock_version:item.lock_version})).data;
export const createContactInquiry=async(inquiry:NewContactInquiry)=>(await api.post<ContactDetail|{inquiry:null;restricted:true}>('/admin/contact-inquiries',{inquiry})).data;
export const addContactEntry=async(item:ContactInquiry,kind:'note'|'reply',body:string,client_nonce:string)=>(await api.post<ContactDetail>(`/admin/contact-inquiries/${item.id}/entries`,{entry:{kind,body,client_nonce},lock_version:item.lock_version})).data;
export const escalateContactInquiry=async(item:ContactInquiry)=>(await api.post<ContactDetail|{inquiry:null;restricted:true}>(`/admin/contact-inquiries/${item.id}/safeguarding`,{lock_version:item.lock_version})).data;
export const exportContactInquiries=async(params:ContactFilters,ids:number[])=>(await api.get<Blob>('/admin/contact-inquiries/export',{params:{...params,ids:ids.length?ids.join(','):undefined},responseType:'blob'})).data;
export const uploadContactFile=async(item:ContactInquiry,file:File)=>{const body=new FormData();body.append('file',file);body.append('lock_version',String(item.lock_version));return(await api.post<ContactDetail>(`/admin/contact-inquiries/${item.id}/files`,body)).data};
export const downloadContactFile=async(id:number,fileId:number)=>(await api.get<Blob>(`/admin/contact-inquiries/${id}/files/${fileId}`,{responseType:'blob'})).data;
export const removeContactFile=async(item:ContactInquiry,fileId:number)=>(await api.delete<ContactDetail>(`/admin/contact-inquiries/${item.id}/files/${fileId}`,{params:{lock_version:item.lock_version}})).data;
