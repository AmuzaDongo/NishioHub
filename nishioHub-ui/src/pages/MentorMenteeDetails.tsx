import { useDeferredValue, useState } from 'react';
import { Link, useNavigate, useParams, useSearchParams } from 'react-router-dom';
import { useQuery } from '@tanstack/react-query';
import { ArrowLeft, ArrowRight, BarChart3, CalendarDays, CheckCircle2, Clock, GraduationCap, History, MessageSquare, Star, Target, UserRound, Users } from 'lucide-react';
import { MentorPortrait, MentorWorkspace } from '@/components/layout/mentor-workspace';
import { CompletionBar, MenteePagination, MenteeStateBadge, MentorPanel, mentorField, mentorOutline, mentorPrimary } from '@/components/mentor-mentee-ui';
import { DashboardSkeleton } from '@/components/loaders/DashboardSkeleton';
import { TableSkeleton } from '@/components/loaders/TableSkeleton';
import { BookingSessionContent } from '@/components/booking-session-content';
import { useAuth } from '@/lib/auth-context';
import { useMessaging } from '@/lib/messaging-context';
import { hasRole } from '@/lib/utils';
import { getMyMentee, getMyMenteeRecords, type MenteeReview, type MenteeSession } from '@/lib/mentor-mentees-api';
import { operationError } from '@/components/admin/dashboard-operations';
import './mentor-mentees.css';

