import { useState, type ReactNode } from 'react';
import { Link, Navigate, useLocation } from 'react-router-dom';
import { useQuery } from '@tanstack/react-query';
import { Area, AreaChart, CartesianGrid, ResponsiveContainer, Tooltip, XAxis, YAxis } from 'recharts';
import { ArrowRight, Bell, BookOpen, CalendarDays, ChevronDown, ChevronRight, Download, GraduationCap, Home, Menu, Plus, Search, Target, Trophy, Users, X, Zap } from 'lucide-react';
import { Avatar, AvatarFallback, AvatarImage } from '@/components/ui/avatar';
import { Button } from '@/components/ui/button';
import { Dialog, DialogContent, DialogDescription, DialogHeader, DialogTitle } from '@/components/ui/dialog';
import { DropdownMenu, DropdownMenuContent, DropdownMenuItem, DropdownMenuTrigger } from '@/components/ui/dropdown-menu';
import { Input } from '@/components/ui/input';
import { Label } from '@/components/ui/label';
import { DashboardSkeleton } from '@/components/loaders/DashboardSkeleton';
import { PageLoader } from '@/components/loaders/PageLoader';
import { useAuth } from '@/lib/auth-context';
import { useMessaging } from '@/lib/messaging-context';
import { assetUrl, usePlatform } from '@/lib/platform-context';
import { getMyMentorship } from '@/lib/mentorship-api';
import { mentorNavigation } from '@/lib/mentor-navigation';
import { hasRole, isPlatformAdmin } from '@/lib/utils';
import { useUnreadNotifications } from '@/hooks/use-unread-notifications';
import { toast } from 'sonner';
import './my-mentorship.css';
import './mentor-dashboard.css';

function Portrait({ name, src }: { name: string; src?: string | null }) {
  return <Avatar><AvatarImage src={src ? assetUrl(src) : undefined} alt={name} /><AvatarFallback>{name.split(' ').map(word => word[0]).slice(0, 2).join('')}</AvatarFallback></Avatar>;
}
function Panel({ title, icon: Icon, action, children, className = '' }: { title: string; icon: typeof Users; action?: ReactNode; children: ReactNode; className?: string }) {
  return <section className={`mentorship-panel ${className}`}><div className="mentorship-section-heading"><h2><Icon size={24} />{title}</h2>{action}</div>{children}</section>;
}
const viewAll = (to: string) => <Link className="mentorship-text-action" to={to}>View all <ArrowRight size={16} /></Link>;

