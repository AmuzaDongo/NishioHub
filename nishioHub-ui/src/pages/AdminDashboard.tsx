import { PageLoader } from "@/components/loaders/PageLoader";
import { DashboardSkeleton } from "@/components/loaders/DashboardSkeleton";
import { useDeferredValue, useRef, useState } from "react";
import { Link, Navigate, useNavigate, useSearchParams } from "react-router-dom";
import { useQuery, useQueryClient } from "@tanstack/react-query";
import {
  Area,
  AreaChart,
  CartesianGrid,
  ResponsiveContainer,
  Tooltip,
  XAxis,
  YAxis,
} from "recharts";
import {
  Settings,
  Search,
  Activity,
  ArrowDown,
  ArrowRight,
  ArrowUp,
  Award,
  CalendarDays,
  Check,
  ChevronDown,
  CircleHelp,
  Clock,
  Crown,
  GraduationCap,
  Home,
  Layers,
  List,
  Plus,
  RefreshCw,
  Target,
  TrendingUp,
  UploadCloud,
  UserPlus,
  UserRound,
  Users,
  Video,
  Zap,
} from "lucide-react";
import { AdminWorkspace } from "@/components/layout/admin-workspace";
import {
  DashboardOperations,
  operationError,
  type DashboardOperationsHandle,
} from "@/components/admin/dashboard-operations";
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogHeader,
  DialogTitle,
} from "@/components/ui/dialog";
import {
  DropdownMenu,
  DropdownMenuContent,
  DropdownMenuItem,
  DropdownMenuTrigger,
} from "@/components/ui/dropdown-menu";
import { useAuth } from "@/lib/auth-context";
import { hasRole, isPlatformAdmin } from "@/lib/utils";
import { platformDate, usePlatform } from "@/lib/platform-context";
import {
  getAdminDashboard,
  getDashboardHealth,
  searchDashboard,
  type ReportingFilter,
  type RecordType,
  type DashboardActivity,
} from "@/lib/admin-dashboard-api";
import "./admin-dashboard.css";
const metricInfo = {
  users: {
    label: "Total Users",
    icon: Users,
    color: "blue",
    description:
      "Accounts created by the selected end date. Change compares with the cumulative count before this period.",
  },
  mentors: {
    label: "Mentors",
    icon: GraduationCap,
    color: "purple",
    description:
      "Current Mentor assignments among accounts created by the selected end date. Multiple roles are supported.",
  },
  mentees: {
    label: "Mentees",
    icon: Users,
    color: "green",
    description:
      "Current Mentee assignments among accounts created by the selected end date. Multiple roles are supported.",
  },
  sessions: {
    label: "Sessions",
    icon: CalendarDays,
    color: "purple",
    description:
      "Non-cancelled sessions scheduled in this period, compared with the preceding equal-length period.",
  },
  events: {
    label: "Events",
    icon: CalendarDays,
    color: "gold",
    description:
      "Events starting in this period, compared with the preceding equal-length period.",
  },
};
const roleColors: Record<string, string> = {
  mentees: "#7900f7",
  mentors: "#008cff",
  staff: "#00a82d",
  supers: "#ffbc00",
  other: "#aaa0bd",
};
const roleLabels: Record<string, string> = {
  mentees: "Mentees",
  mentors: "Mentors",
  staff: "Admins & Staff",
  supers: "Super Admins",
  other: "Other Users",
};
const activityIcons: Record<string, typeof Users> = {
  user: Users,
  session: GraduationCap,
  event: CalendarDays,
  certificate: Award,
  program: Layers,
  resource: UploadCloud,
  system: Settings,
  administration: Activity,
};
function elapsed(value: string) {
  const seconds = Math.max(
    0,
    Math.floor((Date.now() - new Date(value).getTime()) / 1000),
  );
  if (seconds < 60) return "Just now";
  if (seconds < 3600) return `${Math.floor(seconds / 60)} min ago`;
  if (seconds < 86400) return `${Math.floor(seconds / 3600)} hr ago`;
  return `${Math.floor(seconds / 86400)} days ago`;
}
function uptime(value: number | null | undefined) {
  if (value === null || value === undefined) return "Not tracked";
  if (value < 60) return `${value}s`;
  if (value < 3600) return `${Math.floor(value / 60)}m`;
  if (value < 86400)
    return `${Math.floor(value / 3600)}h ${Math.floor((value % 3600) / 60)}m`;
  return `${Math.floor(value / 86400)}d ${Math.floor((value % 86400) / 3600)}h`;
}
function ChangeBadge({ value }: { value: number | null }) {
  return (
    <span
      className={`dash-change ${value === null ? "unknown" : value < 0 ? "down" : "up"}`}
      title={
        value === null
          ? "No previous-period baseline is available"
          : "Change compared with the previous baseline"
      }
    >
      {value === null ? (
        "No baseline"
      ) : (
        <>
          {value < 0 ? <ArrowDown size={12} /> : <ArrowUp size={12} />}
          {Math.abs(value).toFixed(1)}%
        </>
      )}
    </span>
  );
}
export default function AdminDashboard() {
  const { user, isLoading } = useAuth();
  const platform = usePlatform();
  const client = useQueryClient();
  const navigate = useNavigate();
  const [params] = useSearchParams();
  const [search, setSearch] = useState("");
  const deferredSearch = useDeferredValue(search);
  const [filter, setFilter] = useState<ReportingFilter>({ period: "30" });
  const [rangeOpen, setRangeOpen] = useState(false);
  const [range, setRange] = useState({ from: "", to: "" });
  const [rangeError, setRangeError] = useState("");
  const [activity, setActivity] = useState<DashboardActivity | null>(null);
  const operations = useRef<DashboardOperationsHandle>(null);
  const allowed = !!user?.access_token && isPlatformAdmin(user);
  const query = useQuery({
    queryKey: ["admin-dashboard", user?.id, filter],
    queryFn: () => getAdminDashboard(filter),
    enabled: allowed,
    placeholderData: (previous) => previous,
    refetchInterval: 60000,
  });
  const health = useQuery({
    queryKey: ["admin-dashboard-health", user?.id],
    queryFn: getDashboardHealth,
    enabled: allowed,
    refetchInterval: 60000,
  });
  const results = useQuery({
    queryKey: ["admin-dashboard-search", user?.id, deferredSearch],
    queryFn: () => searchDashboard(deferredSearch),
    enabled: allowed && deferredSearch.trim().length >= 2,
  });
  const refresh = async () => {
    await Promise.all([
      client.invalidateQueries({ queryKey: ["admin-dashboard"] }),
      client.invalidateQueries({ queryKey: ["events"] }),
      client.invalidateQueries({ queryKey: ["public-events"] }),
      client.invalidateQueries({ queryKey: ["public-events-discovery"] }),
      client.invalidateQueries({ queryKey: ["public-event-detail"] }),
      client.invalidateQueries({ queryKey: ["public-home"] }),
      client.invalidateQueries({ queryKey: ["learning-area"] }),
      client.invalidateQueries({ queryKey: ["mentee-dashboard"] }),
      client.invalidateQueries({ queryKey: ["my-mentorship"] }),
    ]);
  };
  if (isLoading) return <PageLoader label='Loading dashboard…' />;
  if (!user) return <Navigate to='/login' replace />;
  if (!allowed)
    return (
      <main className='p-12 text-center space-y-5'>
        <Crown className='mx-auto text-violet-700' size={45} />
        <h1 className='text-2xl font-bold'>Administrator access required</h1>
        <p>
          The platform dashboard is available to Admin and Super Admin accounts.
        </p>
        <Link to='/' className='text-violet-700 underline'>
          Return home
        </Link>
      </main>
    );
  if (params.get("tab") === "users")
    return (
      <Navigate
        to={`/admin/users${params.get("role") ? `?role=${encodeURIComponent(params.get("role")!)}` : ""}`}
        replace
      />
    );
  if (params.get("tab") === "categories")
    return <Navigate to='/admin/categories' replace />;
  const legacyPanel =
    params.get("panel") ||
    (params.get("tab") === "bookings" ? "sessions" : null);
  if (
    legacyPanel &&
    ["programs", "sessions", "resources", "events"].includes(legacyPanel)
  )
    return <Navigate to={`/admin/${legacyPanel}`} replace />;
  const data = query.data;
  const label = hasRole(user, "super_admin") ? "Super Admin" : "Admin";
  const total =
    data?.metrics.find((metric) => metric.key === "users")?.value || 0;
  const number = (value: number) => value.toLocaleString(platform.language);
  const shortDate = (day: string) => platformDate(`${day}T12:00:00Z`, platform);
  const dateTime = (value: string) =>
    new Date(value).toLocaleTimeString(platform.language, {
      timeZone: platform.timezone,
      hour: "numeric",
      minute: "2-digit",
    });
  const periodLabel = data
    ? `${filter.period === "custom" ? "Custom" : `Last ${filter.period} Days`} (${shortDate(data.period.from)} – ${shortDate(data.period.to)})`
    : "Last 30 Days";
  const openList = (type: RecordType, window = "all") =>
    type === "activities"
      ? operations.current?.list(type, window)
      : navigate(
          `/admin/${type}${type === "events" && window === "upcoming" ? "?tab=upcoming" : ""}`,
        );
  const reportLink = (tab: string) =>
    `/admin/reports?${new URLSearchParams({ tab, period: filter.period, ...(filter.from ? { from: filter.from } : {}), ...(filter.to ? { to: filter.to } : {}) })}`;
  const relatedPage = (item: DashboardActivity) => {
    const paths: Record<string, string> = {
      user: `/admin/users?q=NH-${item.entity_id}`,
      program: `/admin/programs/${item.entity_id}`,
      session: `/admin/sessions/${item.entity_id}`,
      event: `/admin/events/${item.entity_id}`,
      resource: `/admin/resources/${item.entity_id}`,
      certificate: "/admin/achievements?tab=certificates",
      system: "/admin/system-settings",
    };
    return item.kind === "user" && !data?.capabilities.view_users
      ? undefined
      : paths[item.kind];
  };
  const openResult = (kind: string, id: number) => {
    if (kind === "user") navigate(`/admin/users?q=NH-${id}`);
    else {
      const section = {
        event: "events",
        program: "programs",
        session: "sessions",
        resource: "resources",
      }[kind];
      if (section) navigate(`/admin/${section}/${id}`);
    }
  };
  const actions: {
    label: string;
    icon: typeof Users;
    href: string;
    enabled: boolean;
  }[] = [
    {
      label: "Add User",
      icon: UserPlus,
      href: "/admin/users?action=add",
      enabled: !!data?.capabilities.add_user,
    },
    {
      label: "Create Program",
      icon: Layers,
      href: "/admin/programs?action=create",
      enabled: !!data?.capabilities.manage,
    },
    {
      label: "Schedule Session",
      icon: Video,
      href: "/admin/sessions?action=create",
      enabled: !!data?.capabilities.schedule,
    },
    {
      label: "Create Event",
      icon: CalendarDays,
      href: "/admin/events?action=create",
      enabled: !!data?.capabilities.manage,
    },
    {
      label: "Upload Resource",
      icon: UploadCloud,
      href: "/admin/resources?action=create",
      enabled: !!data?.capabilities.manage,
    },
  ];
  const run = (action: (typeof actions)[number]) => navigate(action.href);
  let cursor = 0;
  const gradient = data?.distribution
    .map((item) => {
      const start = cursor;
      cursor += total ? (item.count * 100) / total : 0;
      return `${roleColors[item.key]} ${start}% ${cursor}%`;
    })
    .join(",");
  const topMembers = Math.max(
    1,
    ...(data?.top_programs.map((program) => program.members) || []),
  );
  return (
    <AdminWorkspace
      active='dashboard'
      search={search}
      onSearch={setSearch}
      searchPlaceholder='Search users, mentors, sessions, events or resources…'
    >
      <div className='system-breadcrumb'>
        <Link to='/admin' aria-label='Admin dashboard'>
          <Home size={18} fill='currentColor' />
        </Link>
        <ChevronDown size={14} className='dash-breadcrumb-arrow' />
        <span>{label}</span>
        <ChevronDown size={14} className='dash-breadcrumb-arrow' />
        <span>Dashboard</span>
      </div>
      <div className='dash-mobile-search'>
        <Search size={18} />
        <input
          aria-label='Search dashboard records'
          placeholder='Search users, sessions, events or resources…'
          value={search}
          onChange={(event) => setSearch(event.target.value)}
        />
      </div>
      <div className='dash-page-heading'>
        <div>
          <h1>
            <Crown size={36} fill='currentColor' />
            {label} Dashboard
          </h1>
          <p>Platform overview, key metrics and system health.</p>
        </div>
        <div className='dash-header-controls'>
          <DropdownMenu>
            <DropdownMenuTrigger asChild>
              <button className='dash-period-button'>
                <CalendarDays size={21} />
                <span>{periodLabel}</span>
                <ChevronDown size={18} />
              </button>
            </DropdownMenuTrigger>
            <DropdownMenuContent align='end'>
              {["7", "30", "90"].map((value) => (
                <DropdownMenuItem
                  key={value}
                  onClick={() => setFilter({ period: value })}
                >
                  Last {value} Days
                </DropdownMenuItem>
              ))}
              <DropdownMenuItem
                onClick={() => {
                  setRange({
                    from: data?.period.from || "",
                    to: data?.period.to || "",
                  });
                  setRangeError("");
                  setRangeOpen(true);
                }}
              >
                Custom Range
              </DropdownMenuItem>
            </DropdownMenuContent>
          </DropdownMenu>
          <DropdownMenu>
            <DropdownMenuTrigger asChild>
              <button className='system-primary dash-quick-trigger'>
                <Plus size={22} />
                Quick Actions
                <ChevronDown size={16} />
              </button>
            </DropdownMenuTrigger>
            <DropdownMenuContent align='end'>
              {actions.map((action) => (
                <DropdownMenuItem
                  key={action.label}
                  disabled={!action.enabled}
                  onClick={() => run(action)}
                >
                  <action.icon size={17} className='mr-2' />
                  {action.label}
                </DropdownMenuItem>
              ))}
            </DropdownMenuContent>
          </DropdownMenu>
        </div>
      </div>
      {deferredSearch.trim().length >= 2 && (
        <section className='dash-search-results'>
          <header>
            <h2>
              <Search size={18} />
              Search Results
            </h2>
            <button onClick={() => setSearch("")}>Clear</button>
          </header>
          {results.isPending ? (
            <p role='status'>Searching platform records…</p>
          ) : results.isError ? (
            <p role='alert'>{operationError(results.error)}</p>
          ) : results.data?.length ? (
            <div>
              {results.data.map((result) => (
                <button
                  key={`${result.kind}-${result.id}`}
                  onClick={() => openResult(result.kind, result.id)}
                >
                  <strong>{result.title}</strong>
                  <small>
                    {result.kind} · {result.description}
                  </small>
                  <ArrowRight size={16} />
                </button>
              ))}
            </div>
          ) : (
            <p>No records match this search.</p>
          )}
        </section>
      )}
      {query.isPending ? (
        <DashboardSkeleton variant='overview' />
      ) : query.isError ? (
        <div className='system-loading' role='alert'>
          <p>{operationError(query.error)}</p>
          <button className='system-outline' onClick={() => query.refetch()}>
            Retry Dashboard
          </button>
        </div>
      ) : (
        data && (
          <>
            <div className='dash-metrics'>
              {data.metrics.map((metric) => {
                const info = metricInfo[metric.key as keyof typeof metricInfo];
                const Icon = info.icon;
                const clickable =
                  metric.key === "sessions" ||
                  metric.key === "events" ||
                  data.capabilities.view_users;
                return (
                  <button
                    key={metric.key}
                    className={`dash-metric ${info.color}`}
                    disabled={!clickable}
                    title={info.description}
                    onClick={() =>
                      metric.key === "sessions" || metric.key === "events"
                        ? openList(metric.key as RecordType, "period")
                        : navigate(
                            metric.key === "mentees"
                              ? "/admin/mentees"
                              : metric.key === "mentors"
                                ? "/admin/mentors"
                                : "/admin/users",
                          )
                    }
                  >
                    <span className='dash-metric-icon'>
                      <Icon size={34} />
                    </span>
                    <div>
                      <strong>{number(metric.value)}</strong>
                      <div>
                        <span>{info.label}</span>
                        <ChangeBadge value={metric.change} />
                      </div>
                    </div>
                  </button>
                );
              })}
            </div>
            <div className='dash-analysis-grid'>
              <section className='dash-card dash-growth'>
                <header>
                  <h2>
                    <Users fill='currentColor' />
                    User Growth
                  </h2>
                  <Link
                    className='dash-chart-key'
                    to={reportLink("overview")}
                    aria-label='View user growth report'
                  >
                    <i />
                    Total Users <ArrowRight size={14} />
                  </Link>
                </header>
                {total ? (
                  <div
                    className='dash-growth-chart'
                    role='img'
                    aria-label={`Cumulative users from ${data.period.from} to ${data.period.to}`}
                  >
                    <ResponsiveContainer width='100%' height='100%'>
                      <AreaChart
                        data={data.growth}
                        margin={{ top: 8, right: 9, left: -20, bottom: 0 }}
                      >
                        <defs>
                          <linearGradient
                            id='admin-user-growth'
                            x1='0'
                            y1='0'
                            x2='0'
                            y2='1'
                          >
                            <stop
                              offset='0%'
                              stopColor='#8d15ff'
                              stopOpacity={0.35}
                            />
                            <stop
                              offset='100%'
                              stopColor='#8d15ff'
                              stopOpacity={0.08}
                            />
                          </linearGradient>
                        </defs>
                        <CartesianGrid stroke='#e6d8fb' vertical={false} />
                        <XAxis
                          dataKey='date'
                          tickFormatter={(value) =>
                            new Date(`${value}T12:00:00Z`).toLocaleDateString(
                              platform.language,
                              {
                                timeZone: platform.timezone,
                                month: "short",
                                day: "numeric",
                              },
                            )
                          }
                          tick={{ fontSize: 10, fill: "#211245" }}
                          minTickGap={26}
                          axisLine={{ stroke: "#b29cdd" }}
                          tickLine={false}
                        />
                        <YAxis
                          allowDecimals={false}
                          domain={[0, "auto"]}
                          tick={{ fontSize: 10, fill: "#211245" }}
                          tickFormatter={(value) => number(Number(value))}
                          tickLine={false}
                          axisLine={{ stroke: "#b29cdd" }}
                        />
                        <Tooltip
                          labelFormatter={(value) => shortDate(String(value))}
                          formatter={(value) => [
                            number(Number(value)),
                            "Total users",
                          ]}
                          contentStyle={{
                            borderRadius: 9,
                            borderColor: "#dfcbfa",
                            fontSize: 12,
                          }}
                        />
                        <Area
                          type='monotone'
                          dataKey='users'
                          stroke='#7d0aee'
                          strokeWidth={2.5}
                          fill='url(#admin-user-growth)'
                          activeDot={{ r: 5 }}
                        />
                      </AreaChart>
                    </ResponsiveContainer>
                  </div>
                ) : (
                  <p className='dash-empty'>
                    No user accounts were recorded by this end date.
                  </p>
                )}
              </section>
              <section className='dash-card dash-roles'>
                <header>
                  <h2>
                    <UserRound fill='currentColor' />
                    Users by Role
                  </h2>
                  <Link
                    className='text-xs font-bold text-violet-700'
                    to={reportLink("overview")}
                    aria-label='View role distribution report'
                  >
                    <ArrowRight size={16} />
                  </Link>
                </header>
                <div className='dash-roles-content'>
                  <div
                    className='dash-role-donut'
                    style={{
                      background: total
                        ? `conic-gradient(${gradient})`
                        : "#eae0f5",
                    }}
                    role='img'
                    aria-label={`Distribution of ${number(total)} users by role`}
                  >
                    <div>
                      <strong>{number(total)}</strong>
                      <span>Users</span>
                    </div>
                  </div>
                  <ul>
                    {data.distribution
                      .filter((item) => item.key !== "other" || item.count > 0)
                      .map((item) => (
                        <li key={item.key}>
                          <i style={{ background: roleColors[item.key] }} />
                          <span>{roleLabels[item.key]}</span>
                          <strong>
                            {total
                              ? ((item.count * 100) / total).toFixed(1)
                              : "0.0"}
                            % <small>({number(item.count)})</small>
                          </strong>
                        </li>
                      ))}
                  </ul>
                </div>
                <p className='dash-card-note'>
                  Each user is counted once. Current roles apply to accounts
                  created by the selected end date.
                </p>
              </section>
              <section className='dash-card dash-health'>
                <header>
                  <h2>
                    <Activity />
                    System Health
                  </h2>
                  <button
                    aria-label='Refresh system health'
                    className='dash-icon-button'
                    disabled={health.isFetching}
                    onClick={() => health.refetch()}
                  >
                    <RefreshCw size={14} />
                  </button>
                </header>
                {health.isPending ? (
                  <p className='dash-empty' role='status'>
                    Checking health…
                  </p>
                ) : health.isError ? (
                  <div className='dash-empty' role='alert'>
                    <p>Health check unavailable.</p>
                    <button
                      className='system-outline'
                      onClick={() => health.refetch()}
                    >
                      Retry
                    </button>
                  </div>
                ) : (
                  <>
                    <ul>
                      {health.data?.checks.map((check) => (
                        <li
                          key={check.key}
                          className={check.status}
                          title={check.detail}
                        >
                          <span className='dash-health-icon'>
                            {check.status === "ok" ? (
                              <Check size={12} />
                            ) : (
                              <CircleHelp size={16} />
                            )}
                          </span>
                          <span>{check.label}</span>
                          <strong>{check.value}</strong>
                        </li>
                      ))}
                      <li title={health.data?.uptime_scope}>
                        <Clock size={17} />
                        <span>Process Uptime</span>
                        <strong>{uptime(health.data?.uptime_seconds)}</strong>
                      </li>
                    </ul>
                    <p className='dash-card-note'>
                      Configured services are not assumed operational.{" "}
                      <Link to='/admin/integrations'>Service settings</Link>
                    </p>
                  </>
                )}
              </section>
            </div>
            <div className='dash-feed-grid'>
              <section className='dash-card dash-activities'>
                <header>
                  <h2>
                    <List />
                    Recent Activities
                  </h2>
                  <button onClick={() => openList("activities")}>
                    View All <ArrowRight size={16} />
                  </button>
                </header>
                {data.activities.length ? (
                  <div>
                    {data.activities.map((item) => {
                      const Icon = activityIcons[item.kind] || Activity;
                      return (
                        <button
                          className={`dash-activity ${item.kind}`}
                          key={item.id}
                          onClick={() => setActivity(item)}
                        >
                          <span>
                            <Icon size={22} />
                          </span>
                          <div>
                            <h3>{item.title}</h3>
                            <p>{item.description}</p>
                          </div>
                          <time
                            title={platformDate(
                              item.occurred_at,
                              platform,
                              true,
                            )}
                          >
                            {elapsed(item.occurred_at)}
                          </time>
                        </button>
                      );
                    })}
                  </div>
                ) : (
                  <p className='dash-empty'>
                    No recorded activity in this range.
                  </p>
                )}
              </section>
              <section className='dash-card dash-programs'>
                <header>
                  <h2>
                    <Layers fill='currentColor' />
                    Top Programs
                  </h2>
                  <button onClick={() => openList("programs")}>
                    View All <ArrowRight size={16} />
                  </button>
                </header>
                {data.top_programs.length ? (
                  <div>
                    {data.top_programs.map((program) => (
                      <button
                        key={program.id}
                        className='dash-program-row'
                        onClick={() =>
                          navigate(`/admin/programs/${program.id}`)
                        }
                      >
                        <div>
                          <strong>{program.title}</strong>
                          <span>{number(program.members)}</span>
                        </div>
                        <div className='dash-program-progress'>
                          <span
                            style={{
                              width: `${(program.members * 100) / topMembers}%`,
                            }}
                          />
                        </div>
                      </button>
                    ))}
                  </div>
                ) : (
                  <p className='dash-empty'>
                    No active programs yet.
                    {data.capabilities.manage && (
                      <button
                        onClick={() =>
                          navigate("/admin/programs?action=create")
                        }
                      >
                        Create your first program <ArrowRight size={15} />
                      </button>
                    )}
                  </p>
                )}
                <p className='dash-card-note'>
                  Current active program memberships; independent of the
                  reporting window.
                </p>
              </section>
              <section className='dash-card dash-upcoming'>
                <header>
                  <h2>
                    <CalendarDays />
                    Upcoming Events
                  </h2>
                  <button onClick={() => openList("events", "upcoming")}>
                    View All <ArrowRight size={16} />
                  </button>
                </header>
                {data.upcoming_events.length ? (
                  <div>
                    {data.upcoming_events.map((event) => {
                      const date = new Date(event.starts_at);
                      return (
                        <button
                          className='dash-event-row'
                          key={event.id}
                          onClick={() => navigate(`/admin/events/${event.id}`)}
                        >
                          <time>
                            <small>
                              {date
                                .toLocaleDateString(platform.language, {
                                  timeZone: platform.timezone,
                                  month: "short",
                                })
                                .toUpperCase()}
                            </small>
                            <strong>
                              {date.toLocaleDateString(platform.language, {
                                timeZone: platform.timezone,
                                day: "2-digit",
                              })}
                            </strong>
                          </time>
                          <div>
                            <h3>{event.title}</h3>
                            <p>
                              {dateTime(event.starts_at)} –{" "}
                              {dateTime(event.ends_at)}
                            </p>
                          </div>
                          <span>
                            <Users size={18} />
                            {number(event.registrations)}
                          </span>
                        </button>
                      );
                    })}
                  </div>
                ) : (
                  <p className='dash-empty'>
                    No upcoming events.
                    {data.capabilities.manage && (
                      <button
                        onClick={() => navigate("/admin/events?action=create")}
                      >
                        Create an event <ArrowRight size={15} />
                      </button>
                    )}
                  </p>
                )}
                <p className='dash-card-note'>
                  Next events from now · {platform.timezone}.
                </p>
              </section>
            </div>
            <div className='dash-bottom-grid'>
              <section className='dash-card dash-quick-actions'>
                <header>
                  <h2>
                    <Zap fill='currentColor' />
                    Quick Actions
                  </h2>
                </header>
                <div>
                  {actions.map((action) => (
                    <button
                      key={action.label}
                      disabled={!action.enabled}
                      onClick={() => run(action)}
                    >
                      <action.icon size={29} />
                      <span>{action.label}</span>
                    </button>
                  ))}
                </div>
              </section>
              <section className='dash-card dash-insights'>
                <header>
                  <h2>
                    <TrendingUp />
                    Key Insights
                  </h2>
                </header>
                <div>
                  <article className='green'>
                    <Link
                      className='flex w-full items-center gap-2 rounded-lg [&>svg]:w-7 [&>svg]:shrink-0 focus-visible:outline focus-visible:outline-2 focus-visible:outline-violet-600'
                      to={reportLink("overview")}
                    >
                      <TrendingUp size={34} />
                      <div>
                        <strong>
                          {data.insights.user_growth === null
                            ? "—"
                            : `${data.insights.user_growth > 0 ? "+" : ""}${data.insights.user_growth.toFixed(1)}%`}
                        </strong>
                        <p>User growth</p>
                        <small>
                          {data.insights.user_growth === null
                            ? "No previous-period baseline"
                            : `${number(data.insights.new_users)} new vs ${number(data.insights.previous_new_users)} previously`}
                        </small>
                      </div>
                    </Link>
                  </article>
                  <article className='purple'>
                    <Link
                      className='flex w-full items-center gap-2 rounded-lg [&>svg]:w-7 [&>svg]:shrink-0 focus-visible:outline focus-visible:outline-2 focus-visible:outline-violet-600'
                      to={"/admin/goals"}
                    >
                      <Target size={34} />
                      <div>
                        <strong>
                          {data.insights.goal_completion === null
                            ? "—"
                            : `${data.insights.goal_completion}%`}
                        </strong>
                        <p>Goal completion</p>
                        <small>
                          {number(data.insights.goal_count)} tracked mentee
                          goals
                        </small>
                      </div>
                    </Link>
                  </article>
                  <article className='blue'>
                    <Link
                      className='flex w-full items-center gap-2 rounded-lg [&>svg]:w-7 [&>svg]:shrink-0 focus-visible:outline focus-visible:outline-2 focus-visible:outline-violet-600'
                      to={"/admin/sessions"}
                    >
                      <TrendingUp size={34} />
                      <div>
                        <strong>
                          {data.insights.session_rating === null
                            ? "—"
                            : `${data.insights.session_rating}/5`}
                        </strong>
                        <p>Avg. session rating</p>
                        <small>
                          {number(data.insights.review_count)} reviews in this
                          period
                        </small>
                      </div>
                    </Link>
                  </article>
                </div>
              </section>
            </div>
            <p className='dash-report-note'>
              Totals include accounts created by the selected end date; goals
              use their current completion status. Session and event counts use
              scheduled dates.{" "}
              {query.isFetching ? "Updating…" : "Metrics refresh every minute."}
            </p>
            <DashboardOperations
              ref={operations}
              filter={filter}
              manage={data.capabilities.manage}
              schedule={data.capabilities.schedule}
              initialPanel={
                params.get("panel") ||
                (params.get("tab") === "bookings" ? "sessions" : null)
              }
              onChanged={refresh}
            />
          </>
        )
      )}
      <Dialog open={rangeOpen} onOpenChange={setRangeOpen}>
        <DialogContent className='dash-dialog'>
          <DialogHeader>
            <DialogTitle>Reporting Date Range</DialogTitle>
            <DialogDescription>
              Choose up to 366 days, ending no later than today in{" "}
              {platform.timezone}. Comparisons use the preceding equal-length
              period.
            </DialogDescription>
          </DialogHeader>
          <form
            onSubmit={(event) => {
              event.preventDefault();
              const days =
                (Date.parse(range.to) - Date.parse(range.from)) / 86400000 + 1;
              const today = new Intl.DateTimeFormat("en-CA", {
                timeZone: platform.timezone,
                year: "numeric",
                month: "2-digit",
                day: "2-digit",
              }).format(new Date());
              if (
                !Number.isFinite(days) ||
                days < 1 ||
                days > 366 ||
                range.to > today
              )
                return setRangeError(
                  "Choose 1–366 days ending no later than today",
                );
              setFilter({ period: "custom", ...range });
              setRangeOpen(false);
            }}
          >
            <div className='dash-form-columns'>
              <label>
                From
                <input
                  aria-label='Report from date'
                  type='date'
                  required
                  value={range.from}
                  onChange={(event) =>
                    setRange((current) => ({
                      ...current,
                      from: event.target.value,
                    }))
                  }
                />
              </label>
              <label>
                To
                <input
                  aria-label='Report to date'
                  type='date'
                  required
                  value={range.to}
                  onChange={(event) =>
                    setRange((current) => ({
                      ...current,
                      to: event.target.value,
                    }))
                  }
                />
              </label>
            </div>
            {rangeError && (
              <p className='dash-operation-error' role='alert'>
                {rangeError}
              </p>
            )}
            <button className='system-primary'>Apply Date Range</button>
          </form>
        </DialogContent>
      </Dialog>
      <Dialog
        open={!!activity}
        onOpenChange={(open) => {
          if (!open) setActivity(null);
        }}
      >
        <DialogContent className='dash-dialog'>
          <DialogHeader>
            <DialogTitle>{activity?.title || "Activity"}</DialogTitle>
            <DialogDescription>
              {activity && platformDate(activity.occurred_at, platform, true)}
            </DialogDescription>
          </DialogHeader>
          <p>{activity?.description}</p>
          {activity && relatedPage(activity) && (
            <Link className='system-primary' to={relatedPage(activity)!}>
              Open Related Page <ArrowRight size={16} />
            </Link>
          )}
          <button
            className='system-outline'
            onClick={() => {
              setActivity(null);
              openList("activities");
            }}
          >
            View Activity History <ArrowRight size={16} />
          </button>
        </DialogContent>
      </Dialog>
    </AdminWorkspace>
  );
}
