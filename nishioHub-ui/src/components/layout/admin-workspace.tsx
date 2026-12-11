import { useEffect, useState, type ReactNode } from "react";
import { Link, useNavigate, useLocation } from "react-router-dom";
import {
  Activity,
  ArrowLeftRight,
  Award,
  Bell,
  BookOpen,
  CalendarDays,
  ChevronDown,
  CircleHelp,
  Crown,
  GraduationCap,
  Home,
  Mail,
  Menu,
  MessageSquare,
  Search,
  Settings,
  ShieldCheck,
  Target,
  Tag,
  CreditCard,
  Users,
  X,
} from "lucide-react";
import { Avatar, AvatarFallback, AvatarImage } from "@/components/ui/avatar";
import {
  DropdownMenu,
  DropdownMenuContent,
  DropdownMenuItem,
  DropdownMenuTrigger,
} from "@/components/ui/dropdown-menu";
import { useAuth } from "@/lib/auth-context";
import { usePlatform, assetUrl } from "@/lib/platform-context";
import { hasRole } from "@/lib/utils";
import { useUnreadNotifications } from "@/hooks/use-unread-notifications";
import "@/pages/system-settings.css";
interface Props {
  children: ReactNode;
  active:
    | "users"
    | "settings"
    | "dashboard"
    | "mentors"
    | "mentees"
    | "categories"
    | "programs"
    | "sessions"
    | "resources"
    | "events"
    | "goals"
    | "achievements"
    | "messages"
    | "reports"
    | "integrations"
    | "communications"
    | "contacts"
    | "pricing"
    | "payments";
  search: string;
  onSearch: (value: string) => void;
  searchPlaceholder?: string;
  brandName?: string;
  logo?: string | null;
  onSystemSection?: (section: string) => void;
}
export function AdminWorkspace({
  children,
  active,
  search,
  onSearch,
  searchPlaceholder = "Search users, roles or permissions...",
  brandName,
  logo,
  onSystemSection,
}: Props) {
  const { user, logout } = useAuth();
  const platform = usePlatform();
  const navigate = useNavigate();
  const unread = useUnreadNotifications();
  const [menuOpen, setMenuOpen] = useState(false);
  const location = useLocation();
  const peopleActive = ['users', 'mentors', 'mentees'].includes(active);
  const [peopleOpen, setPeopleOpen] = useState(peopleActive);
  useEffect(() => { if (peopleActive) setPeopleOpen(true); }, [peopleActive, location.pathname]);
  const label = hasRole(user, "super_admin") ? "Super Admin" : "Admin";
  const name = brandName || platform.platform_name;
  const section = (id: string) => {
    setMenuOpen(false);
    if (onSystemSection) onSystemSection(id);
    else navigate(`/admin/system-settings?section=${id}`);
  };
  const nav = [
    {
      label: "Dashboard",
      icon: Home,
      to: "/admin",
      active: active === "dashboard",
    },
    {
      label: "Payments",
      icon: CreditCard,
      to: "/admin/finance/payments",
      active: active === "payments",
    },
    {
      label: "Pricing & Plans",
      icon: Tag,
      to: "/admin/finance/plans",
      active: active === "pricing",
    },
    {
      label: "User Management",
      icon: Users,
      to: "/admin/users",
      active: peopleActive,
    },
    {
      label: "Programs",
      icon: GraduationCap,
      to: "/admin/programs",
      active: active === "programs",
    },
    {
      label: "Learning Categories",
      icon: Tag,
      to: "/admin/categories",
      active: active === "categories",
    },
    {
      label: "Sessions",
      icon: CalendarDays,
      to: "/admin/sessions",
      active: active === "sessions",
    },
    {
      label: "Learning Resources",
      icon: BookOpen,
      to: "/admin/resources",
      active: active === "resources",
    },
    {
      label: "Events",
      icon: CalendarDays,
      to: "/admin/events",
      active: active === "events",
    },
    {
      label: "Goals & Progress",
      icon: Target,
      to: "/admin/goals",
      active: active === "goals",
    },
    {
      label: "Achievements",
      icon: Award,
      to: "/admin/achievements",
      active: active === "achievements",
    },
    {
      label: "Messages",
      icon: MessageSquare,
      to: "/admin/messages",
      active: active === "messages",
    },
    {
      label: "Reports & Analytics",
      icon: Activity,
      to: "/admin/reports",
      active: active === "reports",
    },
    ...(hasRole(user, "super_admin")
      ? [
          {
            label: "Communications",
            icon: Mail,
            to: "/admin/communications",
            active: active === "communications",
          },
        ]
      : []),
    {
      label: "Contact Management",
      icon: Mail,
      to: "/admin/inquiries",
      active: active === "contacts",
    },
    {
      label: "System Settings",
      icon: Settings,
      to: "/admin/system-settings",
      active: active === "settings",
    },
  ].filter(
    (item) =>
      !["pricing", "payments"].includes(active) ||
      [
        "Dashboard",
        "Payments",
        "Pricing & Plans",
        "User Management",
        "Programs",
        "Learning Resources",
        "Events",
        "Reports & Analytics",
      ].includes(item.label),
  );
  return (
    <div
      className={`system-shell ${active === "pricing" || active === "payments" ? "pricing-workspace" : active === "users" ? "users-workspace" : active === "dashboard" ? "dashboard-workspace" : ""}`}
    >
      <header className='system-header'>
        <Link to='/' aria-label='Home'>
          <img
            src={
              assetUrl(logo === undefined ? platform.logo_url : logo) ||
              "/assets/learning-logo.svg"
            }
            alt={name}
          />
        </Link>
        <div className='system-search'>
          <Search size={22} />
          <input
            aria-label={
              active === "payments"
                ? "Search payments"
                : active === "pricing"
                  ? "Search plans and features"
                  : active === "contacts"
                    ? "Search contact inquiries"
                    : active === "integrations"
                      ? "Search integrations"
                      : active === "reports"
                        ? "Search reports and analytics"
                        : active === "users"
                          ? "Search users, roles or permissions"
                          : active === "messages"
                            ? "Search admin messages"
                            : active === "achievements"
                              ? "Search achievements and badges"
                              : active === "goals"
                                ? "Search goals and progress"
                                : active === "events"
                                  ? "Search events"
                                  : active === "resources"
                                    ? "Search learning resources"
                                    : active === "sessions"
                                      ? "Search sessions"
                                      : active === "programs"
                                        ? "Search programs"
                                        : active === "mentees"
                                          ? "Search mentees"
                                          : active === "dashboard"
                                            ? "Search the admin dashboard"
                                            : "Search system settings"
            }
            placeholder={searchPlaceholder}
            value={search}
            onChange={(event) => onSearch(event.target.value)}
          />
          {search && (
            <button aria-label='Clear search' onClick={() => onSearch("")}>
              <X size={17} />
            </button>
          )}
        </div>
        <div className='system-header-actions'>
          <Link
            to='/notifications'
            className='system-bell'
            aria-label={`Notifications, ${unread} unread`}
          >
            <Bell size={29} />
            {unread > 0 && <span>{unread > 99 ? "99+" : unread}</span>}
          </Link>
          <Link to='/help' aria-label='Help center'>
            <CircleHelp size={29} />
          </Link>
          <DropdownMenu>
            <DropdownMenuTrigger asChild>
              <button className='system-user'>
                <Avatar>
                  <AvatarImage
                    src={assetUrl(user?.avatar)}
                    alt={user?.full_name}
                  />
                  <AvatarFallback>
                    {user?.full_name
                      .split(" ")
                      .map((part) => part[0])
                      .slice(0, 2)
                      .join("")}
                  </AvatarFallback>
                </Avatar>
                <span>
                  <strong>{user?.full_name}</strong>
                  <small>{label}</small>
                </span>
                <ChevronDown />
              </button>
            </DropdownMenuTrigger>
            <DropdownMenuContent align='end'>
              <DropdownMenuItem onClick={() => navigate("/edit-profile")}>
                Edit My Profile &amp; Photo
              </DropdownMenuItem>
              <DropdownMenuItem onClick={() => navigate("/settings")}>
                My Account Settings
              </DropdownMenuItem>
              <DropdownMenuItem
                onClick={() => navigate("/admin/mentor-applications")}
              >
                Mentor Applications
              </DropdownMenuItem>
              <DropdownMenuItem onClick={() => navigate("/admin/inquiries")}>
                Contact &amp; Partnership Requests
              </DropdownMenuItem>
              <DropdownMenuItem onClick={() => navigate("/admin/users")}>
                Users &amp; Roles
              </DropdownMenuItem>
              <DropdownMenuItem
                onClick={() => navigate("/admin/finance/plans")}
              >
                Pricing &amp; Plans
              </DropdownMenuItem>
              <DropdownMenuItem
                onClick={() => navigate("/admin/system-settings")}
              >
                System Settings
              </DropdownMenuItem>
              <DropdownMenuItem
                onClick={() => {
                  logout();
                  navigate("/login");
                }}
              >
                Sign Out
              </DropdownMenuItem>
            </DropdownMenuContent>
          </DropdownMenu>
          <button
            className='system-menu-toggle'
            aria-label='Toggle navigation'
            aria-expanded={menuOpen}
            onClick={() => setMenuOpen(!menuOpen)}
          >
            {menuOpen ? <X /> : <Menu />}
          </button>
        </div>
      </header>
      <aside className={`system-sidebar ${menuOpen ? "open" : ""}`}>
        <div className='system-admin-badge'>
          <span>
            <Crown fill='currentColor' />
          </span>
          {label}
        </div>
        <nav aria-label='Admin navigation'>
          {nav.map(({ label: text, icon: Icon, to, active: selected }) =>
            text === "User Management" ? (
              <div key={text}>
                <button type="button" className={`flex min-h-10 w-full items-center gap-[18px] rounded-xl px-[15px] py-[7px] text-left text-sm hover:bg-white/10 ${selected ? 'bg-gradient-to-r from-[#bb5df7] to-[#5b00e0]' : ''}`} aria-expanded={peopleOpen} aria-controls="admin-user-management-menu" onClick={() => setPeopleOpen(open => !open)}>
                  <Users/>{text}<ChevronDown className={`ml-auto transition-transform ${peopleOpen ? 'rotate-180' : ''}`} />
                </button>
                <div id="admin-user-management-menu" hidden={!peopleOpen} className="ml-5 border-l border-white/20 pl-2">
                  {[{ label: 'Users & Roles', to: '/admin/users', selected: active === 'users', Icon: Users }, { label: 'Mentors', to: '/admin/mentors', selected: active === 'mentors', Icon: GraduationCap }, { label: 'Mentees', to: '/admin/mentees', selected: active === 'mentees', Icon: Users }].map(item => <Link key={item.to} to={item.to} className={`my-1 flex min-h-10 items-center gap-3 rounded-xl px-3 py-2 text-sm hover:bg-white/10 ${item.selected ? 'bg-gradient-to-r from-[#bb5df7] to-[#5b00e0]' : ''}`} aria-current={item.selected ? 'page' : undefined} onClick={() => setMenuOpen(false)}><item.Icon/>{item.label}</Link>)}
                </div>
              </div>
            ) : to ? (
              <Link
                key={text}
                to={to}
                className={selected ? "active" : undefined}
                aria-current={selected ? "page" : undefined}
                onClick={() => setMenuOpen(false)}
              >
                <Icon />
                {text}
              </Link>
            ) : (
              <button
                key={text}
                disabled
                title='This administration module is not available yet'
              >
                <Icon />
                {text}
              </button>
            ),
          )}
        </nav>
        {(user?.management_permissions?.includes("finance.read") ||
          label === "Super Admin") && (
          <>
            <Link
              className={`flex items-center gap-3 rounded-lg px-4 py-3 text-sm ${active === "pricing" ? "active" : ""}`}
              to='/admin/finance'
            >
              <Mail />
              Finance & Payments
            </Link>
            <nav className='finance-subnav' aria-label='Finance navigation'>
              <Link to='/admin/finance?tab=orders'>Orders</Link>
              <Link to='/admin/finance?tab=requests'>Refunds & Payouts</Link>
            </nav>
          </>
        )}
        <h3>Platform</h3>
        <nav>
          <Link
            to='/admin/integrations'
            className={active === "integrations" ? "active" : undefined}
            aria-current={active === "integrations" ? "page" : undefined}
            onClick={() => setMenuOpen(false)}
          >
            <ArrowLeftRight />
            Integrations
          </Link>
          <button onClick={() => section("security")}>
            <ShieldCheck />
            Security &amp; Audit
          </button>
          <button
            disabled
            title='This administration module is not available yet'
          >
            <Mail />
            Content Moderation
          </button>
        </nav>
        <div className='system-admin-promo'>
          <Crown fill='currentColor' />
          <h3>
            {name}
            <span>{label}</span>
          </h3>
          <p>
            Manage platform, users,
            <br />
            content and growth.
          </p>
        </div>
      </aside>
      <main className='system-main'>{children}</main>
    </div>
  );
}
