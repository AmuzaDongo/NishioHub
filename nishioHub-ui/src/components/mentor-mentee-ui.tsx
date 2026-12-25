import type { ReactNode } from 'react';
import { ChevronLeft, ChevronRight, Users } from 'lucide-react';
import type { MenteeState, PageMeta } from '@/lib/mentor-mentees-api';
export const mentorOutline = 'inline-flex items-center justify-center gap-2 rounded-xl border border-violet-200 bg-white px-4 py-2 text-sm font-semibold text-violet-700 hover:bg-violet-50 disabled:cursor-not-allowed disabled:opacity-40';
export const mentorPrimary = 'inline-flex items-center justify-center gap-2 rounded-xl bg-gradient-to-b from-violet-600 to-violet-800 px-5 py-2.5 text-sm font-semibold text-white disabled:cursor-not-allowed disabled:opacity-40';
export const mentorField = 'min-w-0 rounded-xl border border-violet-200 bg-white px-3 py-2 text-sm outline-none focus:border-violet-500 focus:ring-2 focus:ring-violet-100';
export function MenteeStateBadge({ status }: { status: MenteeState | string }) {
  const tone = { active: 'bg-green-100 text-green-800', inactive: 'bg-slate-100 text-slate-700', graduated: 'bg-violet-100 text-violet-800', suspended: 'bg-red-100 text-red-700', completed: 'bg-green-100 text-green-800', pending: 'bg-amber-100 text-amber-800', confirmed: 'bg-blue-100 text-blue-800', cancelled: 'bg-slate-100 text-slate-700' }[status] || 'bg-slate-100 text-slate-700';
  return <span className={`inline-flex items-center gap-1.5 whitespace-nowrap rounded-full px-2.5 py-1 text-xs font-semibold capitalize ${tone}`}><span className="size-1.5 rounded-full bg-current" />{status.replace(/_/g, ' ')}</span>;
}
export function CompletionBar({ value, label }: { value: number; label: string }) {
  return <div className="flex min-w-24 items-center gap-2"><div className="h-2 flex-1 overflow-hidden rounded-full bg-violet-100" role="progressbar" aria-label={label} aria-valuenow={value} aria-valuemin={0} aria-valuemax={100}><div className="h-full rounded-full bg-gradient-to-r from-violet-600 to-violet-500" style={{ width: `${value}%` }} /></div><strong className="text-xs">{value}%</strong></div>;
}
export function MentorPanel({ title, icon: Icon = Users, action, children }: { title: string; icon?: typeof Users; action?: ReactNode; children: ReactNode }) {
  return <section className="mentorship-panel"><div className="mentorship-section-heading mb-4"><h2><Icon size={23} />{title}</h2>{action}</div>{children}</section>;
}
export function MenteePagination({ meta, onPage, disabled = false }: { meta: PageMeta; onPage: (page: number) => void; disabled?: boolean }) {
  const first = meta.total ? (meta.page - 1) * meta.per_page + 1 : 0;
  return <div className="flex flex-wrap items-center justify-between gap-3 border-t border-violet-100 px-4 py-4 text-sm"><p>Showing {first}–{Math.min(meta.page * meta.per_page, meta.total)} of {meta.total.toLocaleString()}</p><div className="flex items-center gap-3"><button aria-label="Previous page" className={mentorOutline} disabled={disabled || meta.page <= 1} onClick={() => onPage(meta.page - 1)}><ChevronLeft size={18} /></button><span>Page {meta.page} of {Math.max(1, meta.total_pages)}</span><button aria-label="Next page" className={mentorOutline} disabled={disabled || meta.page >= meta.total_pages} onClick={() => onPage(meta.page + 1)}><ChevronRight size={18} /></button></div></div>;
}
