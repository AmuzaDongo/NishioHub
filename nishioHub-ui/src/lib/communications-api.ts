import api from './axios';
export interface EmailLog { id:number; recipient_email:string; sender_email:string; sender_name:string; subject:string; category:string; event:string; status:string; attempts:number; provider_message_id:string|null; error_message:string|null; created_at:string; sent_at:string|null; delivered_at:string|null }
export interface MailConfiguration { provider:string; domain:string; from:string; support:string; reply_to:string; configured:boolean; paused:boolean; sandbox:boolean; worker_active:boolean; worker_status:'running'|'not_running'|'unavailable'; webhook_configured:boolean; last_accepted:string|null; last_delivered:string|null; retention_days:number }
export interface CommunicationsData { statistics:{accepted:number;delivered:number;failure_rate:number|null;confirmed_delivery_rate:number|null}; items:EmailLog[]; total:number; page:number; counts:Record<string,number>; categories:Record<string,number>; trends:{date:string;status:string;count:number}[]; configuration:MailConfiguration }
export interface EmailTemplate { event:string; category:string; subject:string; sender:string }
export interface EmailPreferences { topics:Record<string,boolean>; optional_eligible:boolean; marketing_enabled:boolean; essential_enabled:boolean; notice:string }
export const getCommunications=async(params:Record<string,string|number>)=>(await api.get<CommunicationsData>('/admin/communications',{params})).data;
export const getEmailTemplates=async()=>(await api.get<EmailTemplate[]>('/admin/communications/templates')).data;
export const previewEmail=async(event:string)=>(await api.get<{html:string;text:string}>(`/admin/communications/templates/${encodeURIComponent(event)}`)).data;
export const testEmail=async()=>(await api.post<{detail:string}>('/admin/communications/test')).data;
export const retryEmail=async(id:number)=>(await api.post<{detail:string}>(`/admin/communications/${id}/retry`)).data;
export const getEmailPreferences=async()=>(await api.get<EmailPreferences>('/me/email-preferences')).data;
export const saveEmailPreferences=async(topics:Record<string,boolean>)=>(await api.patch<EmailPreferences>('/me/email-preferences',{topics})).data;
