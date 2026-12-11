import api from './axios';
export interface MemberVerificationRequest {
  verified: boolean; reviewed: boolean; reason: string; lock_version: number; profile_version?: string;
}
export const verifyMember = async (kind: 'mentor' | 'mentee', id: number, verification: MemberVerificationRequest) =>
  (await api.patch(`/admin/${kind === 'mentor' ? 'mentors' : 'mentees'}/${id}/verification`, { verification })).data;