const tabs = [
  { key: 'overview', label: 'Overview', icon: UserRound },
  { key: 'sessions', label: 'Sessions', icon: CalendarDays },
  { key: 'progress', label: 'Program Progress', icon: BarChart3 },
  { key: 'goals', label: 'Program Goals', icon: Target },
  { key: 'reviews', label: 'Reviews', icon: Star },
  { key: 'activity', label: 'Recent Activity', icon: History },
] as const;
export default function MentorMenteeDetails() {
  const { id = '' } = useParams();
  const { user } = useAuth();
  const navigate = useNavigate();
  const { getOrCreateConversation } = useMessaging();
  const [params, setParams] = useSearchParams();
  const [search, setSearch] = useState('');
  const [messaging, setMessaging] = useState(false);
  const q = useDeferredValue(search);
  const tab = tabs.find(item => item.key === params.get('tab'))?.key || 'overview';
  const page = Number(params.get('page')) || 1;
  const status = params.get('status') || 'all';
  const allowed = !!user && hasRole(user, 'mentor');
  const query = useQuery({ queryKey: ['mentor-mentee', user?.id, id], queryFn: () => getMyMentee(id), enabled: allowed, retry: false });
  const paged = tab === 'sessions' || tab === 'reviews' || tab === 'activity';
  const records = useQuery({ queryKey: ['mentor-mentee-records', user?.id, id, tab, page, q, status], queryFn: () => getMyMenteeRecords<MenteeSession | MenteeReview>(id, tab, { page, q, status }), enabled: allowed && !!query.data && paged, retry: false });
  const data = query.data;
  const mentee = data?.mentee;
  const changeTab = (next: string) => { setSearch(''); setParams({ tab: next }); };
  const searchChange = (value: string) => { setSearch(value); if (page !== 1) setParams({ tab, status }); };
  const date = (value: string) => new Date(value).toLocaleString(undefined, { timeZone: data?.timezone || 'Africa/Kampala', dateStyle: 'medium', timeStyle: 'short' });
  const day = (value: string | null) => value ? new Date(`${value}T12:00:00`).toLocaleDateString(undefined, { dateStyle: 'medium' }) : 'Not set';
  const matches = (value: string) => value.toLowerCase().includes(q.trim().toLowerCase());
  async function message() {
    if (!mentee || messaging) return;
    setMessaging(true);
    try { const conversation = await getOrCreateConversation(String(mentee.id)); if (conversation) navigate(`/messages/${conversation}`); }
    finally { setMessaging(false); }
  }
  function renderSessions(items: MenteeSession[]) {
    return <div className="overflow-x-auto"><table className="mentor-mentee-table"><thead><tr><th>Session</th><th>Date & Time</th><th>Duration</th><th>Status</th><th>Actions</th></tr></thead><tbody>{items.map(session => <tr key={session.id}><td><Link className="font-semibold text-violet-700 hover:underline" to={`/mentor/sessions/${session.id}`}>{session.title}</Link></td><td>{date(session.scheduled_at)}</td><td>{session.duration} min</td><td><MenteeStateBadge status={session.status} /></td><td><div className="flex flex-wrap gap-2"><Link className={mentorOutline} to={`/mentor/sessions/${session.id}`}>View Session</Link><BookingSessionContent id={session.id} /></div></td></tr>)}</tbody></table>{!items.length && <p className="mentor-empty">No sessions in this view yet.</p>}</div>;
  }
  const allSessions = () => <button className="mentorship-text-action" onClick={() => changeTab('sessions')}>View all <ArrowRight size={16} /></button>;
  return <MentorWorkspace title={mentee?.name || 'Mentee Details'} search={search} onSearch={searchChange} detail>
    <div className="mentorship-page-heading"><div><h1><Users size={32} />Mentee Details</h1><p>Understand your mentee’s progress and plan your next conversation.</p></div><Link className={mentorOutline} to="/mentor/mentees"><ArrowLeft size={17} />Back to My Mentees</Link></div>
    {query.isPending ? <DashboardSkeleton variant="details" statCount={4} /> : query.isError ? <section className="mentorship-panel space-y-4" role="alert"><h2>We couldn’t open this mentee</h2><p>{operationError(query.error)}</p><p className="text-sm text-slate-500">This learner may no longer be assigned to you or have a booking with you.</p><button className={mentorOutline} onClick={() => query.refetch()}>Try again</button></section> : data && mentee && <>
      <section className="mentorship-panel mentor-mentee-hero"><MentorPortrait name={mentee.name} avatar={mentee.avatar} large /><div className="min-w-0 flex-1"><div className="flex flex-wrap items-center gap-3"><h2 className="!text-2xl">{mentee.name}</h2><MenteeStateBadge status={mentee.status} /></div><p className="mt-2 text-sm text-slate-600">{[mentee.grade, mentee.school].filter(Boolean).join(' · ') || 'School and grade not provided'}</p><p className="mt-2 text-sm font-semibold text-violet-700">{mentee.assigned ? 'Assigned to you' : 'Connected through your mentorship sessions'}</p><div className="mt-3 flex flex-wrap gap-2">{mentee.programs.map(program => <Link className="mentor-program-chip" key={program.id} to={`/programs/${program.id}`}>{program.title}</Link>)}</div></div><div className="mentor-mentee-hero-actions"><button className={mentorPrimary} onClick={message} disabled={messaging || !data.capabilities.message}><MessageSquare size={18} />{messaging ? 'Opening conversation…' : 'Message Mentee'}</button>{!data.capabilities.message && <p className="max-w-56 text-xs text-slate-500">Messaging is unavailable for this account or its current contact preferences.</p>}<div className="mt-4 text-sm"><span className="mb-2 block font-semibold">Sessions completed with you</span><CompletionBar value={mentee.progress} label={`${mentee.name}: session completion`} /></div></div></section>
      <div className="mentor-mentee-detail-stats">{[
        { label: 'Sessions Completed', value: data.stats.completed_sessions, icon: CheckCircle2 },
        { label: 'Upcoming Sessions', value: data.stats.upcoming_sessions, icon: CalendarDays },
        { label: 'Hours Mentored', value: data.stats.hours_mentored, icon: Clock },
        { label: 'Shared Programs', value: data.programs.length, icon: GraduationCap },
        { label: 'Session Rating', value: data.stats.rating === null ? '—' : `${data.stats.rating} / 5`, icon: Star },
      ].map(metric => <article key={metric.label} className="mentorship-panel flex items-center gap-3 !p-4"><metric.icon className="shrink-0 text-violet-600" size={28} /><div><strong className="text-2xl font-bold">{metric.value}</strong><p className="text-xs text-slate-600">{metric.label}</p></div></article>)}</div>
      <div className="mentor-mentee-status-tabs" aria-label="Mentee details sections">{tabs.map(item => <button key={item.key} aria-pressed={tab === item.key} onClick={() => changeTab(item.key)}><item.icon size={19} />{item.label}</button>)}</div>
      {tab === 'overview' ? <div className="mentor-mentee-overview"><MentorPanel title="Mentee Information" icon={UserRound}><dl className="mentor-mentee-facts">{[['Full name', mentee.name], ['School', mentee.school || 'Not provided'], ['Grade / Level', mentee.grade || 'Not provided'], ['Connection', mentee.assigned ? 'Assigned to you' : 'Booked with you'], ['Account status', mentee.status], ['Completed sessions', `${mentee.completed_sessions} of ${mentee.total_sessions} non-cancelled sessions`]].map(([label, value]) => <div key={label}><dt>{label}</dt><dd>{value}</dd></div>)}</dl></MentorPanel><MentorPanel title="Recent Sessions" icon={CalendarDays} action={allSessions()}>{renderSessions(data.sessions)}<p className="mentorship-progress-note mt-3">Times shown in {data.timezone}.</p></MentorPanel><MentorPanel title="Shared Program Progress" icon={BarChart3} action={<button className="mentorship-text-action" onClick={() => changeTab('progress')}>View all <ArrowRight size={16} /></button>}>{data.programs.length ? data.programs.slice(0, 3).map(program => <div key={program.id} className="mentor-program-row"><Link to={`/programs/${program.id}`} className="font-semibold text-violet-700">{program.title}</Link><CompletionBar value={program.progress} label={`${program.title}: learner progress`} /></div>) : <p className="mentor-empty">No shared program enrollments yet.</p>}</MentorPanel><MentorPanel title="Next Steps" icon={Target}><p className="mb-4 text-sm leading-relaxed text-slate-600">Use your session history and shared program progress to prepare a focused, encouraging conversation.</p><div className="flex flex-wrap gap-3"><Link className={mentorOutline} to="/mentor/profile"><CalendarDays size={18} />Manage Availability</Link><button className={mentorOutline} onClick={() => changeTab('goals')}><Target size={18} />View Program Goals</button></div></MentorPanel></div>
      : tab === 'progress' ? <MentorPanel title="Shared Program Progress" icon={BarChart3}><p className="mb-4 text-sm text-slate-500">Enrollment progress for programs you mentor. Personal learning activity outside these programs is not shown.</p><div className="grid gap-4 md:grid-cols-2">{data.programs.filter(program => matches(program.title)).map(program => <article className="rounded-xl border border-violet-100 p-5" key={program.id}><Link to={`/programs/${program.id}`} className="text-lg font-bold text-violet-700 hover:underline">{program.title}</Link><p className="my-3 text-sm text-slate-600">{program.description}</p><CompletionBar value={program.progress} label={`${program.title}: learner progress`} /><p className="mt-3 text-xs text-slate-500">{day(program.starts_on)} – {day(program.ends_on)}</p>{program.completed_at && <p className="mt-2 text-sm font-semibold text-green-700">Completed {date(program.completed_at)}</p>}</article>)}</div>{!data.programs.filter(program => matches(program.title)).length && <p className="mentor-empty">No shared programs match this view.</p>}</MentorPanel>
      : tab === 'goals' ? <MentorPanel title="Shared Program Goals" icon={Target}><p className="mb-4 text-sm text-slate-500">These are goals for your shared programs. Progress is measured for the program, rather than the mentee’s private personal goals.</p>{data.goals.filter(goal => matches(`${goal.title} ${goal.program}`)).map(goal => <article className="mentor-program-row" key={goal.id}><div><h3>{goal.title}</h3><p className="my-2 text-xs text-slate-500">{goal.program} · Target: {day(goal.target_date)}</p></div><div className="flex items-center gap-4"><CompletionBar value={goal.progress} label={`${goal.title}: program goal progress`} />{goal.completed && <CheckCircle2 className="text-green-600" size={20} aria-label="Completed" />}</div></article>)}{!data.goals.filter(goal => matches(`${goal.title} ${goal.program}`)).length && <p className="mentor-empty">No program goals in this view yet.</p>}</MentorPanel>
      : <MentorPanel title={tabs.find(item => item.key === tab)?.label || ''} icon={tab === 'reviews' ? Star : tab === 'activity' ? History : CalendarDays} action={tab === 'sessions' && <select aria-label="Filter sessions by status" className={mentorField} value={status} onChange={event => setParams({ tab, status: event.target.value })}><option value="all">All Statuses</option>{['pending', 'confirmed', 'completed', 'cancelled'].map(value => <option key={value} value={value}>{value}</option>)}</select>}>
        {records.isPending ? <TableSkeleton columns={5} /> : records.isError ? <div role="alert" className="space-y-3"><p>{operationError(records.error)}</p><button className={mentorOutline} onClick={() => records.refetch()}>Try again</button></div> : records.data && <>
          {tab === 'sessions' ? renderSessions(records.data.items as MenteeSession[]) : tab === 'reviews' ? <div>{(records.data.items as MenteeReview[]).map(review => <article className="mentor-program-row" key={review.id}><div className="flex flex-wrap items-center justify-between gap-3"><h3>{review.title}</h3><span className="flex items-center gap-1 text-sm font-bold text-amber-600"><Star size={17} fill="currentColor" />{review.rating} / 5</span></div><p className="my-3 whitespace-pre-wrap text-sm leading-relaxed">{review.comment}</p><time className="text-xs text-slate-500" dateTime={review.created_at}>{date(review.created_at)}</time></article>)}{!records.data.items.length && <p className="mentor-empty">No reviews of your sessions match this view.</p>}</div> : <div>{(records.data.items as MenteeSession[]).map(session => <Link className="mentor-activity" key={session.id} to={`/mentor/sessions/${session.id}`}><CalendarDays className="shrink-0 text-violet-600" /><div><h3>{session.title}</h3><p className="my-2"><MenteeStateBadge status={session.status} /></p><time dateTime={session.updated_at}>{date(session.updated_at)}</time></div><ArrowRight size={17} /></Link>)}{!records.data.items.length && <p className="mentor-empty">No mentorship updates match this view.</p>}<p className="mentorship-progress-note">Latest updates to your shared sessions.</p></div>}
          <MenteePagination meta={records.data.meta} onPage={next => setParams({ tab, status, page: String(next) })} disabled={records.isFetching} />
        </>}
      </MentorPanel>}
    </>}
  </MentorWorkspace>;
}
