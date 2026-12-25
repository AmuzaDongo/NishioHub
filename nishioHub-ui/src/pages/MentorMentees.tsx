import { useDeferredValue } from 'react';
import { Link, useSearchParams } from 'react-router-dom';
import { useQuery } from '@tanstack/react-query';
import { ArrowDown, ArrowUp, ArrowUpDown, CalendarDays, CheckCircle2, Eye, GraduationCap, RotateCcw, Search, Users } from 'lucide-react';
import { MentorPortrait, MentorWorkspace } from '@/components/layout/mentor-workspace';
import { CompletionBar, MenteePagination, MenteeStateBadge, mentorField, mentorOutline, mentorPrimary } from '@/components/mentor-mentee-ui';
import { DashboardSkeleton } from '@/components/loaders/DashboardSkeleton';
import { useAuth } from '@/lib/auth-context';
import { hasRole } from '@/lib/utils';
import { getMyMentees, type MenteeListFilters } from '@/lib/mentor-mentees-api';
import { operationError } from '@/components/admin/dashboard-operations';
import './mentor-mentees.css';

export default function MentorMentees() {
  const { user } = useAuth();
  const [params, setParams] = useSearchParams();
  const filters: MenteeListFilters = { q: params.get('q') || '', status: params.get('status') || 'all', connection: params.get('connection') || 'all', program_id: params.get('program_id') || '', sort: params.get('sort') || 'name', direction: params.get('direction') || 'asc', page: Number(params.get('page')) || 1, per_page: Number(params.get('per_page')) || 10 };
  const deferred = useDeferredValue(filters.q);
  const query = useQuery({ queryKey: ['mentor-mentees', user?.id, { ...filters, q: deferred }], queryFn: () => getMyMentees({ ...filters, q: deferred }), enabled: !!user && hasRole(user, 'mentor'), placeholderData: previous => previous });
  const data = query.data;
  const change = (patch: Partial<MenteeListFilters>) => setParams(current => { const next = new URLSearchParams(current); next.set('page', '1'); Object.entries(patch).forEach(([key, value]) => value === '' || value === 'all' ? next.delete(key) : next.set(key, String(value))); return next; }, { replace: true });
  const sort = (key: string) => change({ sort: key, direction: filters.sort === key && filters.direction === 'asc' ? 'desc' : 'asc' });
  function sortHeader(label: string, column: string) {
    return <th aria-sort={filters.sort === column ? filters.direction === 'asc' ? 'ascending' : 'descending' : 'none'}><button onClick={() => sort(column)} className="inline-flex items-center gap-2">{label}{filters.sort === column ? filters.direction === 'asc' ? <ArrowUp size={14} /> : <ArrowDown size={14} /> : <ArrowUpDown size={14} />}</button></th>;
  }
  return <MentorWorkspace title="My Mentees" search={filters.q} onSearch={q => change({ q })}>
    <div className="mentorship-page-heading"><div><h1><Users size={33} />My Mentees</h1><p>Get to know your learners, review your sessions and support their progress.</p></div><Link className={mentorPrimary} to={`/mentors/${user?.id}`}>View Your Mentor Profile</Link></div>
    {query.isPending ? <DashboardSkeleton variant="list" statCount={4} /> : query.isError ? <div className="mentorship-panel space-y-4" role="alert"><h2>We couldn’t load your mentees</h2><p>{operationError(query.error)}</p><button className={mentorOutline} onClick={() => query.refetch()}>Try again</button></div> : data && <>
      <div className="mentor-dashboard-stats">{[
        { label: 'My Mentees', value: data.stats.total, icon: Users, tone: 'purple' },
        { label: 'Active Mentees', value: data.stats.active, icon: GraduationCap, tone: 'blue' },
        { label: 'Sessions Completed', value: data.stats.completed_sessions, icon: CheckCircle2, tone: 'green' },
        { label: 'Upcoming Sessions', value: data.stats.upcoming_sessions, icon: CalendarDays, tone: 'amber' },
      ].map(metric => <article className={`mentor-dashboard-stat ${metric.tone}`} key={metric.label}><span><metric.icon size={30} /></span><div><strong>{metric.value.toLocaleString()}</strong><p>{metric.label}</p></div></article>)}</div>
      <div className="mentor-mentee-status-tabs" aria-label="Filter by account status">{['all', 'active', 'inactive', 'graduated', 'suspended'].map(state => <button key={state} aria-pressed={filters.status === state} onClick={() => change({ status: state })}>{state === 'all' ? 'All Mentees' : state}<span>{state === 'all' ? data.stats.total : data.statuses[state as keyof typeof data.statuses]}</span></button>)}</div>
      <section className="mentorship-panel !p-0" aria-label="Mentee list">
        <div className="mentor-mentee-filters"><div className="mentor-mentee-search"><Search size={18} /><input aria-label="Search the mentee table" placeholder="Search by name, school or grade…" value={filters.q} onChange={event => change({ q: event.target.value })} /></div><select aria-label="Filter by program" className={mentorField} value={filters.program_id} onChange={event => change({ program_id: event.target.value })}><option value="">All Shared Programs</option>{data.programs.map(program => <option key={program.id} value={program.id}>{program.title}</option>)}</select><select aria-label="Filter by connection" className={mentorField} value={filters.connection} onChange={event => change({ connection: event.target.value })}><option value="all">All Connections</option><option value="assigned">Assigned to Me</option><option value="booked">Booked with Me</option></select><button className={mentorOutline} onClick={() => setParams({})}><RotateCcw size={16} />Reset</button></div>
        <div className="overflow-x-auto" aria-busy={query.isFetching}><table className="mentor-mentee-table"><thead><tr>{sortHeader('Mentee', 'name')}{sortHeader('School / Grade', 'school')}<th>Shared Programs</th>{sortHeader('Completed Sessions', 'sessions')}{sortHeader('Session Progress', 'progress')}<th>Status</th><th>Actions</th></tr></thead><tbody>{data.mentees.map(mentee => <tr key={mentee.id}><td><Link className="mentor-mentee-person" to={`/mentor/mentees/${mentee.id}`}><MentorPortrait name={mentee.name} avatar={mentee.avatar} /><span><strong>{mentee.name}</strong><small>{mentee.assigned ? 'Assigned to you' : 'Booked with you'}</small></span></Link></td><td>{mentee.school || 'Not provided'}<small className="block text-slate-500">{mentee.grade || 'Grade not provided'}</small></td><td><div className="flex max-w-56 flex-wrap gap-1">{mentee.programs.length ? mentee.programs.map(program => <Link className="mentor-program-chip" key={program.id} to={`/programs/${program.id}`}>{program.title}</Link>) : <span className="text-slate-500">No shared programs</span>}</div></td><td>{mentee.completed_sessions} <span className="text-slate-500">/ {mentee.total_sessions}</span></td><td><CompletionBar value={mentee.progress} label={`${mentee.name}: completed sessions with you`} /></td><td><MenteeStateBadge status={mentee.status} /></td><td><Link className="mentor-icon-link" aria-label={`View ${mentee.name}`} to={`/mentor/mentees/${mentee.id}`}><Eye size={18} /></Link></td></tr>)}{!data.mentees.length && <tr><td colSpan={7}><div className="mentor-empty text-center"><Users size={32} className="mx-auto mb-3 text-violet-500" /><h2>No mentees found</h2><p className="mt-2">{filters.q || filters.status !== 'all' || filters.connection !== 'all' || filters.program_id ? 'Try a different search or reset your filters.' : 'Mentees appear here when an administrator assigns them to you or they book a session with you.'}</p></div></td></tr>}</tbody></table></div>
        <MenteePagination meta={data.meta} onPage={page => change({ page })} disabled={query.isFetching} /><div className="flex justify-end gap-2 px-4 pb-4"><label htmlFor="mentee-page-size" className="text-sm">Rows per page</label><select id="mentee-page-size" className={mentorField} value={filters.per_page} onChange={event => change({ per_page: Number(event.target.value) })}>{[5, 10, 25, 50].map(size => <option key={size}>{size}</option>)}</select></div>
      </section><p className="mentorship-progress-note mt-3">Statistics cover all your mentees. Session progress measures completed, non-cancelled bookings with you. Shared programs are programs you mentor.</p>
    </>}
  </MentorWorkspace>;
}
