import { useState } from 'react';
import { Link } from 'react-router-dom';
import { useMutation, useQueryClient } from '@tanstack/react-query';
import { ShieldCheck } from 'lucide-react';
import { Dialog, DialogContent, DialogDescription, DialogHeader, DialogTitle } from '@/components/ui/dialog';
import { Button } from '@/components/ui/button';
import { Label } from '@/components/ui/label';
import { Textarea } from '@/components/ui/textarea';
import { ButtonLoader } from '@/components/loaders/ButtonLoader';
import { verifyMember } from '@/lib/member-verification-api';
import type { AdminUser } from '@/lib/admin-users-api';
import type { ManagedMentor } from '@/lib/admin-mentors-api';
import { toast } from 'sonner';
const keys = ['admin-mentors', 'admin-mentor-details', 'admin-mentor-records', 'admin-mentees', 'admin-mentee', 'admin-mentee-details', 'admin-users', 'admin-user-detail', 'admin-dashboard', 'admin-mentor-applications', 'mentor-discovery', 'public-mentor', 'public-home'];
export function MemberVerificationButton({ kind, member, className, application }: { kind: 'mentor' | 'mentee'; member: AdminUser | ManagedMentor; className?: string; application?: { id: number; status: string } | null }) {
  const client = useQueryClient();
  const [open, setOpen] = useState(false);
  const [reviewed, setReviewed] = useState(false);
  const [reason, setReason] = useState('');
  const [error, setError] = useState('');
  const mentor = kind === 'mentor' ? member as ManagedMentor : null;
  const verified = mentor ? !!mentor.profile?.is_verified : member.is_verified;
  const blocked = kind === 'mentor' && !!application && ['submitted', 'changes_requested', 'rejected'].includes(application.status);
  const refresh = () => Promise.all(keys.map(key => client.invalidateQueries({ queryKey: [key] })));
  const mutation = useMutation({
    mutationFn: () => verifyMember(kind, member.id, { verified: true, reviewed, reason: reason.trim(), lock_version: member.lock_version, ...(mentor?.profile ? { profile_version: mentor.profile.version } : {}) }),
    onSuccess: async () => { setOpen(false); await refresh(); toast.success(kind === 'mentor' ? 'Mentor profile verified' : 'Mentee email verified'); },
    onError: failure => { const detail = (failure as { response?: { data?: { detail?: string | string[] } } })?.response?.data?.detail; setError(Array.isArray(detail) ? detail.join(', ') : detail || 'Verification could not be saved. Please try again.'); },
  });
  const reviewLink = application ? `/admin/mentor-applications?application=${application.id}` : `/admin/mentor-applications?q=${encodeURIComponent(member.email)}`;
  return <><button type="button" className={className || 'inline-flex items-center gap-2 rounded-lg border border-green-200 bg-green-50 px-3 py-2 text-xs font-bold text-green-700 disabled:opacity-50'} disabled={verified || !member.capabilities.update || !!mentor && !mentor.profile} title={mentor && !mentor.profile ? 'Complete the mentor profile before verifying it' : undefined} onClick={() => { setError(''); setReason(''); setReviewed(false); setOpen(true); }}><ShieldCheck size={17}/>{verified ? kind === 'mentor' ? 'Verified' : 'Email Verified' : kind === 'mentor' ? 'Verify Mentor' : 'Verify Email'}</button>
    <Dialog open={open} onOpenChange={value => { if (!mutation.isPending) setOpen(value); }}><DialogContent className="max-h-[90dvh] overflow-y-auto rounded-2xl"><DialogHeader><DialogTitle>{kind === 'mentor' ? 'Verify Mentor Profile' : 'Verify Mentee Email'}</DialogTitle><DialogDescription>{kind === 'mentor' ? `Record your review of ${member.full_name}’s profile and supporting qualifications. This does not record a background check or verify their email.` : `Confirm that you have checked ${member.full_name}’s ownership of ${member.email}. This updates email verification only.`}</DialogDescription></DialogHeader>
      {kind === 'mentor' && <p className="rounded-lg bg-violet-50 p-3 text-sm">{blocked ? 'This application needs review or correction. Complete the application review before verifying the profile.' : 'If this mentor has a submitted application, use the application review process.'} <Link className="font-semibold text-violet-700 underline" to={reviewLink}>Review Application</Link></p>}
      {error && <div role="alert" className="space-y-2 rounded-lg bg-red-50 p-3 text-sm text-red-700"><p>{error}</p><button type="button" className="underline" onClick={async () => { await refresh(); setOpen(false); }}>Reload latest details</button></div>}
      <form className="space-y-4" onSubmit={event => { event.preventDefault(); if (!mutation.isPending && !blocked) mutation.mutate(); }}><fieldset disabled={mutation.isPending || blocked} className="space-y-4"><div className="space-y-2"><Label htmlFor={`verification-note-${kind}-${member.id}`}>Verification Note *</Label><Textarea id={`verification-note-${kind}-${member.id}`} required minLength={10} maxLength={1000} value={reason} onChange={event => setReason(event.target.value)} placeholder="Record what you reviewed to confirm verification."/></div><label className="flex items-start gap-2 text-sm"><input type="checkbox" required checked={reviewed} onChange={event => setReviewed(event.target.checked)} className="mt-1 accent-violet-700"/>{kind === 'mentor' ? 'I have reviewed this mentor’s profile and supporting qualifications.' : 'I have confirmed that this email address belongs to this mentee.'}</label></fieldset><div className="flex justify-end gap-3"><Button type="button" variant="outline" disabled={mutation.isPending} onClick={() => setOpen(false)}>Cancel</Button><ButtonLoader type="submit" className="inline-flex items-center gap-2 rounded-lg bg-violet-700 px-4 py-2 text-sm font-bold text-white disabled:opacity-40" loading={mutation.isPending} loadingText="Verifying…" disabled={blocked || !reviewed || reason.trim().length < 10}>Confirm Verification</ButtonLoader></div></form>
    </DialogContent></Dialog>
  </>;
}
