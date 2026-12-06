import api from './axios';
import type { DiscoveryMentor } from './mentor-discovery-api';
export interface MentorSession {id:number;title:string;description:string;price:number;duration:number;category:string|null}
export interface MentorSlot {id:number;starts_at:string;ends_at:string}
export interface MentorReview {id:number;rating:number;comment:string;created_at:string;mentee:{name:string;avatar:string|null}}
export interface PublicMentor extends DiscoveryMentor {bio:string|null;location:string|null;languages:string[];currency:string;timezone:string;rating:number|null;reviewCount:number;mentees_supported:number;education:{degree:string;institution:string;year:string}[];experience:{title:string;company:string;period:string;description:string}[];services:MentorSession[];availability:MentorSlot[];reviews:MentorReview[];programs:{id:number;title:string;description:string;delivery_mode:string}[];resources:{id:number;title:string;description:string;resource_type:string}[];programs_count:number;resources_count:number}
export const getPublicMentor=async(id:number)=>(await api.get<PublicMentor>(`/mentors/${id}`)).data;
export const bookMentorSession=async(service:MentorSession,slot:MentorSlot)=>(await api.post<{id:number}>('/bookings',{service_id:service.id,availability_slot_id:slot.id,scheduled_at:slot.starts_at})).data;
export function sessionSlots(slots:MentorSlot[],duration:number,now=Date.now()){return slots.filter(slot=>Date.parse(slot.starts_at)>now&&Date.parse(slot.ends_at)-Date.parse(slot.starts_at)>=duration*60000)}
