import { useEffect, useRef, useState, type FormEvent } from 'react';
import { useNavigate } from 'react-router-dom';
import { useAuth } from '@/lib/auth-context';
import { toast } from 'sonner';
import { useMutation } from '@tanstack/react-query';
import { CreditCard, LayoutDashboard, Search, Settings, ShieldCheck, Users, type LucideIcon } from 'lucide-react';
import { Dialog, DialogContent, DialogDescription, DialogHeader, DialogTitle } from '@/components/ui/dialog';
import { Input } from '@/components/ui/input';
import { Textarea } from '@/components/ui/textarea';
import { ButtonLoader } from '@/components/loaders/ButtonLoader';
import { ProfileEditorField as Field, editorInput } from './profile-editor-layout';
import { createAdminRole, roleTitle, updateAdminRole, type ManagedRole } from '@/lib/admin-users-api';
const groups: Record<string, { title: string; description: string; icon: LucideIcon }> = {
  users: { title: 'Users & accounts', description: 'Manage contact details, account access and user records.', icon: Users },
  roles: { title: 'Roles & permissions', description: 'View roles and manage the access they provide.', icon: ShieldCheck },
  dashboard: { title: 'Dashboard & platform content', description: 'View operations and manage programs, sessions, events and resources.', icon: LayoutDashboard },
  finance: { title: 'Finance & payments', description: 'View financial records and manage pricing, approvals and payment services.', icon: CreditCard },
  system: { title: 'Platform settings', description: 'Manage the platform’s configuration.', icon: Settings },
};
const normalizeName = (name: string) => name.trim().toLowerCase().replace(/[\s-]+/g, '_');
const samePermissions = (a: string[], b: string[]) => [...new Set(a)].sort().join('|') === [...new Set(b)].sort().join('|');
export function RoleEditor({ role, catalog, actorPermissions, onClose, onSaved, onReload }: { role: ManagedRole | null; catalog: Record<string, string>; actorPermissions: string[]; onClose: () => void; onSaved: () => Promise<void>; onReload: () => Promise<void> }) {
  const { logout } = useAuth();
  const navigate = useNavigate();
  const [name, setName] = useState(role?.name || '');
  const [description, setDescription] = useState(role?.description || '');
  const [permissions, setPermissions] = useState<string[]>([...new Set(role?.permissions || [])]);
  const [search, setSearch] = useState('');
  const [error, setError] = useState('');
  const [conflict, setConflict] = useState(false);
  const errorRef = useRef<HTMLDivElement>(null);
  useEffect(() => { if (error) errorRef.current?.focus(); }, [error]);
  const memberRole = !!role?.builtin && !role.administrative;
  const canToggle = (key: string) => !memberRole && actorPermissions.includes(key);
  const nameChanged = !!role?.capabilities.rename && normalizeName(name) !== role.name;
  const permissionsChanged = !!role && !samePermissions(permissions, role.permissions);
  const changed = !role || nameChanged || description.trim() !== (role.description || '') || permissionsChanged;
  const save = useMutation({ mutationFn: () => {
    if (!role) return createAdminRole({ name: normalizeName(name), description: description.trim(), permissions });
    return updateAdminRole({ id: role.id, role: { lock_version: role.lock_version,
      ...(nameChanged ? { name: normalizeName(name) } : {}),
      ...(description.trim() !== (role.description || '') ? { description: description.trim() } : {}),
      ...(permissionsChanged ? { permissions } : {}) } });
  }, onSuccess: async result => { onClose(); if (result.actor_session_revoked) { logout(); navigate('/login', { replace: true }); toast.success('Role updated. Please sign in again to use your updated access.'); return; } await onSaved(); }, onError: failure => {
    const response = (failure as { response?: { status?: number; data?: { detail?: string | string[] } } })?.response;
    const detail = response?.data?.detail;
    setConflict(response?.status === 409);
    setError(response?.status === 409 ? 'This role was updated by someone else. Close and refresh to review the latest permissions before editing again.' : Array.isArray(detail) ? detail.join(', ') : detail || 'We couldn’t save this role. Check the details and try again.');
  } });
  function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault(); if (save.isPending || conflict || !changed) return;
    if ((!role || role.capabilities.rename) && !/^[a-z][a-z0-9_]{1,49}$/.test(normalizeName(name))) { setError('Use a role name with 2–50 letters, numbers or underscores, starting with a letter.'); return; }
    setError(''); save.mutate();
  }
  const entries = Object.entries(catalog);
  const term = search.trim().toLowerCase();
  const visible = entries.filter(([key, label]) => `${key} ${label} ${groups[key.split('.')[0]]?.title || ''}`.toLowerCase().includes(term));
  const groupKeys = [...new Set(visible.map(([key]) => key.split('.')[0]))];
  const toggleGroup = (keys: string[], select: boolean) => setPermissions(current => select ? [...new Set([...current, ...keys])] : current.filter(key => !keys.includes(key)));
  return <Dialog open onOpenChange={open => { if (!open && !save.isPending) onClose(); }}><DialogContent className="flex max-h-[92dvh] w-[calc(100%-1.5rem)] max-w-4xl flex-col gap-0 overflow-hidden rounded-3xl border-violet-100 p-0">
    <DialogHeader className="shrink-0 border-b border-violet-100 bg-gradient-to-r from-violet-50 to-white px-5 pb-5 pt-6 text-left sm:px-7"><div className="flex items-start gap-3 pr-6"><span className="rounded-2xl bg-violet-100 p-3 text-violet-700"><ShieldCheck size={26}/></span><div><DialogTitle className="text-2xl font-bold tracking-tight text-slate-950">{role ? 'Edit role & permissions' : 'Add a role'}</DialogTitle><DialogDescription className="pt-1 text-sm leading-relaxed text-slate-600">{role ? `Review the access assigned to ${roleTitle(role.name)}.` : 'Give this role a clear purpose and choose the permissions it needs.'}</DialogDescription></div></div><div className="!mt-4 flex flex-wrap gap-2 text-xs"><span className="rounded-full bg-white px-3 py-1.5 font-medium text-violet-700 ring-1 ring-violet-100">{role?.builtin ? 'Built-in role' : 'Custom role'}</span><span className="rounded-full bg-white px-3 py-1.5 text-slate-600 ring-1 ring-slate-100">{permissions.length} permissions selected</span>{role && <span className="rounded-full bg-white px-3 py-1.5 text-slate-600 ring-1 ring-slate-100">{role.user_count.toLocaleString()} assigned {role.user_count === 1 ? 'user' : 'users'}</span>}</div></DialogHeader>
    <form className="flex min-h-0 flex-1 flex-col" onSubmit={submit}><div className="min-h-0 flex-1 overflow-y-auto px-5 py-6 sm:px-7">
      {error && <div ref={errorRef} tabIndex={-1} role="alert" className="mb-5 rounded-xl border border-red-100 bg-red-50 p-4 text-sm text-red-700 outline-none"><p>{error}</p>{conflict && <button type="button" className="mt-2 font-medium underline" onClick={async () => { onClose(); await onReload(); }}>Close and refresh</button>}</div>}
      <fieldset disabled={save.isPending} className="space-y-6 disabled:opacity-60">
        <section className="grid gap-5 sm:grid-cols-2" aria-label="Role details">
          <Field id="role-name" label="Role name" required hint={role && !role.capabilities.rename ? 'Built-in role names stay the same so their workspaces continue to work.' : 'Use 2–50 lowercase letters, numbers or underscores. Spaces become underscores when you leave this field.'}><Input id="role-name" className={editorInput} autoFocus required maxLength={50} readOnly={!!role && !role.capabilities.rename} aria-describedby="role-name-hint" value={name} onBlur={() => { if (!role || role.capabilities.rename) setName(normalizeName(name)); }} onChange={event => setName(event.target.value)} placeholder="e.g. learning_coordinator"/></Field>
          <Field id="role-description" label="What is this role for?" hint={`${description.length} / 300 characters`}><Textarea id="role-description" className="min-h-24 rounded-xl border-slate-200 text-sm font-normal leading-relaxed" maxLength={300} rows={3} aria-describedby="role-description-hint" value={description} onChange={event => setDescription(event.target.value)} placeholder="Describe who uses this role and what they look after."/></Field>
        </section>
        <section aria-label="Role permissions"><header className="mb-4"><h3 className="text-base font-semibold text-slate-900">Permissions</h3><p className="mt-1 text-xs leading-relaxed text-slate-500">Administration permissions apply to accounts with Admin access. A member role on its own keeps its normal mentor, learner or organisation workspace.</p></header>
          {memberRole && <p className="mb-4 rounded-xl border border-violet-100 bg-violet-50 p-3 text-xs leading-relaxed text-violet-900">You can update this member role’s description. Its administration permissions are read-only.</p>}
          <label className="relative mb-4 block"><Search size={18} className="absolute left-3 top-3 text-violet-600"/><Input aria-label="Search permissions" className={`${editorInput} pl-10`} value={search} onChange={event => setSearch(event.target.value)} placeholder="Find a permission, such as users, reports or settings…"/></label>
          <div className="space-y-4">{groupKeys.map(groupKey => {
            const group = groups[groupKey] || { title: roleTitle(groupKey), description: 'Additional platform permissions.', icon: ShieldCheck };
            const items = visible.filter(([key]) => key.split('.')[0] === groupKey);
            const editable = items.filter(([key]) => canToggle(key)).map(([key]) => key);
            const allSelected = editable.length > 0 && editable.every(key => permissions.includes(key));
            const Icon = group.icon;
            return <section key={groupKey} className="overflow-hidden rounded-2xl border border-violet-100" aria-label={`${group.title} permissions`}><header className="flex flex-wrap items-start justify-between gap-3 bg-violet-50/60 p-4"><div className="flex items-start gap-3"><Icon size={21} className="mt-0.5 shrink-0 text-violet-700"/><div><h4 className="text-sm font-semibold text-slate-900">{group.title}</h4><p className="mt-1 max-w-md text-xs leading-relaxed text-slate-500">{group.description}</p></div></div>{editable.length > 0 && <button type="button" className="text-xs font-semibold text-violet-700 hover:underline" onClick={() => toggleGroup(editable, !allSelected)}>{allSelected ? 'Clear' : 'Select'} {term ? 'shown' : 'available'}</button>}</header><div className="grid gap-px bg-violet-100 sm:grid-cols-2">{items.map(([key, label]) => <label key={key} className={`flex items-start gap-3 bg-white p-4 ${canToggle(key) ? 'cursor-pointer hover:bg-violet-50/40' : 'text-slate-500'}`}><input type="checkbox" className="mt-1 size-4 shrink-0 accent-violet-700" aria-label={label} checked={permissions.includes(key)} disabled={!canToggle(key)} onChange={event => toggleGroup([key], event.target.checked)}/><span className="min-w-0 text-sm leading-relaxed">{label}{!canToggle(key) && <small className="mt-1 block text-xs text-slate-400">{memberRole ? 'Read-only for member roles' : 'Outside your available permissions'}</small>}</span></label>)}</div></section>;
          })}{!visible.length && <p className="rounded-xl border border-dashed border-violet-200 p-8 text-center text-sm text-slate-500">{entries.length ? 'No permissions match this search.' : 'No permissions are available. Close and refresh the roles list.'}</p>}</div>
        </section>
        <p className="rounded-xl bg-violet-50 p-4 text-xs leading-relaxed text-violet-900">{!role ? 'Save this role, then assign it to users from Edit User. Permissions do not take effect until the role is assigned.' : permissionsChanged ? `Changing permissions will sign out ${role.user_count.toLocaleString()} assigned ${role.user_count === 1 ? 'user' : 'users'} so their next sign-in uses the updated access.` : 'Updating the description keeps existing sign-in sessions active. Permission changes take effect when assigned users sign in again.'}</p>
      </fieldset>
    </div><footer className="flex shrink-0 items-center justify-end gap-3 border-t border-slate-100 bg-white px-5 py-4 sm:px-7"><button type="button" className="h-11 flex-1 rounded-xl border border-slate-200 px-5 text-sm font-medium sm:flex-none" disabled={save.isPending} onClick={onClose}>Cancel</button><ButtonLoader type="submit" className="inline-flex h-11 flex-1 items-center justify-center gap-2 rounded-xl bg-violet-700 px-6 text-sm font-semibold text-white hover:bg-violet-800 disabled:opacity-50 sm:flex-none" disabled={!changed || conflict || !entries.length || !!role && !role.capabilities.edit} loading={save.isPending} loadingText="Saving role…">{role ? 'Save changes' : 'Create role'}</ButtonLoader></footer></form>
  </DialogContent></Dialog>;
}
