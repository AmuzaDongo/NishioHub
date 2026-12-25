import { BarChart3, BookOpen, CalendarDays, Home, MessageSquare, Settings, Target, Trophy, Users, Wallet } from 'lucide-react';

export const mentorNavigation = [
  { label: 'Dashboard', icon: Home, to: '/dashboard' },
  { label: 'My Mentees', icon: Users, to: '/mentor/mentees' },
  { label: 'Mentorship Sessions', icon: CalendarDays, to: '/mentor/sessions' },
  { label: 'Learning Resources', icon: BookOpen, to: '/mentor/mentorship?tab=resources' },
  { label: 'Goals & Progress', icon: Target, to: '/mentor/mentorship#mentor-goals' },
  { label: 'Messages', icon: MessageSquare, to: '/messages' },
  { label: 'Events', icon: CalendarDays, to: '/community-events' },
  { label: 'Achievements', icon: Trophy, to: '/mentor/mentorship#mentor-impact' },
  { label: 'Reports', icon: BarChart3, to: '/mentor/reports' },
  { label: 'Earnings & Payments', icon: Wallet, to: '/mentor/earnings' },
  { label: 'Profile & Settings', icon: Settings, to: '/settings' },
];
