import api from './axios';
export interface DiscoveryMentor {id:number;name:string;avatar:string|null;title:string|null;industry:string|null;isVerified:boolean;yearsOfExperience:number;skills:string[];mentorship_formats:string[];acceptingBookings:boolean;available_this_week:boolean}
export interface MentorDiscoveryFilters {q:string;skill:string;industry:string;experience:string;formats:string;availability:string;sort:string;page:number}
export interface MentorDiscovery {mentors:DiscoveryMentor[];meta:{page:number;per_page:number;total:number;total_pages:number};filters:{skills:string[];industries:string[];experience:Record<string,number>;formats:Record<string,number>;availability:Record<string,number>}}
export const getMentorDiscovery=async(params:MentorDiscoveryFilters)=>(await api.get<MentorDiscovery>('/mentors',{params:{...params,per_page:8}})).data;
export const getSavedMentors=async()=>(await api.get<{mentor_ids:number[]}>('/me/mentor-bookmarks')).data;
export const saveMentor=async(id:number,saved:boolean)=>saved?api.put(`/me/mentor-bookmarks/${id}`):api.delete(`/me/mentor-bookmarks/${id}`);
