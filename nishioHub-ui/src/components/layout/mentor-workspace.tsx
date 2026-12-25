import { useState, type ReactNode } from 'react';
import { Link, Navigate, useLocation } from 'react-router-dom';
import { Bell, ChevronDown, ChevronRight, GraduationCap, Home, Menu, Search, X } from 'lucide-react';
import { Avatar, AvatarFallback, AvatarImage } from '@/components/ui/avatar';
import { DropdownMenu, DropdownMenuContent, DropdownMenuItem, DropdownMenuTrigger } from '@/components/ui/dropdown-menu';
import { useAuth } from '@/lib/auth-context';
import { assetUrl, usePlatform } from '@/lib/platform-context';
import { useUnreadNotifications } from '@/hooks/use-unread-notifications';
import { useMessaging } from '@/lib/messaging-context';
import { hasRole } from '@/lib/utils';
import { mentorNavigation } from '@/lib/mentor-navigation';
import { PageLoader } from '@/components/loaders/PageLoader';
import '@/pages/my-mentorship.css';
import '@/pages/mentor-dashboard.css';

export function MentorPortrait({ name, avatar, large = false }: { name: string; avatar?: string | null; large?: boolean }) {
  return <Avatar className={large ? 'size-28 shrink-0 rounded-2xl sm:size-36' : 'size-10 shrink-0'}><AvatarImage src={assetUrl(avatar)} alt="" /><AvatarFallback className="bg-violet-100 font-bold text-violet-800">{name.split(' ').map(word => word[0]).slice(0, 2).join('')}</AvatarFallback></Avatar>;
}
export function MentorWorkspace({ title, search, onSearch, children, detail = false, section = 'mentees' }: { title: string; search: string; onSearch: (value: string) => void; children: ReactNode; detail?: boolean; section?: 'mentees' | 'sessions' }) {
  const { user, isLoading, logout } = useAuth();
  const platform = usePlatform();
  const unread = useUnreadNotifications();
  const { unreadCount } = useMessaging();
  const location = useLocation();
  const [open, setOpen] = useState(false);
  if (isLoading) return <PageLoader label="Loading your workspace…" />;
  if (!user) return <Navigate to="/login" replace />;
  if (!hasRole(user, 'mentor')) return <Navigate to="/dashboard" replace />;
  const parentPath = section === 'sessions' ? '/mentor/sessions' : '/mentor/mentees';
  const parentTitle = section === 'sessions' ? 'Mentorship Sessions' : 'My Mentees';
  const searchInput = (mobile = false) => <div className={mobile ? 'mentorship-mobile-search' : 'mentorship-search'}><Search size={19} /><input aria-label={mobile ? `Search ${parentTitle} on mobile` : `Search ${parentTitle}`} value={search} onChange={event => onSearch(event.target.value)} placeholder={section === 'sessions' ? detail ? 'Search attendees, content or notes…' : 'Search sessions, programs or attendees…' : detail ? 'Search this mentee’s sessions and reviews…' : 'Search mentees by name, school or grade…'} />{search && <button onClick={() => onSearch('')} aria-label="Clear search"><X size={16} /></button>}</div>;
  return <div className="mentorship-shell mentor-dashboard mentor-mentees-workspace"><header className="mentorship-header"><Link to="/" aria-label="NishioHub home"><img src={assetUrl(platform.logo_url) || '/assets/learning-logo.svg'} alt={platform.platform_name} /></Link>{searchInput()}<div className="mentorship-account"><Link className="workspace-notification-bell" to="/notifications" aria-label={`Notifications, ${unread} unread`}><Bell />{unread > 0 && <span>{unread > 99 ? '99+' : unread}</span>}</Link><DropdownMenu><DropdownMenuTrigger asChild><button className="mentorship-account-profile" aria-label="Account menu"><MentorPortrait name={user.full_name} avatar={user.avatar} /><span><strong>{user.full_name}</strong><small>Mentor</small></span><ChevronDown size={18} /></button></DropdownMenuTrigger><DropdownMenuContent align="end"><DropdownMenuItem asChild><Link to="/mentor/profile">My profile</Link></DropdownMenuItem><DropdownMenuItem asChild><Link to="/settings">Settings</Link></DropdownMenuItem><DropdownMenuItem onClick={logout}>Sign out</DropdownMenuItem></DropdownMenuContent></DropdownMenu><button className="mentorship-menu-toggle" aria-label="Toggle navigation" aria-expanded={open} onClick={() => setOpen(!open)}>{open ? <X /> : <Menu />}</button></div></header><aside className={`mentorship-sidebar ${open ? 'is-open' : ''}`}><Link className="mentor-sidebar-identity" to="/mentor/profile"><MentorPortrait name={user.full_name} avatar={user.avatar} /><span><strong>{user.full_name}</strong><small>Mentor</small></span></Link><nav aria-label="Mentor navigation">{mentorNavigation.map(item => { const active = ['/mentor/mentees', '/mentor/sessions'].includes(item.to) ? location.pathname.startsWith(item.to) : location.pathname === item.to; return <Link key={item.label} to={item.to} className={active ? 'active' : ''} aria-current={active ? 'page' : undefined} onClick={() => setOpen(false)}><item.icon size={23} />{item.label}{item.label === 'Messages' && unreadCount > 0 && <span className="mentor-unread">{unreadCount > 99 ? '99+' : unreadCount}</span>}</Link>; })}</nav><div className="mentorship-invite"><GraduationCap size={50} /><h3>Guide, Support,<br />Grow Together</h3><p>Help your mentees build confidence and make steady progress.</p><Link className="mentor-invite-link" to={`/mentors/${user.id}`}>View your public profile <ChevronRight size={17} /></Link></div></aside><main className="mentorship-main"><nav className="mentorship-breadcrumb" aria-label="Breadcrumb"><Link to="/dashboard" aria-label="Mentor dashboard"><Home size={18} /></Link><ChevronRight size={14} />{detail ? <><Link to={parentPath}>{parentTitle}</Link><ChevronRight size={14} /><span>{title}</span></> : <span>{title}</span>}</nav>{searchInput(true)}{children}</main></div>;
}
