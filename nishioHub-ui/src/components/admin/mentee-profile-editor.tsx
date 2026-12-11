import { usePlatform } from '@/lib/platform-context';
import { AccountPasswordFields } from './account-password-fields';
import { useState, type FormEvent } from 'react';
import { useMutation } from '@tanstack/react-query';
import { GraduationCap, UserRound, Users } from 'lucide-react';
import { PhoneInput } from '@/components/ui/phone-input';
import { MenteeAssignmentPicker } from './mentee-assignment-picker';
import { ProfileEditorLayout, ProfileEditorSection, ProfileEditorField as EditorField, ProfileTagInput, editorInput } from './profile-editor-layout';
import { saveMentee, type ManagedMentee, type MenteeDraft, type MenteeStatus } from '@/lib/admin-mentees-api';
const statuses: MenteeStatus[] = ['active', 'inactive', 'graduated', 'suspended'];
export function MenteeProfileEditor({ mentee, onClose, onSaved }: { mentee: ManagedMentee | null; onClose: () => void; onSaved: () => Promise<void> }) {
  const platform = usePlatform();
  const [confirmation, setConfirmation] = useState('');
  const [form, setForm] = useState<MenteeDraft>(mentee ? { full_name: mentee.full_name, email: mentee.email, phone_number: mentee.phone_number, school: mentee.school || '', grade: mentee.grade || '', location: mentee.location || '', bio: mentee.bio || '', education: mentee.education || '', interests: mentee?.interests || [], status: mentee.status, mentor_id: mentee.assigned_mentor_id, program_id: mentee.primary_program_id, lock_version: mentee.lock_version, profile_version: mentee.profile_version } : { full_name: '', email: '', phone_number: '', school: '', grade: '', location: '', bio: '', education: '', status: 'active', mentor_id: null, program_id: null, password: '' });
  const [interestText, setInterestText] = useState((mentee?.interests || []).join(', '));
  const [names, setNames] = useState({ mentor: mentee?.mentor?.name || '', program: mentee?.program?.title || '' });
  const [error, setError] = useState('');
  const update = <K extends keyof MenteeDraft>(key: K, value: MenteeDraft[K]) => setForm(current => ({ ...current, [key]: value }));
  const save = useMutation({ mutationFn: () => {
    const payload = { ...form, interests: [...new Set(interestText.split(',').map(value => value.trim()).filter(Boolean))] };
    if (mentee) { delete payload.password; if (!mentee.capabilities.status) delete payload.status; if (payload.mentor_id === mentee.assigned_mentor_id) delete payload.mentor_id; if (payload.program_id === mentee.primary_program_id) delete payload.program_id; }
    return saveMentee({ id: mentee?.id, mentee: payload });
  }, onSuccess: async () => { onClose(); await onSaved(); }, onError: failure => {
    const response = (failure as { response?: { status?: number; data?: { detail?: string | string[] } } })?.response;
    const detail = response?.data?.detail;
    setError(response?.status === 409 ? 'These details were updated by someone else. Close this form and reopen it to see the latest changes.' : Array.isArray(detail) ? detail.join(', ') : detail || 'We couldn’t save these changes. Please try again.');
  } });
  function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault(); if (save.isPending) return;
    const interests = [...new Set(interestText.split(',').map(value => value.trim()).filter(Boolean))];
    if (interests.length > 12 || interests.some(value => value.length > 50)) { setError('Add up to 12 interests, using no more than 50 characters for each.'); return; }
    if (!form.full_name.trim()) { setError('Please add the mentee’s full name.'); return; }
    if (!mentee && form.password !== confirmation) { setError('The passwords don’t match. Please enter them again.'); return; }
    if (!mentee && new TextEncoder().encode(form.password || '').length > 72) { setError('Use a password of no more than 72 bytes.'); return; }
    setError(''); save.mutate();
  }
  return <ProfileEditorLayout title={mentee ? 'Edit mentee details' : 'Add a mentee'} submitLabel={mentee ? 'Save changes' : 'Create mentee'} description={mentee ? "Update their details and help them stay connected to the right mentor and program." : "Create their account, add their learning background, and connect them with support."} name={mentee?.full_name || form.full_name || 'New mentee'} email={mentee?.email || form.email || 'Create an account and learning profile'} avatar={mentee?.avatar} role="Mentee" pending={save.isPending} onClose={onClose} onSubmit={submit} error={error && <p role="alert" className="mb-5 rounded-xl border border-red-100 bg-red-50 p-4 text-sm leading-relaxed text-red-700">{error}</p>}>
      <ProfileEditorSection title="Personal & contact details" description="Keep their name and preferred contact details accurate." icon={UserRound}>
        <EditorField id="edit-mentee-name" label="Full name" required><input id="edit-mentee-name" autoFocus className={`w-full px-3 ${editorInput}`} aria-label="Edit mentee full_name" required maxLength={100} autoComplete="name" placeholder="Their full name" value={form.full_name} onChange={event => update('full_name', event.target.value)}/></EditorField>
        <EditorField id="edit-mentee-location" label="City or district"><input id="edit-mentee-location" className={`w-full px-3 ${editorInput}`} maxLength={150} placeholder="e.g. Kampala, Uganda" aria-label="Edit mentee location" value={form.location || ''} onChange={event => update('location', event.target.value)}/></EditorField>
        <EditorField id="edit-mentee-email" label="Email address" required hint={mentee && form.email !== mentee.email ? 'Changing the email signs them out and resets email verification.' : 'Use an address they can access.'}><input id="edit-mentee-email" className={`w-full px-3 ${editorInput}`} type="email" required maxLength={100} autoComplete="email" aria-describedby="edit-mentee-email-hint" aria-label="Edit mentee email" value={form.email} onChange={event => update('email', event.target.value)}/></EditorField>
        <EditorField id="edit-mentee-phone" label="Phone number" required hint="Choose the country code, then enter their number."><PhoneInput initialValueFormat="national" id="edit-mentee-phone" className="h-11 rounded-xl border-slate-200" required aria-label="Edit mentee phone_number" aria-describedby="edit-mentee-phone-hint" value={form.phone_number} onChange={value => update('phone_number', value)}/></EditorField>
      </ProfileEditorSection>
      {!mentee && <ProfileEditorSection title="Account access" description="Set an initial password and share access through your usual secure process." icon={UserRound}><AccountPasswordFields prefix="mentee" minimum={platform.password_min_length} password={form.password || ''} confirmation={confirmation} onPassword={password => update('password', password)} onConfirmation={setConfirmation}/></ProfileEditorSection>}
      <ProfileEditorSection title="Learning background" description="A little context helps the team offer guidance that fits their stage of learning." icon={GraduationCap}>
        <EditorField id="edit-mentee-school" label="School, college or institution"><input id="edit-mentee-school" className={`w-full px-3 ${editorInput}`} aria-label="Edit mentee school" maxLength={150} placeholder="e.g. Makerere University" value={form.school || ''} onChange={event => update('school', event.target.value)}/></EditorField>
        <EditorField id="edit-mentee-grade" label="Class or year" hint="For example: Primary 6, Senior 3, or Year 2."><input id="edit-mentee-grade" className={`w-full px-3 ${editorInput}`} aria-label="Edit mentee grade" aria-describedby="edit-mentee-grade-hint" maxLength={50} placeholder="Their current class or year" value={form.grade || ''} onChange={event => update('grade', event.target.value)}/></EditorField>
        <EditorField id="edit-mentee-education" label="Education or current course" wide><input id="edit-mentee-education" className={`w-full px-3 ${editorInput}`} aria-label="Edit mentee education" maxLength={200} placeholder="e.g. BSc Computer Science, or recently completed Senior 6" value={form.education || ''} onChange={event => update('education', event.target.value)}/></EditorField>
        <EditorField id="edit-mentee-interests" label="Interests & goals" wide><ProfileTagInput id="edit-mentee-interests" label="Mentee interests" value={interestText} onChange={setInterestText} limit={12} placeholder="e.g. Technology, Public speaking, Career planning"/></EditorField>
        <EditorField id="edit-mentee-bio" label="About this mentee" wide hint="Share a short introduction, what they hope to learn, and the guidance they’re looking for."><textarea id="edit-mentee-bio" className="min-h-28 w-full rounded-xl border border-slate-200 bg-white px-3 py-3 text-sm font-normal leading-relaxed outline-none focus:border-violet-400 focus:ring-2 focus:ring-violet-100" aria-label="Mentee bio" aria-describedby="edit-mentee-bio-hint" maxLength={1000} rows={4} placeholder="Tell us a little about their learning journey…" value={form.bio || ''} onChange={event => update('bio', event.target.value)}/><p className="text-right text-[11px] text-slate-400">{(form.bio || '').length.toLocaleString()} / 1,000 characters</p></EditorField>
      </ProfileEditorSection>
      <ProfileEditorSection title="Mentor & program support" description="Connect them with the people and opportunities that support their goals." icon={Users}>
        <div className="min-w-0 space-y-2"><p className="text-sm font-medium text-slate-800">Assigned mentor</p><MenteeAssignmentPicker type="mentors" label="Choose a mentor" activeOnly value={form.mentor_id || null} name={names.mentor} onChange={(value, name) => { update('mentor_id', value); setNames(current => ({ ...current, mentor: name || '' })); }}/><p className="text-xs leading-relaxed text-slate-500">Choose an active mentor, or leave unassigned for now.</p></div>
        <div className="min-w-0 space-y-2"><p className="text-sm font-medium text-slate-800">Primary program</p><MenteeAssignmentPicker type="programs" label="Choose a program" activeOnly value={form.program_id || null} name={names.program} onChange={(value, name) => { update('program_id', value); setNames(current => ({ ...current, program: name || '' })); }}/><p className="text-xs leading-relaxed text-slate-500">Changing this replaces their primary program enrollment.</p></div>
        {mentee?.capabilities.status && <EditorField id="edit-mentee-status" label="Account status" wide hint={form.status === 'inactive' || form.status === 'suspended' ? 'This will block sign-in until the account is activated again.' : form.status === 'graduated' ? 'Marks the mentee as graduated while keeping their account active.' : 'The mentee can sign in and take part in the platform.'}><select id="edit-mentee-status" className={`w-full px-3 ${editorInput}`} aria-label="Edit mentee status" aria-describedby="edit-mentee-status-hint" value={form.status} onChange={event => update('status', event.target.value as MenteeStatus)}>{statuses.map(status => <option key={status} value={status}>{status.charAt(0).toUpperCase() + status.slice(1)}</option>)}</select></EditorField>}
      </ProfileEditorSection>
  </ProfileEditorLayout>;
}
