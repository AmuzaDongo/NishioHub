import { useState, type FormEvent } from 'react';
import { useMutation } from '@tanstack/react-query';
import { BadgeCheck, KeyRound, Settings2, ShieldCheck, UserRound } from 'lucide-react';
import { Input } from '@/components/ui/input';
import { Switch } from '@/components/ui/switch';
import { PhoneInput } from '@/components/ui/phone-input';
import { usePlatform } from '@/lib/platform-context';
import { createAdminUser, updateAdminUser, type AdminUser, roleKind, roleTitle, type UserRole, type UserPayload } from '@/lib/admin-users-api';
import { ProfileEditorLayout, ProfileEditorSection, ProfileEditorField as Field, editorInput } from './profile-editor-layout';
import { UserPhotoField } from './user-photo-field';
import { AccountPasswordFields } from './account-password-fields';
export function UserAccountEditor({ roles, superAdmin, defaultRoleId, onClose, onSaved, onReload, existing }: { onReload?: () => Promise<void>; existing?: AdminUser; roles: UserRole[]; superAdmin: boolean; defaultRoleId: number; onClose: () => void; onSaved: () => Promise<void> }) {
  const platform = usePlatform();
  const available = roles.filter(role => superAdmin || !['admin', 'superadmin'].includes(roleKind(role.name)));
  const initial = available.find(role => role.id === defaultRoleId) || available.find(role => roleKind(role.name) === 'mentee') || available[0];
  const [form, setForm] = useState<UserPayload>(existing ? { full_name: existing.full_name, email: existing.email, phone_number: existing.phone_number, affiliation: existing.affiliation || '', role_ids: existing.roles.map(role => role.id), primary_role_id: existing.primary_role_id || existing.roles[0]?.id || 0, is_active: existing.is_active, is_verified: existing.is_verified, lock_version: existing.lock_version } : { full_name: '', email: '', phone_number: '', affiliation: '', password: '', role_ids: initial ? [initial.id] : [], primary_role_id: initial?.id || 0, is_active: true, is_verified: false });
  const [photo, setPhoto] = useState<File | null>(null);
  const [photoChecking, setPhotoChecking] = useState(false);
  const [confirmation, setConfirmation] = useState('');
  const [error, setError] = useState('');
  const [conflict, setConflict] = useState(false);
  const save = useMutation({ mutationFn: () => {
    if (!existing) return createAdminUser(form);
    const { full_name, email, phone_number, affiliation, role_ids, primary_role_id, lock_version } = form;
    return updateAdminUser({ id: existing.id, avatar: photo, user: { full_name, email, phone_number, affiliation, role_ids, primary_role_id, lock_version,
      ...(existing.capabilities.status && form.is_active !== existing.is_active ? { is_active: form.is_active } : {}) } });
  }, onSuccess: async () => { onClose(); await onSaved(); }, onError: failure => {
    const response = (failure as { response?: { status?: number; data?: { detail?: string | string[] } } })?.response;
    const detail = response?.data?.detail;
    setConflict(response?.status === 409);
    setError(response?.status === 409 ? 'This account was updated by someone else. Close and refresh to see the latest details before editing again.' : Array.isArray(detail) ? detail.join(', ') : detail || 'We couldn’t save this account. Please check the details and try again.');
  } });
  function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault(); if (save.isPending || photoChecking) return;
    if (!form.role_ids.length || !form.role_ids.includes(form.primary_role_id)) { setError('Choose a primary role for this account.'); return; }
    if (!existing && form.password !== confirmation) { setError('The passwords don’t match. Please enter them again.'); return; }
    if (!existing && new TextEncoder().encode(form.password || '').length > 72) { setError('Use a password of no more than 72 bytes.'); return; }
    if (form.role_ids.length > 20) { setError('Choose no more than 20 roles for this account.'); return; }
    setConflict(false); setError(''); save.mutate();
  }
  return <ProfileEditorLayout title={existing ? "Edit user details" : "Add a user"} description={existing ? "Keep their contact details and workspace roles up to date." : "Create their account and choose the workspace they’ll use."} name={form.full_name || 'New user'} email={form.email || 'Add their contact details below'} avatar={existing?.avatar} role={roleTitle(available.find(role => role.id === form.primary_role_id)?.name || 'user')} submitLabel={existing ? "Save changes" : "Create user"} pending={save.isPending || photoChecking} onClose={onClose} onSubmit={submit} error={error && <div role="alert" className="mb-5 rounded-xl border border-red-100 bg-red-50 p-4 text-sm text-red-700"><p>{error}</p>{conflict && onReload && <button type="button" className="mt-2 font-medium underline" onClick={async () => { onClose(); await onReload(); }}>Close and refresh</button>}</div>}>
    {existing && <UserPhotoField name={form.full_name || existing.full_name} current={existing.avatar} file={photo} onChange={setPhoto} onChecking={setPhotoChecking}/>}
    <ProfileEditorSection title="Personal & contact details" description="Use an email address and phone number that belong to this person." icon={UserRound}>
      <Field id="user-create-name" label="Full name" required><Input id="user-create-name" className={editorInput} autoFocus required maxLength={100} autoComplete="name" value={form.full_name} onChange={event => setForm({ ...form, full_name: event.target.value })}/></Field>
      <Field id="user-create-organization" label="Organisation or workplace"><Input id="user-create-organization" className={editorInput} maxLength={150} value={form.affiliation} onChange={event => setForm({ ...form, affiliation: event.target.value })}/></Field>
      <Field id="user-create-email" label="Email address" required hint={existing && form.email !== existing.email ? "Changing the email signs them out and resets email verification." : undefined}><Input id="user-create-email" aria-describedby={existing && form.email !== existing.email ? "user-create-email-hint" : undefined} className={editorInput} type="email" required maxLength={100} autoComplete="email" value={form.email} onChange={event => setForm({ ...form, email: event.target.value })}/></Field>
      <Field id="user-create-phone" label="Phone number" required><PhoneInput id="user-create-phone" initialValueFormat="national" className="h-11 rounded-xl border-slate-200" required value={form.phone_number} onChange={phone_number => setForm({ ...form, phone_number })}/></Field>
    </ProfileEditorSection>
    <ProfileEditorSection title="Role & workspace" description="Choose their main workspace. Add other roles only when they need those features." icon={ShieldCheck}>
      <Field id="user-create-role" label="Primary role" required wide><select id="user-create-role" className={`${editorInput} w-full px-3`} required value={form.primary_role_id || ''} onChange={event => { const id = Number(event.target.value); setForm({ ...form, primary_role_id: id, role_ids: [...new Set([...(existing ? form.role_ids : form.role_ids.filter(roleId => roleId !== form.primary_role_id)), id])] }); }}><option value="" disabled>Choose a role</option>{available.map(role => <option key={role.id} value={role.id}>{roleTitle(role.name)}</option>)}</select></Field>
      <fieldset className="sm:col-span-2"><legend className="mb-3 text-sm font-medium text-slate-800">Assigned roles</legend><div className="grid gap-3 sm:grid-cols-3">{available.map(role => <label key={role.id} className="flex items-center gap-3 rounded-xl border border-slate-200 p-3 text-sm"><input type="checkbox" className="accent-violet-700" checked={form.role_ids.includes(role.id)} aria-label={`Assign ${roleTitle(role.name)}`} disabled={role.id === form.primary_role_id} onChange={event => setForm({ ...form, role_ids: event.target.checked ? [...form.role_ids, role.id] : form.role_ids.filter(id => id !== role.id) })}/>{roleTitle(role.name)}{role.id === form.primary_role_id && <span className="ml-auto text-xs text-violet-700">Primary</span>}</label>)}</div></fieldset>
      {existing && <p className="sm:col-span-2 text-xs leading-relaxed text-slate-500">Changes to their email or roles will sign them out so their next sign-in uses the updated access.</p>}
    </ProfileEditorSection>
    {existing && <ProfileEditorSection title="Account access" description="Review their sign-in status and email verification." icon={Settings2}>
      <div className="sm:col-span-2 flex items-start justify-between gap-4 rounded-xl border border-slate-200 p-4"><div><label htmlFor="user-account-active" className="text-sm font-medium text-slate-800">Allow this user to sign in</label><p id="user-account-active-hint" className="mt-1.5 text-xs leading-relaxed text-slate-500">{!existing.capabilities.status ? 'Your permissions do not allow changing this account’s status.' : form.is_active ? 'Their account will be active and they can use their assigned workspaces.' : 'Saving will sign them out and block sign-in until the account is activated again. Their records are retained.'}</p></div><Switch id="user-account-active" className="mt-0.5 shrink-0" aria-describedby="user-account-active-hint" disabled={!existing.capabilities.status} checked={form.is_active} onCheckedChange={is_active => setForm({ ...form, is_active })}/></div>
      <div className="sm:col-span-2 flex items-start gap-3 rounded-xl bg-violet-50 p-4"><BadgeCheck size={20} className="mt-0.5 shrink-0 text-violet-600"/><div><p className="text-sm font-medium text-slate-800">{existing.is_verified && form.email.trim().toLowerCase() === existing.email ? 'Email verified' : 'Email not verified'}</p><p className="mt-1 text-xs leading-relaxed text-slate-500">Email verification is managed separately. Changing their email resets verification.</p></div></div>
    </ProfileEditorSection>}
    {!existing && <ProfileEditorSection title="Account access" description="Set an initial password, then share it through your usual secure process." icon={KeyRound}><AccountPasswordFields prefix="user-create" minimum={platform.password_min_length} password={form.password || ''} confirmation={confirmation} onPassword={password => setForm({ ...form, password })} onConfirmation={setConfirmation}/></ProfileEditorSection>}
    {!existing && <p className="rounded-xl bg-violet-50 p-4 text-xs leading-relaxed text-violet-900">This account will be active. Email verification is completed separately. Use Add Mentor or Add Mentee in their directories to create their full profile and assignments together.</p>}
  </ProfileEditorLayout>;
}