export default function DashboardPage() {
  const { user, isLoading, logout } = useAuth();
  const platform = usePlatform();
  const { unreadCount } = useMessaging();
  const notifications = useUnreadNotifications();
  const location = useLocation();
  const report = location.pathname === '/mentor/reports';
  const activityPage = location.pathname === '/mentor/activities';
  const pageTitle = report ? 'Mentorship Reports' : activityPage ? 'Recent Activities' : 'Mentor Dashboard';
  const [mobileOpen, setMobileOpen] = useState(false);
  const [search, setSearch] = useState('');
  const [months, setMonths] = useState(3);
  const [inviteOpen, setInviteOpen] = useState(false);
  const query = useQuery({ queryKey: ['my-mentorship', user?.id], queryFn: getMyMentorship, enabled: !!user && hasRole(user, 'mentor') && !isPlatformAdmin(user), refetchInterval: 60000 });
  if (isLoading) return <PageLoader label="Loading your dashboard…" />;
  if (!user) return <Navigate to="/login" replace />;
  if (isPlatformAdmin(user)) return <Navigate to="/admin" replace />;
  if (!hasRole(user, 'mentor')) return <Navigate to={hasRole(user, 'mentee') ? '/mentee/dashboard' : '/profile'} replace />;
  const data = query.data;
  const name = data?.mentor.name || user.full_name;
  const avatar = data?.mentor.avatar || user.avatar;
  const matches = (value: string) => value.toLowerCase().includes(search.trim().toLowerCase());
  const mentees = data?.mentees.filter(mentee => matches(`${mentee.name} ${mentee.school || ''}`)) || [];
  const upcoming = data?.sessions.filter(session => session.status === 'confirmed' && new Date(session.scheduledAt).getTime() >= Date.now() && matches(`${session.service?.title || ''} ${session.mentee?.name || ''}`)).sort((a, b) => +new Date(a.scheduledAt) - +new Date(b.scheduledAt)) || [];
  const activities = data?.dashboard.activities.filter(activity => matches(activity.title)) || [];
  const chart = data?.dashboard.months.slice(-months) || [];
  const scheduled = chart.reduce((sum, month) => sum + month.sessions, 0);
  const completed = chart.reduce((sum, month) => sum + month.completed, 0);
  const progress = scheduled ? Math.round(completed / scheduled * 100) : null;
  const dateLabel = (value: string | Date) => new Date(value).toLocaleString(undefined, { timeZone: data?.dashboard.timezone || 'Africa/Kampala', dateStyle: 'medium', timeStyle: 'short' });
  const profileLink = `${window.location.origin}/mentors/${user.id}`;
  async function copyInvite() {
    try { await navigator.clipboard.writeText(profileLink); toast.success('Mentor profile link copied'); }
    catch { toast.error('Copy the profile link from the field below.'); }
  }
  function downloadReport() {
    if (!data) return;
    const csv = ['Month,Scheduled sessions,Completed sessions,Completion percent', ...chart.map(row => `${row.month},${row.sessions},${row.completed},${row.progress ?? ''}`)].join('\r\n');
    const url = URL.createObjectURL(new Blob([csv], { type: 'text/csv;charset=utf-8' }));
    const link = document.createElement('a'); link.href = url; link.download = 'nishiohub-mentorship-report.csv'; link.click(); setTimeout(() => URL.revokeObjectURL(url), 1000);
  }
  return <div className="mentorship-shell mentor-dashboard">
    <header className="mentorship-header"><Link to="/" aria-label="NishioHub home"><img src={assetUrl(platform.logo_url) || '/assets/learning-logo.svg'} alt={platform.platform_name} /></Link><div className="mentorship-search"><Search size={20} /><input aria-label="Search dashboard" placeholder="Search mentees, sessions, resources, or goals…" value={search} onChange={event => setSearch(event.target.value)} />{search && <button aria-label="Clear search" onClick={() => setSearch('')}><X size={16} /></button>}</div><div className="mentorship-account"><Link to="/notifications" className="workspace-notification-bell" aria-label={`Notifications, ${notifications} unread`}><Bell />{notifications > 0 && <span>{notifications > 99 ? '99+' : notifications}</span>}</Link><DropdownMenu><DropdownMenuTrigger asChild><button className="mentorship-account-profile"><Portrait name={name} src={avatar} /><span><strong>{name}</strong><small>Mentor</small></span><ChevronDown size={18} /></button></DropdownMenuTrigger><DropdownMenuContent align="end"><DropdownMenuItem asChild><Link to="/mentor/profile">My profile</Link></DropdownMenuItem><DropdownMenuItem asChild><Link to="/settings">Settings</Link></DropdownMenuItem><DropdownMenuItem onClick={logout}>Sign out</DropdownMenuItem></DropdownMenuContent></DropdownMenu><button className="mentorship-menu-toggle" aria-label="Toggle navigation" aria-expanded={mobileOpen} onClick={() => setMobileOpen(!mobileOpen)}>{mobileOpen ? <X /> : <Menu />}</button></div></header>
    <aside className={`mentorship-sidebar ${mobileOpen ? 'is-open' : ''}`}><Link className="mentor-sidebar-identity" to="/mentor/profile"><Portrait name={name} src={avatar} /><span><strong>{name}</strong><small>Mentor</small></span></Link><nav aria-label="Mentor navigation">{mentorNavigation.map(item => <Link key={item.label} to={item.to} onClick={() => setMobileOpen(false)} className={item.to === location.pathname || item.to === '/dashboard' && location.pathname === '/mentor/dashboard' ? 'active' : ''} aria-current={item.to === location.pathname || item.to === '/dashboard' && location.pathname === '/mentor/dashboard' ? 'page' : undefined}><item.icon size={23} />{item.label}{item.label === 'Messages' && unreadCount > 0 && <span className="mentor-unread">{unreadCount > 99 ? '99+' : unreadCount}</span>}</Link>)}</nav><div className="mentorship-invite"><GraduationCap size={50} /><h3>Mentor, Inspire,<br />Make an Impact</h3><p>Guide, support and empower the next generation of leaders.</p><button onClick={() => setInviteOpen(true)}>Refer a Mentee <ArrowRight size={17} /></button></div></aside>
    <main className="mentorship-main"><div className="mentorship-breadcrumb"><Link to="/dashboard" aria-label="Dashboard"><Home size={18} /></Link><ChevronRight size={14} /><span>{pageTitle}</span></div><div className="mentorship-page-heading"><div><h1><Users size={32} />{pageTitle}</h1><p>Track your mentees, sessions, progress and impact on {platform.platform_name}.</p></div><Button asChild><Link to="/mentor/sessions?action=create"><Plus className="mr-2" size={20} />Schedule Session</Link></Button></div><div className="mentorship-mobile-search"><Search size={18} /><Input aria-label="Search dashboard on mobile" placeholder="Search dashboard…" value={search} onChange={event => setSearch(event.target.value)} /></div>
    {query.isPending ? <DashboardSkeleton statCount={4} /> : query.isError ? <section className="mentorship-panel" role="alert"><h2>We couldn’t load your dashboard</h2><p className="my-3">Check your connection and try again.</p><Button onClick={() => query.refetch()}>Try again</Button></section> : data && <>
      <div className="mentor-dashboard-stats">{[
        { label: 'My Mentees', value: data.stats.mentees, icon: Users, color: 'purple', to: '/mentor/mentees' },
        { label: 'Sessions This Month', value: data.dashboard.sessions_this_month, icon: CalendarDays, color: 'blue', to: '/mentor/sessions' },
        { label: 'Mentor Goals in Progress', value: data.stats.active_goals, icon: Target, color: 'green', to: '/mentor/mentorship#mentor-goals' },
        { label: 'Mentor Goals Completed', value: data.stats.completed_goals, icon: Trophy, color: 'amber', to: '/mentor/mentorship#mentor-impact' },
      ].map(stat => <Link key={stat.label} to={stat.to} className={`mentor-dashboard-stat ${stat.color}`}><span><stat.icon size={38} /></span><div><strong>{stat.value.toLocaleString()}</strong><p>{stat.label}</p></div></Link>)}</div>
      <div className="mentor-dashboard-middle"><Panel title="Mentees Session Completion" icon={Zap} action={<select aria-label="Report period" className="mentor-period" value={months} onChange={event => setMonths(Number(event.target.value))}><option value={3}>Last 3 Months</option><option value={6}>Last 6 Months</option></select>}><div className="mentor-chart-summary"><strong>{progress === null ? '—' : `${progress}%`}</strong><span>Sessions completed</span></div><div className="mentor-progress-chart" role="img" aria-label={`Session completion over the last ${months} months. ${chart.map(row => `${row.label}: ${row.progress === null ? 'no sessions' : `${row.progress}%`}`).join('. ')}`}><ResponsiveContainer width="100%" height="100%"><AreaChart data={chart} margin={{ top: 12, right: 20, left: 0, bottom: 0 }}><defs><linearGradient id="mentor-progress-fill" x1="0" y1="0" x2="0" y2="1"><stop offset="0%" stopColor="#8425fb" stopOpacity={0.32} /><stop offset="100%" stopColor="#8425fb" stopOpacity={0.04} /></linearGradient></defs><CartesianGrid stroke="#eee8fa" vertical={false} /><XAxis dataKey="label" tickLine={false} axisLine={false} /><YAxis domain={[0, 100]} tickFormatter={value => `${value}%`} tickLine={false} axisLine={false} width={48} /><Tooltip formatter={value => [`${value}%`, 'Completed']} /><Area type="monotone" dataKey="progress" stroke="#7819fa" strokeWidth={3} fill="url(#mentor-progress-fill)" dot={{ r: 5, fill: '#7819fa', stroke: '#fff', strokeWidth: 2 }} connectNulls={false} /></AreaChart></ResponsiveContainer></div><p className="mentorship-progress-note">Completed sessions as a share of non-cancelled bookings scheduled in each month. Months without bookings have no percentage.</p></Panel><Panel title={report ? 'Report Summary' : 'Upcoming Sessions'} icon={CalendarDays} action={viewAll('/mentor/sessions')}>{report ? <div className="mentor-report-summary"><p><strong>{completed}</strong> completed of <strong>{scheduled}</strong> sessions in this period</p><p>{data.stats.hours} total hours mentored</p><p>{data.stats.rating ?? '—'} / 5 average rating · {data.stats.review_count} reviews</p><Button variant="outline" onClick={downloadReport}><Download size={16} className="mr-2" />Download CSV</Button></div> : <>{upcoming.slice(0, 3).map(session => <Link className="mentor-session-link" key={session.id} to={`/mentor/sessions/${session.id}`}><span className="mentor-row-icon"><Users size={25} /></span><div><h3>{session.service?.title || 'Mentorship session'}</h3><p><CalendarDays size={14} />{dateLabel(session.scheduledAt)}</p><small>With {session.mentee?.name || 'your mentee'}</small></div><ChevronRight size={18} /></Link>)}{!upcoming.length && <p className="mentor-empty">{search ? 'No upcoming sessions match your search.' : 'Confirmed upcoming sessions will appear here.'}</p>}<p className="mentorship-progress-note">Times shown in {data.dashboard.timezone}.</p></>}</Panel></div>
      {report ? <Panel title="Monthly Session Report" icon={CalendarDays}><div className="overflow-x-auto"><table className="mentor-report-table"><thead><tr><th>Month</th><th>Scheduled</th><th>Completed</th><th>Completion</th></tr></thead><tbody>{chart.map(row => <tr key={row.month}><td>{row.month}</td><td>{row.sessions}</td><td>{row.completed}</td><td>{row.progress === null ? '—' : `${row.progress}%`}</td></tr>)}</tbody></table></div></Panel> : <div className="mentor-dashboard-bottom" hidden={activityPage}><Panel title={`My Mentees (${data.stats.mentees})`} icon={Users} action={viewAll('/mentor/mentees')}>{mentees.slice(0, 3).map(mentee => <Link key={mentee.id} to={`/mentor/mentees/${mentee.id}`} className="mentorship-mentee-row"><Portrait name={mentee.name} src={mentee.avatar} /><div className="mentorship-mentee-name"><h3>{mentee.name}</h3><p>{[mentee.grade, mentee.school].filter(Boolean).join(' · ') || `${mentee.completed_sessions} sessions completed`}</p></div><div className="mentorship-progress-group"><div className="mentorship-progress"><span style={{ width: `${mentee.progress}%` }} /></div><strong>{mentee.progress}%</strong></div></Link>)}{!mentees.length && <p className="mentor-empty">{search ? 'No mentees match your search.' : 'Assigned mentees and learners who book with you will appear here.'}</p>}<p className="mentorship-progress-note">Progress reflects sessions completed with you.</p></Panel><Panel title="Recent Activities" icon={Zap} action={viewAll('/mentor/activities')}>{activities.slice(0, 3).map(activity => <Link key={activity.id} to={activity.to} className="mentor-activity"><span className="mentor-row-icon">{activity.kind === 'resource' ? <BookOpen /> : activity.kind === 'goal' ? <Target /> : <CalendarDays />}</span><div><h3>{activity.title}</h3><time dateTime={activity.at}>{dateLabel(activity.at)}</time></div></Link>)}{!activities.length && <p className="mentor-empty">{search ? 'No activities match your search.' : 'Your recent session, goal and resource updates will appear here.'}</p>}</Panel><Panel title="Quick Actions" icon={Zap} className="mentor-quick-actions"><Link to="/mentor/sessions?action=create"><CalendarDays />Schedule a Session<ChevronRight /></Link><button onClick={() => setInviteOpen(true)}><Users />Invite a Mentee<ChevronRight /></button><Link to="/mentor/mentorship?tab=resources&action=share"><BookOpen />Share a Resource<ChevronRight /></Link><Link to="/mentor/mentorship?action=goal#mentor-goals"><Target />Create a Goal<ChevronRight /></Link><Link to="/mentor/reports"><Zap />View Progress Report<ChevronRight /></Link></Panel></div>}
      {activityPage && <Panel title="All Recent Activities" icon={Zap}>{activities.map(activity => <Link className="mentor-activity" key={activity.id} to={activity.to}><div><h3>{activity.title}</h3><time dateTime={activity.at}>{dateLabel(activity.at)}</time></div><ArrowRight size={18} /></Link>)}{!activities.length && <p className="mentor-empty">No recent activities.</p>}</Panel>}
    </>}
    </main>
    <Dialog open={inviteOpen} onOpenChange={setInviteOpen}><DialogContent><DialogHeader><DialogTitle>Invite a mentee</DialogTitle><DialogDescription>Share your public profile so a learner can request a session. Administrators manage direct mentee assignments.</DialogDescription></DialogHeader><Label htmlFor="mentor-invite-link">Your mentor profile</Label><Input id="mentor-invite-link" value={profileLink} readOnly onFocus={event => event.target.select()} /><div className="flex gap-3"><Button onClick={copyInvite}>Copy profile link</Button><Button variant="outline" asChild><Link to={`/mentors/${user.id}`}>View public profile</Link></Button></div></DialogContent></Dialog>
  </div>;
}
