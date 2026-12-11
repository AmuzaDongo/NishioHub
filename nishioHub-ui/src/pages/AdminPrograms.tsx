import { ProgramEditor } from '@/components/admin/program-editor';
import { useProgramCatalog } from "@/lib/use-program-catalog";
import {
  ProgramBanner,
} from "@/components/program-banner";
import { PageLoader } from "@/components/loaders/PageLoader";
import { DashboardSkeleton } from "@/components/loaders/DashboardSkeleton";
import {
  useDeferredValue,
  useEffect,
  useRef,
  useState,
  type ReactNode,
} from "react";
import { Link, Navigate, useNavigate, useSearchParams } from "react-router-dom";
import { useQuery, useMutation, useQueryClient } from "@tanstack/react-query";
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
  Archive,
  ArrowDown,
  ArrowRight,
  ArrowUp,
  ArrowUpDown,
  Award,
  BarChart3,
  BriefcaseBusiness,
  Check,
  CheckCircle2,
  ChevronDown,
  ChevronLeft,
  ChevronRight,
  Code2,
  Download,
  Ellipsis,
  Eye,
  FileText,
  GraduationCap,
  Home,
  Pencil,
  PieChart,
  Plus,
  RotateCcw,
  Search,
  ShieldCheck,
  Sprout,
  Star,
  TrendingUp,
  Trophy,
  Upload,
  Users,
} from "lucide-react";
import { AdminWorkspace } from "@/components/layout/admin-workspace";
import { ProgramPicker } from "@/components/admin/program-picker";
import {
  DashboardOperations,
  type DashboardOperationsHandle,
} from "@/components/admin/dashboard-operations";
import { Avatar, AvatarFallback, AvatarImage } from "@/components/ui/avatar";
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
import { assetUrl, platformDate, usePlatform } from "@/lib/platform-context";
import { hasRole, isPlatformAdmin } from "@/lib/utils";
import { saveDownload } from "@/lib/achievements-api";
import {
  enrollProgramMembers,
  exportPrograms,
  getProgram,
  getPrograms,
  importPrograms,
  previewPrograms,
  programBulkStatus,
  programMembers,
  programRecords,
  programTemplate,
  updateEnrollment,
  withdrawEnrollment,
  type AdminProgram,
  type Enrollment,
  type ProgramFilters,
  type ProgramImportPreview,
  type ProgramStatus,
} from "@/lib/admin-programs-api";
import { toast } from "sonner";
const card =
  "rounded-2xl border border-violet-100 bg-white/80 shadow-[0_2px_3px_#6e26ba12]";
const outline =
  "inline-flex items-center justify-center gap-2 rounded-lg border border-violet-200 bg-white/70 px-3 py-2 text-xs font-bold text-violet-700 hover:bg-violet-50 disabled:cursor-not-allowed disabled:opacity-40";
const primary =
  "inline-flex items-center justify-center gap-2 rounded-lg bg-gradient-to-b from-violet-600 to-violet-800 px-5 py-2.5 text-sm font-bold text-white hover:from-violet-500 disabled:cursor-not-allowed disabled:opacity-40";
const input =
  "w-full min-w-0 rounded-lg border border-violet-200 bg-white/70 px-3 py-2 text-sm outline-none focus:border-violet-500 focus:ring-2 focus:ring-violet-100";
const iconButton =
  "inline-flex size-8 shrink-0 items-center justify-center rounded-lg border border-violet-200 bg-white/80 text-violet-700 hover:bg-violet-50 disabled:opacity-30";
const defaults: ProgramFilters = {
  q: "",
  tab: "all",
  status: "all",
  category_id: "",
  mentor_id: "",
  sort: "created",
  direction: "desc",
  page: 1,
  per_page: 5,
  months: "6",
};
const icons: Record<string, typeof Users> = {
  graduation: GraduationCap,
  chart: BarChart3,
  code: Code2,
  sprout: Sprout,
  users: Users,
  briefcase: BriefcaseBusiness,
};
const colors = [
  "#7c00ff",
  "#008aff",
  "#00bc26",
  "#ffba00",
  "#ff2792",
  "#aaa6b5",
];
const tones = [
  "bg-violet-100 text-violet-800",
  "bg-blue-100 text-blue-700",
  "bg-green-100 text-green-800",
  "bg-amber-100 text-amber-800",
  "bg-pink-100 text-pink-800",
];
function errorText(e: unknown) {
  const detail = (e as { response?: { data?: { detail?: string | string[] } } })
    ?.response?.data?.detail;
  return Array.isArray(detail)
    ? detail.join(", ")
    : detail || "The request could not be completed. Please try again.";
}
function Status({ value }: { value: string }) {
  return (
    <span
      className={`inline-flex rounded-full px-3 py-1 text-[11px] font-bold capitalize ${value === "active" ? "bg-green-100 text-green-700" : value === "ongoing" ? "bg-blue-100 text-blue-700" : value === "archived" ? "bg-slate-100 text-slate-600" : "bg-violet-100 text-violet-700"}`}
    >
      {value}
    </span>
  );
}
function Delta({ value }: { value: number | null }) {
  return value === null ? null : (
    <span
      className={`inline-flex items-center whitespace-nowrap rounded-md px-1 py-0.5 text-[10px] font-bold ${value >= 0 ? "bg-green-100 text-green-700" : "bg-red-100 text-red-600"}`}
    >
      {value >= 0 ? <ArrowUp size={12} /> : <ArrowDown size={12} />}
      {Math.abs(value).toFixed(1)}%
    </span>
  );
}
function Person({ name, avatar }: { name: string; avatar?: string | null }) {
  return (
    <Avatar className='size-8 shrink-0 border-2 border-white'>
      <AvatarImage src={assetUrl(avatar)} alt={name} />
      <AvatarFallback className='bg-violet-100 text-[10px] text-violet-700'>
        {name
          .split(" ")
          .map((s) => s[0])
          .slice(0, 2)
          .join("")}
      </AvatarFallback>
    </Avatar>
  );
}
function Field({ label, children }: { label: string; children: ReactNode }) {
  return (
    <label className='flex min-w-0 flex-col gap-1.5 text-sm font-semibold'>
      {label}
      {children}
    </label>
  );
}
export default function AdminPrograms() {
  const [navigationParams, setNavigationParams] = useSearchParams();
  const navigate = useNavigate();
  const { user, isLoading } = useAuth();
  const platform = usePlatform();
  const client = useQueryClient();
  const taxonomy = useProgramCatalog();
  const [filters, setFilters] = useState<ProgramFilters>(defaults);
  const deferred = useDeferredValue(filters.q);
  const [selected, setSelected] = useState<number[]>([]);
  const [view, setView] = useState<number | null>(null);
  const [detailTab, setDetailTab] = useState<
    "members" | "sessions" | "resources"
  >("members");
  const [memberPage, setMemberPage] = useState(1);
  const [memberSearch, setMemberSearch] = useState("");
  const [memberStatus, setMemberStatus] = useState("active");
  const [editor, setEditor] = useState<{ program: AdminProgram | null } | null>(
    null,
  );
  const [error, setError] = useState("");
  const [statusChange, setStatusChange] = useState<{
    programs: AdminProgram[];
    status: ProgramStatus;
  } | null>(null);
  const [enrollOpen, setEnrollOpen] = useState(false);
  const [people, setPeople] = useState<number[]>([]);
  const [memberChange, setMemberChange] = useState<{
    member: Enrollment;
    withdraw: boolean;
  } | null>(null);
  const [progress, setProgress] = useState(0);
  const [importOpen, setImportOpen] = useState(false);
  const [file, setFile] = useState<File | null>(null);
  const [preview, setPreview] = useState<ProgramImportPreview | null>(null);
  const operations = useRef<DashboardOperationsHandle>(null);
  const tableRef = useRef<HTMLElement>(null);
  const allowed = !!user && isPlatformAdmin(user);
  const query = useQuery({
    queryKey: ["admin-programs", user?.id, { ...filters, q: deferred }],
    queryFn: () => getPrograms({ ...filters, q: deferred }),
    enabled: allowed,
    placeholderData: (previous) => previous,
  });
  const details = useQuery({
    queryKey: ["admin-program", user?.id, view],
    queryFn: () => getProgram(view!),
    enabled: allowed && view !== null,
  });
  const members = useQuery({
    queryKey: [
      "program-members",
      user?.id,
      view,
      memberPage,
      memberSearch,
      memberStatus,
    ],
    queryFn: () =>
      programMembers(view!, memberPage, memberSearch, memberStatus),
    enabled: allowed && view !== null && detailTab === "members",
  });
  const records = useQuery({
    queryKey: ["program-records", user?.id, view, detailTab, memberPage],
    queryFn: () => programRecords(view!, detailTab, memberPage),
    enabled: allowed && view !== null && detailTab !== "members",
  });
  const data = query.data;
  const manage = !!data?.capabilities.manage;
  const current = details.data;
  useEffect(() => {
    if (data && filters.page > Math.max(1, data.meta.total_pages))
      setFilters((current) => ({
        ...current,
        page: Math.max(1, data.meta.total_pages),
      }));
  }, [data, filters.page]);
  const refresh = async () => {
    setSelected([]);
    await Promise.all(
      [
        "admin-programs",
        "admin-program",
        "program-members",
        "program-records",
        "program-options",
        "admin-dashboard",
        "admin-operation",
        "admin-operation-list",
        "public-catalog",
        "public-programs",
        "public-program",
        "admin-operation-options",
        "admin-program-members",
        "admin-mentees",
        "admin-mentee-details",
        "my-mentorship",
        "mentee-dashboard",
      ].map((key) => client.invalidateQueries({ queryKey: [key] })),
    );
  };
  const fail = (e: unknown) => setError(errorText(e));
  const status = useMutation({
    mutationFn: () =>
      programBulkStatus(statusChange!.programs, statusChange!.status),
    onSuccess: async () => {
      setStatusChange(null);
      setError("");
      await refresh();
      toast.success("Program status updated");
    },
    onError: fail,
  });
  const enroll = useMutation({
    mutationFn: () => enrollProgramMembers(view!, people),
    onSuccess: async () => {
      setEnrollOpen(false);
      setPeople([]);
      await refresh();
      toast.success("Mentees enrolled");
    },
    onError: fail,
  });
  const memberAction = useMutation({
    mutationFn: async () => {
      if (memberChange!.withdraw)
        await withdrawEnrollment(view!, memberChange!.member);
      else await updateEnrollment(view!, memberChange!.member, progress);
    },
    onSuccess: async () => {
      setMemberChange(null);
      await refresh();
      toast.success("Enrollment updated");
    },
    onError: fail,
  });
  const exporter = useMutation({
    mutationFn: () => exportPrograms(filters, selected),
    onSuccess: (blob) => saveDownload(blob, "nishiohub-programs.csv"),
    onError: (e) => toast.error(errorText(e)),
  });
  const template = useMutation({
    mutationFn: programTemplate,
    onSuccess: (blob) => saveDownload(blob, "nishiohub-program-template.csv"),
    onError: fail,
  });
  const importer = useMutation({
    mutationFn: async (
      commit: boolean,
    ): Promise<ProgramImportPreview | { imported: number }> =>
      commit ? await importPrograms(file!) : await previewPrograms(file!),
    onSuccess: async (result) => {
      if ("imported" in result) {
        setImportOpen(false);
        setFile(null);
        setPreview(null);
        await refresh();
        toast.success(`${result.imported} programs imported`);
      } else {
        setPreview(result);
        setError("");
      }
    },
    onError: fail,
  });

  useEffect(() => {
    if (
      !query.data?.capabilities.manage ||
      navigationParams.get("action") !== "create"
    )
      return;
    setView(null);
    setError("");
    setEditor({ program: null });
    const next = new URLSearchParams(navigationParams);
    next.delete("action");
    setNavigationParams(next, { replace: true });
  }, [query.data?.capabilities.manage, navigationParams, setNavigationParams]);
  if (isLoading) return <PageLoader label='Loading programs…' />;
  if (!user) return <Navigate to='/login' replace />;
  if (!allowed)
    return (
      <main className='space-y-4 p-12 text-center'>
        <ShieldCheck className='mx-auto text-violet-700' size={40} />
        <h1 className='text-2xl font-bold'>Administrator access required</h1>
        <p>
          Program management is available to Admin and Super Admin accounts.
        </p>
        <Link to='/dashboard' className='text-violet-700 underline'>
          Return to dashboard
        </Link>
      </main>
    );
  function openView(id: number) {
    navigate(`/admin/programs/${id}`);
    setView(null);
    setDetailTab("members");
    setMemberPage(1);
    setMemberSearch("");
    setMemberStatus("active");
    setError("");
  }
  const edit = (program: AdminProgram | null) => { setView(null); setError(''); setEditor({ program }); };
  const filter = (changes: Partial<ProgramFilters>) => {
    setFilters((current) => ({ ...current, ...changes, page: 1 }));
    setSelected([]);
  };
  const sort = (key: string) =>
    filter({
      sort: key,
      direction:
        filters.sort === key && filters.direction === "desc" ? "asc" : "desc",
    });
  const setStatus = (programs: AdminProgram[], value: ProgramStatus) => {
    setError("");
    setStatusChange({ programs, status: value });
  };
  const number = (value: number) => value.toLocaleString(platform.language);
  const date = (value: string | null) =>
    value ? platformDate(`${value}T12:00:00Z`, platform) : "Not set";
  const errorBox = error && (
    <p
      className='rounded-lg border border-red-100 bg-red-50 p-3 text-sm text-red-700'
      role='alert'
    >
      {error}
      {/changed|reload/i.test(error) && (
        <span className='mt-1 block'>
          Close this dialog and reopen the record to load its latest revision.
        </span>
      )}
    </p>
  );
  let cursor = 0;
  const gradient = data?.distribution
    .map((part, index) => {
      const from = cursor;
      cursor += data.stats.total ? (part.count * 100) / data.stats.total : 0;
      return `${colors[index % colors.length]} ${from}% ${cursor}%`;
    })
    .join(",");
  const pageCount = Math.max(1, data?.meta.total_pages || 1);
  const pages = [
    ...new Set(
      [1, filters.page - 1, filters.page, filters.page + 1, pageCount].filter(
        (p) => p > 0 && p <= pageCount,
      ),
    ),
  ].sort((a, b) => a - b);
  const detailPage = detailTab === "members" ? members.data : records.data;
  const detailFetching =
    detailTab === "members" ? members.isFetching : records.isFetching;
  return (
    <AdminWorkspace
      active='programs'
      search={filters.q}
      onSearch={(q) => filter({ q })}
      searchPlaceholder='Search programs, mentors, mentees or resources…'
    >
      <nav
        className='mb-2 flex items-center gap-2 text-xs font-bold'
        aria-label='Breadcrumb'
      >
        <Link to='/admin' aria-label='Admin dashboard'>
          <Home size={18} fill='currentColor' />
        </Link>
        <ChevronRight size={14} />
        <span>{hasRole(user, "super_admin") ? "Super Admin" : "Admin"}</span>
        <ChevronRight size={14} />
        <span>Programs</span>
      </nav>
      <div className='mb-3 flex flex-wrap items-center justify-between gap-4'>
        <div>
          <h1 className='flex items-center gap-3 text-[30px] font-extrabold leading-tight tracking-tight'>
            <GraduationCap
              size={38}
              fill='currentColor'
              className='text-violet-700'
            />
            Programs
          </h1>
          <p className='mt-1 text-sm'>
            Create, manage and monitor mentorship and learning programs.
          </p>
        </div>
        <div className='flex flex-wrap gap-3'>
          <button
            className={outline}
            disabled={!data || query.isFetching || exporter.isPending}
            onClick={() => exporter.mutate()}
          >
            <Download size={18} />
            {exporter.isPending ? "Exporting…" : "Export"}
          </button>
          <button
            className={outline}
            disabled={!manage}
            onClick={() => {
              setError("");
              setFile(null);
              setPreview(null);
              setImportOpen(true);
            }}
          >
            <Upload size={18} />
            Import
          </button>
          <button
            className={primary}
            disabled={!manage}
            onClick={() => edit(null)}
          >
            <Plus size={21} />
            Add Program
          </button>
        </div>
      </div>
      {query.isPending ? (
        <DashboardSkeleton variant='list' />
      ) : query.isError ? (
        <div className={`${card} space-y-4 p-8`} role='alert'>
          <p>{errorText(query.error)}</p>
          <button className={outline} onClick={() => query.refetch()}>
            Retry
          </button>
        </div>
      ) : (
        data && (
          <>
            <div className='mb-4 grid gap-3 sm:grid-cols-2 xl:grid-cols-4'>
              {[
                {
                  label: "Total Programs",
                  value: number(data.stats.total),
                  icon: GraduationCap,
                  tone: "bg-violet-100 text-violet-700",
                  delta: data.stats.program_change,
                  note: "All saved programs; growth from the cumulative count before this month",
                },
                {
                  label: "Total Enrollments",
                  value: number(data.stats.enrollments),
                  icon: Users,
                  tone: "bg-green-100 text-green-600",
                  delta: data.stats.enrollment_change,
                  note: "Lifetime distinct learner/program enrollments, including withdrawals; growth from before this month",
                },
                {
                  label: "Active Participants",
                  value: number(data.stats.active_participants),
                  icon: BarChart3,
                  tone: "bg-blue-100 text-blue-500",
                  delta: null,
                  note: "Unique active accounts currently enrolled with authenticated activity in the last 30 days",
                },
                {
                  label: "Avg. Program Rating",
                  value:
                    data.stats.rating === null
                      ? "—"
                      : `${data.stats.rating} / 5`,
                  icon: Star,
                  tone: "bg-amber-50 text-amber-500",
                  delta: null,
                  note: `${data.stats.review_count} reviews of completed sessions linked to a program`,
                },
              ].map((metric, index) => (
                <article
                  className={`${card} flex min-w-0 items-center gap-3 px-3 py-3`}
                  key={metric.label}
                  title={metric.note}
                >
                  <span
                    className={`flex size-14 shrink-0 items-center justify-center rounded-full ${metric.tone}`}
                  >
                    <metric.icon
                      size={32}
                      fill={index === 3 ? "currentColor" : "none"}
                    />
                  </span>
                  <div className='min-w-0 flex-1'>
                    <strong className='block text-[27px] font-extrabold leading-tight'>
                      {metric.value}
                    </strong>
                    <span className='text-xs font-semibold'>
                      {metric.label}
                    </span>
                  </div>
                  <Delta value={metric.delta} />
                </article>
              ))}
            </div>
            <div
              className={`${card} mb-4 flex max-w-[1040px] overflow-x-auto p-1`}
              role='tablist'
              aria-label='Program status'
            >
              {[
                { value: "all", label: "All Programs", icon: GraduationCap },
                { value: "active", label: "Active", icon: CheckCircle2 },
                { value: "draft", label: "Draft", icon: FileText },
                { value: "archived", label: "Archived", icon: Archive },
              ].map((tab) => (
                <button
                  key={tab.value}
                  role='tab'
                  aria-selected={filters.tab === tab.value}
                  className={`flex min-w-[160px] flex-1 items-center justify-center gap-3 rounded-lg px-4 py-1.5 text-sm font-bold ${filters.tab === tab.value ? "bg-gradient-to-b from-violet-600 to-violet-800 text-white" : "border-r border-violet-100 hover:bg-violet-50"}`}
                  onClick={() =>
                    filter({
                      tab: tab.value,
                      status: "all",
                      rated_only: undefined,
                    })
                  }
                >
                  <tab.icon
                    size={23}
                    className={
                      tab.value === "active" && filters.tab !== tab.value
                        ? "text-green-600"
                        : ""
                    }
                  />
                  {tab.label}
                </button>
              ))}
            </div>
            <div className='mb-3 grid gap-3 md:grid-cols-2 xl:grid-cols-[2fr_1fr_1fr_1fr_1fr_auto]'>
              <label className='relative'>
                <Search
                  size={20}
                  className='absolute left-3 top-2.5 text-violet-700'
                />
                <input
                  className={`${input} pl-10`}
                  aria-label='Search programs by name or description'
                  placeholder='Search programs by name or description…'
                  value={filters.q}
                  onChange={(e) => filter({ q: e.target.value })}
                />
              </label>
              <ProgramPicker
                kind='categories'
                label='All Categories'
                selected={
                  filters.category_id
                    ? [
                        filters.category_id === "none"
                          ? 0
                          : Number(filters.category_id),
                      ]
                    : []
                }
                onChange={(ids) =>
                  filter({
                    category_id: ids.length
                      ? ids[0] === 0
                        ? "none"
                        : String(ids[0])
                      : "",
                  })
                }
              />
              <select
                className={input}
                aria-label='Program stage filter'
                disabled={taxonomy.isPending || taxonomy.isError}
                value={filters.stage || ""}
                onChange={(e) => filter({ stage: e.target.value })}
              >
                <option value=''>All Stages</option>
                {taxonomy.data?.stages.map((stage) => (
                  <option key={stage.key} value={stage.key}>
                    {stage.name}
                  </option>
                ))}
              </select>
              <select
                className={input}
                aria-label='Program status filter'
                value={filters.status}
                onChange={(e) => filter({ status: e.target.value })}
              >
                <option value='all'>All Statuses</option>
                {["active", "ongoing", "draft", "archived"].map((value) => (
                  <option key={value} value={value}>
                    {value.charAt(0).toUpperCase() + value.slice(1)}
                  </option>
                ))}
              </select>
              <ProgramPicker
                kind='mentors'
                label='All Mentors'
                selected={filters.mentor_id ? [Number(filters.mentor_id)] : []}
                onChange={(ids) =>
                  filter({ mentor_id: ids[0]?.toString() || "" })
                }
              />
              <button
                className={outline}
                onClick={() => {
                  setFilters(defaults);
                  setSelected([]);
                }}
              >
                <RotateCcw size={18} />
                Reset
              </button>
            </div>
            {taxonomy.isError && (
              <p role='alert' className='mb-3 text-sm text-red-700'>
                Program stages could not be loaded.{" "}
                <button
                  type='button'
                  className='underline'
                  onClick={() => taxonomy.refetch()}
                >
                  Retry
                </button>
              </p>
            )}
            {filters.rated_only && (
              <p className='mb-3 text-xs text-violet-700'>
                Showing rated active programs, ordered by rating.{" "}
                <button
                  className='font-bold underline'
                  onClick={() => filter({ rated_only: undefined })}
                >
                  Show all programs
                </button>
              </p>
            )}
            {selected.length > 0 && (
              <div className='mb-3 flex flex-wrap items-center gap-3 rounded-xl border border-violet-200 bg-violet-50 p-3 text-xs'>
                <strong>{selected.length} selected</strong>
                <DropdownMenu>
                  <DropdownMenuTrigger asChild>
                    <button
                      className={outline}
                      disabled={!manage || query.isFetching}
                    >
                      Change Status
                      <ChevronDown size={15} />
                    </button>
                  </DropdownMenuTrigger>
                  <DropdownMenuContent>
                    {(["active", "draft", "archived"] as const).map((value) => (
                      <DropdownMenuItem
                        className='capitalize'
                        key={value}
                        onClick={() =>
                          setStatus(
                            data.programs.filter((p) =>
                              selected.includes(p.id),
                            ),
                            value,
                          )
                        }
                      >
                        {value}
                      </DropdownMenuItem>
                    ))}
                  </DropdownMenuContent>
                </DropdownMenu>
                <button
                  className={outline}
                  disabled={exporter.isPending || query.isFetching}
                  onClick={() => exporter.mutate()}
                >
                  Export Selected
                </button>
                <button
                  className='ml-auto text-violet-700'
                  onClick={() => setSelected([])}
                >
                  Clear
                </button>
              </div>
            )}
            <section
              ref={tableRef}
              className={`${card} mb-4 overflow-hidden`}
              aria-label='Program records'
              aria-busy={query.isFetching}
            >
              <div className='overflow-x-auto'>
                <table className='w-full min-w-[1100px] text-left text-[11px]'>
                  <thead className='bg-violet-100/90'>
                    <tr>
                      {[
                        <input
                          key='select'
                          aria-label='Select all visible programs'
                          type='checkbox'
                          className='size-4 accent-violet-700'
                          disabled={query.isFetching || !data.programs.length}
                          checked={
                            data.programs.length > 0 &&
                            data.programs.every((p) => selected.includes(p.id))
                          }
                          onChange={(e) =>
                            setSelected(
                              e.target.checked
                                ? data.programs.map((p) => p.id)
                                : [],
                            )
                          }
                        />,
                        "#",
                        "Program",
                        "Category",
                        "Mentors",
                        <button
                          key='enrolled'
                          className='flex items-center gap-1'
                          onClick={() => sort("enrolled")}
                        >
                          Enrolled
                          <ArrowUpDown size={14} />
                        </button>,
                        "Progress",
                        <button
                          key='rating'
                          className='flex items-center gap-1'
                          onClick={() => sort("rating")}
                        >
                          Rating
                          <ArrowUpDown size={14} />
                        </button>,
                        "Status",
                        <button
                          key='start'
                          className='flex items-center gap-1 whitespace-nowrap'
                          onClick={() => sort("start")}
                        >
                          Start Date
                          <ArrowUpDown size={14} />
                        </button>,
                        "End Date",
                        "Actions",
                      ].map((heading, index) => (
                        <th
                          key={index}
                          className='whitespace-nowrap px-2 py-2 font-extrabold'
                        >
                          {heading}
                        </th>
                      ))}
                    </tr>
                  </thead>
                  <tbody>
                    {data.programs.map((program, index) => {
                      const Icon = icons[program.icon] || GraduationCap;
                      return (
                        <tr
                          key={program.id}
                          className='border-b border-violet-100 hover:bg-violet-50/60'
                        >
                          <td className='px-2 py-1'>
                            <input
                              type='checkbox'
                              aria-label={`Select ${program.title}`}
                              className='size-4 accent-violet-700'
                              disabled={query.isFetching}
                              checked={selected.includes(program.id)}
                              onChange={(e) =>
                                setSelected((current) =>
                                  e.target.checked
                                    ? [...current, program.id]
                                    : current.filter((id) => id !== program.id),
                                )
                              }
                            />
                          </td>
                          <td className='px-2 py-1'>
                            {(filters.page - 1) * filters.per_page + index + 1}
                          </td>
                          <td className='px-2 py-1'>
                            <button
                              className='flex min-w-0 items-center gap-2 text-left'
                              onClick={() => openView(program.id)}
                            >
                              {program.banner_url ? (
                                <ProgramBanner
                                  program={program}
                                  className='size-9 shrink-0 rounded-lg'
                                  fallback={<Icon size={23} />}
                                />
                              ) : (
                                <span
                                  className={`flex size-9 shrink-0 items-center justify-center rounded-full ${tones[(program.category?.id || program.id) % tones.length]}`}
                                >
                                  <Icon size={23} />
                                </span>
                              )}
                              <span className='block min-w-0 max-w-[225px]'>
                                <strong
                                  className='block truncate text-xs font-extrabold'
                                  title={program.title}
                                >
                                  {program.title}
                                </strong>
                                <span
                                  className='block truncate text-[10px]'
                                  title={program.description}
                                >
                                  {program.description || "No description"}
                                </span>
                              </span>
                            </button>
                          </td>
                          <td className='px-2 py-1'>
                            <span
                              className={`inline-block max-w-[125px] truncate rounded-full px-3 py-1 font-semibold ${tones[(program.category?.id || 0) % tones.length]}`}
                              title={program.category?.name}
                            >
                              {program.category?.name || "Uncategorized"}
                            </span>
                          </td>
                          <td className='px-2 py-1'>
                            <button
                              className='flex items-center -space-x-1'
                              aria-label={`View mentors for ${program.title}`}
                              onClick={() => openView(program.id)}
                            >
                              {program.mentors.slice(0, 2).map((mentor) => (
                                <Person
                                  key={mentor.id}
                                  name={mentor.name}
                                  avatar={mentor.avatar}
                                />
                              ))}
                              {program.mentors.length > 2 && (
                                <span className='flex size-7 items-center justify-center rounded-full bg-violet-100 text-[10px] font-bold'>
                                  +{program.mentors.length - 2}
                                </span>
                              )}
                              {!program.mentors.length && (
                                <span className='text-slate-500'>
                                  Unassigned
                                </span>
                              )}
                            </button>
                          </td>
                          <td className='px-2 py-1 text-xs font-semibold'>
                            {number(program.enrolled)}
                          </td>
                          <td className='min-w-[100px] px-2 py-1'>
                            <div className='flex items-center gap-2'>
                              <div
                                className='h-2 min-w-[50px] flex-1 overflow-hidden rounded-full bg-violet-100'
                                role='progressbar'
                                aria-label={`${program.title} enrollment progress`}
                                aria-valuenow={program.progress}
                                aria-valuemin={0}
                                aria-valuemax={100}
                              >
                                <div
                                  className='h-full rounded-full bg-gradient-to-r from-green-600 to-green-400'
                                  style={{ width: `${program.progress}%` }}
                                />
                              </div>
                              <strong className='text-[10px]'>
                                {program.progress}%
                              </strong>
                            </div>
                          </td>
                          <td className='px-2 py-1'>
                            <span className='inline-flex items-center gap-1 whitespace-nowrap font-bold'>
                              <Star
                                size={15}
                                className='text-amber-400'
                                fill='currentColor'
                              />
                              {program.rating === null
                                ? "—"
                                : program.rating.toFixed(1)}
                            </span>
                          </td>
                          <td className='px-2 py-1'>
                            <Status value={program.display_status} />
                          </td>
                          <td className='whitespace-nowrap px-2 py-1'>
                            {date(program.starts_on)}
                          </td>
                          <td className='whitespace-nowrap px-2 py-1'>
                            {date(program.ends_on)}
                          </td>
                          <td className='px-2 py-1'>
                            <div className='flex gap-1'>
                              <button
                                className={iconButton}
                                aria-label={`View ${program.title}`}
                                onClick={() => openView(program.id)}
                              >
                                <Eye size={17} />
                              </button>
                              <button
                                className={iconButton}
                                aria-label={`Edit ${program.title}`}
                                disabled={!manage || query.isFetching}
                                onClick={() => edit(program)}
                              >
                                <Pencil size={17} />
                              </button>
                              <DropdownMenu>
                                <DropdownMenuTrigger asChild>
                                  <button
                                    className={iconButton}
                                    aria-label={`More actions for ${program.title}`}
                                  >
                                    <Ellipsis size={19} />
                                  </button>
                                </DropdownMenuTrigger>
                                <DropdownMenuContent align='end'>
                                  <DropdownMenuItem
                                    onClick={() => openView(program.id)}
                                  >
                                    View enrollments and records
                                  </DropdownMenuItem>
                                  {(["active", "draft", "archived"] as const)
                                    .filter((s) => s !== program.status)
                                    .map((s) => (
                                      <DropdownMenuItem
                                        key={s}
                                        disabled={!manage || query.isFetching}
                                        className='capitalize'
                                        onClick={() => setStatus([program], s)}
                                      >
                                        Mark {s}
                                      </DropdownMenuItem>
                                    ))}
                                </DropdownMenuContent>
                              </DropdownMenu>
                            </div>
                          </td>
                        </tr>
                      );
                    })}
                  </tbody>
                </table>
                {!data.programs.length && (
                  <p className='p-10 text-center text-sm text-slate-500'>
                    No programs match these filters.
                  </p>
                )}
              </div>
              <div className='flex flex-wrap items-center justify-between gap-4 px-3 py-2 text-xs'>
                <span role='status'>
                  {query.isFetching ? "Updating… " : ""}Showing{" "}
                  {data.meta.total
                    ? (filters.page - 1) * filters.per_page + 1
                    : 0}{" "}
                  – {Math.min(filters.page * filters.per_page, data.meta.total)}{" "}
                  of {number(data.meta.total)} programs
                </span>
                <div className='flex flex-wrap items-center gap-1.5'>
                  <button
                    className={iconButton}
                    aria-label='Previous page'
                    disabled={filters.page <= 1 || query.isFetching}
                    onClick={() => {
                      setFilters((f) => ({ ...f, page: f.page - 1 }));
                      setSelected([]);
                    }}
                  >
                    <ChevronLeft size={18} />
                  </button>
                  {pages.map((page, index) => (
                    <span
                      key={page}
                      className='inline-flex items-center gap-1.5'
                    >
                      {index > 0 && page - pages[index - 1] > 1 && "…"}
                      <button
                        className={`${iconButton} ${page === filters.page ? "!bg-violet-700 !text-white" : ""}`}
                        aria-current={
                          page === filters.page ? "page" : undefined
                        }
                        aria-label={`Page ${page}`}
                        disabled={query.isFetching}
                        onClick={() => {
                          setFilters((f) => ({ ...f, page }));
                          setSelected([]);
                        }}
                      >
                        {page}
                      </button>
                    </span>
                  ))}
                  <button
                    className={iconButton}
                    aria-label='Next page'
                    disabled={filters.page >= pageCount || query.isFetching}
                    onClick={() => {
                      setFilters((f) => ({ ...f, page: f.page + 1 }));
                      setSelected([]);
                    }}
                  >
                    <ChevronRight size={18} />
                  </button>
                  <select
                    className={`${input} ml-2 !w-auto`}
                    aria-label='Programs per page'
                    value={filters.per_page}
                    onChange={(e) =>
                      filter({ per_page: Number(e.target.value) })
                    }
                  >
                    {[5, 10, 25, 50].map((size) => (
                      <option key={size} value={size}>
                        {size} per page
                      </option>
                    ))}
                  </select>
                </div>
              </div>
            </section>
            <div className='grid gap-3 lg:grid-cols-[1fr_1.05fr_1.05fr]'>
              <section className={`${card} min-w-0 p-4`}>
                <h2 className='mb-4 flex items-center gap-3 text-lg font-extrabold tracking-tight'>
                  <PieChart className='text-violet-700' fill='currentColor' />
                  Programs by Category
                </h2>
                {data.stats.total ? (
                  <div className='flex flex-wrap items-center justify-center gap-4 xl:flex-nowrap'>
                    <div
                      className='flex size-[165px] shrink-0 items-center justify-center rounded-full'
                      role='img'
                      aria-label='Programs distributed by category'
                      style={{ background: `conic-gradient(${gradient})` }}
                    >
                      <div className='flex size-[112px] flex-col items-center justify-center rounded-full bg-[#fcfaff]'>
                        <strong className='text-3xl font-extrabold'>
                          {number(data.stats.total)}
                        </strong>
                        <span className='text-sm font-semibold'>Programs</span>
                      </div>
                    </div>
                    <ul className='min-w-0 flex-1 space-y-3'>
                      {data.distribution.map((segment, index) => (
                        <li
                          className='flex items-center gap-2 text-[11px]'
                          key={String(segment.id)}
                          title={segment.name}
                        >
                          <span
                            className='size-3 shrink-0 rounded-full'
                            style={{
                              background: colors[index % colors.length],
                            }}
                          />
                          <span className='min-w-0 flex-1 truncate font-semibold'>
                            {segment.name}
                          </span>
                          <strong className='whitespace-nowrap'>
                            {((segment.count * 100) / data.stats.total).toFixed(
                              1,
                            )}
                            % ({number(segment.count)})
                          </strong>
                        </li>
                      ))}
                    </ul>
                  </div>
                ) : (
                  <p className='py-12 text-center text-sm text-slate-500'>
                    Add programs to see category distribution.
                  </p>
                )}
              </section>
              <section className={`${card} relative min-w-0 p-4`}>
                <header className='flex flex-wrap items-center justify-between gap-2'>
                  <h2 className='flex items-center gap-2 text-lg font-extrabold tracking-tight'>
                    <TrendingUp className='text-violet-700' />
                    Enrollment Trend
                  </h2>
                  <select
                    className='rounded-lg border border-violet-200 px-2 py-1 text-xs font-semibold'
                    aria-label='Enrollment trend period'
                    value={filters.months}
                    onChange={(e) => filter({ months: e.target.value })}
                  >
                    {["3", "6", "12"].map((m) => (
                      <option key={m} value={m}>
                        Last {m} Months
                      </option>
                    ))}
                  </select>
                </header>
                <div className='absolute right-4 top-12 z-10 flex justify-end'>
                  <span className='rounded-xl border border-violet-100 bg-green-50 px-3 py-1 text-center text-[9px]'>
                    <Delta value={data.trend_change} />
                    <small className='block'>
                      {data.trend_change === null
                        ? "No prior baseline"
                        : `vs. before these ${data.months} months`}
                    </small>
                  </span>
                </div>
                <div
                  className='h-[200px] w-full'
                  role='img'
                  aria-label='Cumulative lifetime enrollment records'
                >
                  <ResponsiveContainer width='100%' height='100%'>
                    <AreaChart
                      data={data.trend}
                      margin={{ top: 10, left: -15, right: 10, bottom: 0 }}
                    >
                      <defs>
                        <linearGradient
                          id='program-enrollment-fill'
                          x1='0'
                          y1='0'
                          x2='0'
                          y2='1'
                        >
                          <stop
                            offset='0%'
                            stopColor='#8500ff'
                            stopOpacity={0.35}
                          />
                          <stop
                            offset='100%'
                            stopColor='#8500ff'
                            stopOpacity={0.06}
                          />
                        </linearGradient>
                      </defs>
                      <CartesianGrid vertical={false} stroke='#e6d9ff' />
                      <XAxis
                        dataKey='month'
                        tickFormatter={(value) =>
                          new Date(`${value}T12:00:00Z`).toLocaleDateString(
                            platform.language,
                            { month: "short", timeZone: data.timezone },
                          )
                        }
                        tick={{ fontSize: 11 }}
                        tickLine={false}
                        axisLine={{ stroke: "#d8c8ee" }}
                      />
                      <YAxis
                        allowDecimals={false}
                        tick={{ fontSize: 11 }}
                        tickLine={false}
                        axisLine={false}
                      />
                      <Tooltip
                        labelFormatter={(value) =>
                          new Date(`${value}T12:00:00Z`).toLocaleDateString(
                            platform.language,
                            {
                              month: "long",
                              year: "numeric",
                              timeZone: data.timezone,
                            },
                          )
                        }
                        formatter={(value) => [
                          number(Number(value)),
                          "Enrollments",
                        ]}
                      />
                      <Area
                        type='monotone'
                        dataKey='enrollments'
                        stroke='#8000ff'
                        strokeWidth={2.5}
                        fill='url(#program-enrollment-fill)'
                        dot={{ r: 5, fill: "#8000ff", stroke: "#fff" }}
                      />
                    </AreaChart>
                  </ResponsiveContainer>
                </div>
              </section>
              <section className={`${card} min-w-0 p-4`}>
                <header className='mb-5 flex items-center justify-between gap-2'>
                  <h2 className='flex items-center gap-2 text-lg font-extrabold tracking-tight'>
                    <Trophy className='text-violet-700' fill='currentColor' />
                    Top Performing Programs
                  </h2>
                  <button
                    className='inline-flex shrink-0 items-center gap-1 text-xs font-bold text-violet-700'
                    onClick={() => {
                      filter({
                        tab: "active",
                        status: "all",
                        q: "",
                        category_id: "",
                        mentor_id: "",
                        rated_only: "true",
                        sort: "rating",
                        direction: "desc",
                      });
                      tableRef.current?.scrollIntoView({
                        behavior: "auto",
                        block: "start",
                      });
                    }}
                  >
                    View All
                    <ArrowRight size={15} />
                  </button>
                </header>
                {data.top_programs.length ? (
                  <div className='space-y-6'>
                    {data.top_programs.map((program, index) => (
                      <button
                        key={program.id}
                        className='flex w-full items-center gap-3 text-left'
                        onClick={() => openView(program.id)}
                      >
                        <Award
                          size={30}
                          className={
                            [
                              "text-amber-500",
                              "text-slate-400",
                              "text-orange-400",
                            ][index]
                          }
                        />
                        <span className='min-w-0 flex-1'>
                          <strong className='block truncate text-xs'>
                            {program.title}
                          </strong>
                          <span className='mt-2 block h-2 rounded-full bg-violet-100' />
                        </span>
                        <span className='inline-flex items-center gap-1 text-xs font-bold'>
                          <Star
                            size={17}
                            fill='#ffbd00'
                            className='text-amber-400'
                          />
                          {program.rating?.toFixed(1)}
                        </span>
                        <strong className='text-xs'>
                          {number(program.enrolled)}
                        </strong>
                      </button>
                    ))}
                  </div>
                ) : (
                  <p className='py-12 text-center text-sm text-slate-500'>
                    No active programs have completed-session reviews yet.
                  </p>
                )}
              </section>
            </div>
            <p className='mt-3 text-[10px] leading-relaxed text-slate-500'>
              Reports cover all programs; filters apply to the table and export.
              Enrollments count lifetime learner/program records, including
              withdrawals. Active participants are unique active learners with
              platform activity in the last 30 days. Progress averages saved
              progress for current enrollments. Ratings use completed sessions
              linked to each program. Ongoing is derived from an active
              program’s schedule.
            </p>
          </>
        )
      )}
      {editor && <ProgramEditor program={editor.program} onClose={() => setEditor(null)} onSaved={async program => { await refresh(); openView(program.id); toast.success('Program saved'); }}/>}
      <Dialog
        open={view !== null}
        onOpenChange={(open) => {
          if (!open) setView(null);
        }}
      >
        <DialogContent className='max-h-[90dvh] max-w-4xl overflow-y-auto rounded-2xl'>
          <DialogHeader>
            <DialogTitle>{current?.title || "Program Details"}</DialogTitle>
            <DialogDescription>
              Program information, mentor assignments and persisted enrollment
              records.
            </DialogDescription>
          </DialogHeader>
          {details.isPending ? (
            <PageLoader label='Loading program…' />
          ) : details.isError ? (
            <div role='alert'>
              <p>{errorText(details.error)}</p>
              <button className={outline} onClick={() => details.refetch()}>
                Retry
              </button>
            </div>
          ) : (
            current && (
              <>
                <div className='flex flex-wrap items-center justify-between gap-3'>
                  <Status value={current.display_status} />
                  <div className='flex gap-2'>
                    {manage && (
                      <button
                        className={outline}
                        disabled={details.isFetching}
                        onClick={() => edit(current)}
                      >
                        <Pencil size={15} />
                        Edit Program
                      </button>
                    )}
                    {manage && current.status !== "archived" && (
                      <button
                        className={primary}
                        disabled={details.isFetching}
                        onClick={() => {
                          setPeople([]);
                          setError("");
                          setEnrollOpen(true);
                        }}
                      >
                        <Plus size={16} />
                        Add Mentees
                      </button>
                    )}
                  </div>
                </div>
                <p className='whitespace-pre-wrap break-words text-sm'>
                  {current.description || "No description provided."}
                </p>
                <dl className='grid grid-cols-2 gap-3 rounded-xl bg-violet-50 p-3 text-xs sm:grid-cols-4'>
                  {[
                    ["Category", current.category?.name || "Uncategorized"],
                    ["Starts", date(current.starts_on)],
                    ["Ends", date(current.ends_on)],
                    ["Progress", `${current.progress}%`],
                    ["Enrolled", current.enrolled],
                    [
                      "Rating",
                      current.rating === null
                        ? "Not rated"
                        : `${current.rating} / 5`,
                    ],
                    ["Sessions", current.sessions],
                    ["Resources", current.resources],
                  ].map(([label, value]) => (
                    <div key={String(label)}>
                      <dt className='text-slate-500'>{label}</dt>
                      <dd className='font-bold'>{value}</dd>
                    </div>
                  ))}
                </dl>
                <div>
                  <h3 className='mb-2 text-sm font-bold'>Assigned Mentors</h3>
                  <div className='flex flex-wrap gap-3'>
                    {current.mentors.length ? (
                      current.mentors.map((m) => (
                        <div
                          className='flex items-center gap-2 text-xs'
                          key={m.id}
                        >
                          <Person name={m.name} avatar={m.avatar} />
                          <span>
                            {m.name}
                            {!m.active && (
                              <small className='block text-slate-500'>
                                Inactive account
                              </small>
                            )}
                          </span>
                        </div>
                      ))
                    ) : (
                      <p className='text-sm text-slate-500'>
                        No mentors assigned.
                      </p>
                    )}
                  </div>
                </div>
                <div
                  className='flex gap-2 border-b border-violet-100 pb-2'
                  role='tablist'
                  aria-label='Program detail sections'
                >
                  {(["members", "sessions", "resources"] as const).map(
                    (type) => (
                      <button
                        role='tab'
                        aria-selected={detailTab === type}
                        className={detailTab === type ? primary : outline}
                        key={type}
                        onClick={() => {
                          setDetailTab(type);
                          setMemberPage(1);
                        }}
                      >
                        {type === "members"
                          ? "Enrollments"
                          : type.charAt(0).toUpperCase() + type.slice(1)}
                      </button>
                    ),
                  )}
                </div>
                {detailTab === "members" ? (
                  <>
                    <div className='flex flex-wrap gap-3'>
                      <input
                        className={`${input} flex-1`}
                        aria-label='Search program enrollments'
                        placeholder='Search enrolled mentees…'
                        value={memberSearch}
                        onChange={(e) => {
                          setMemberSearch(e.target.value);
                          setMemberPage(1);
                        }}
                      />
                      <select
                        className={`${input} !w-auto`}
                        aria-label='Enrollment status filter'
                        value={memberStatus}
                        onChange={(e) => {
                          setMemberStatus(e.target.value);
                          setMemberPage(1);
                        }}
                      >
                        <option value='active'>Current</option>
                        <option value='withdrawn'>Withdrawn</option>
                        <option value='all'>All enrollments</option>
                      </select>
                    </div>
                    {members.isPending ? (
                      <PageLoader label='Loading enrollments…' />
                    ) : members.isError ? (
                      <div role='alert'>
                        <p>{errorText(members.error)}</p>
                        <button
                          className={outline}
                          onClick={() => members.refetch()}
                        >
                          Retry
                        </button>
                      </div>
                    ) : members.data?.items.length ? (
                      <div>
                        {members.data.items.map((member) => (
                          <div
                            className='flex flex-wrap items-center gap-3 border-b border-violet-100 py-3'
                            key={member.id}
                          >
                            <Person name={member.name} avatar={member.avatar} />
                            <div className='min-w-0 flex-1'>
                              {data?.capabilities.view_users ? (
                                <Link
                                  className='text-sm font-bold text-violet-800 hover:underline'
                                  to={`/admin/mentees/${member.user_id}`}
                                >
                                  {member.name}
                                </Link>
                              ) : (
                                <strong className='text-sm'>
                                  {member.name}
                                </strong>
                              )}
                              <p className='text-[10px] text-slate-500'>
                                {member.active
                                  ? "Current enrollment"
                                  : "Withdrawn"}{" "}
                                · Joined {date(member.joined_at.slice(0, 10))}
                                {!member.account_active &&
                                  " · Account inactive"}
                              </p>
                            </div>
                            <strong className='text-sm'>
                              {member.progress}%
                            </strong>
                            {manage && member.active && (
                              <>
                                <button
                                  className={outline}
                                  disabled={
                                    current.status === "archived" ||
                                    details.isFetching ||
                                    members.isFetching
                                  }
                                  aria-label={`Update progress for ${member.name}`}
                                  onClick={() => {
                                    setError("");
                                    setProgress(member.progress);
                                    setMemberChange({
                                      member,
                                      withdraw: false,
                                    });
                                  }}
                                >
                                  Update Progress
                                </button>
                                <button
                                  className={outline}
                                  disabled={
                                    details.isFetching || members.isFetching
                                  }
                                  aria-label={`Withdraw ${member.name}`}
                                  onClick={() => {
                                    setError("");
                                    setMemberChange({ member, withdraw: true });
                                  }}
                                >
                                  Withdraw
                                </button>
                              </>
                            )}
                          </div>
                        ))}
                      </div>
                    ) : (
                      <p className='p-6 text-center text-sm text-slate-500'>
                        No enrollments match this view.
                      </p>
                    )}
                  </>
                ) : records.isPending ? (
                  <p role='status'>Loading {detailTab}…</p>
                ) : records.isError ? (
                  <div role='alert'>
                    <p>{errorText(records.error)}</p>
                    <button
                      className={outline}
                      onClick={() => records.refetch()}
                    >
                      Retry
                    </button>
                  </div>
                ) : records.data?.items.length ? (
                  <div>
                    {records.data.items.map((record) => (
                      <button
                        key={record.id}
                        className='flex w-full items-center justify-between gap-3 border-b border-violet-100 py-3 text-left'
                        onClick={() => {
                          setView(null);
                          operations.current?.record(record.kind, record.id);
                        }}
                      >
                        <span>
                          <strong className='text-sm'>{record.title}</strong>
                          <small className='block text-xs text-slate-500'>
                            {record.scheduled_at
                              ? platformDate(
                                  record.scheduled_at,
                                  platform,
                                  true,
                                )
                              : record.description}
                          </small>
                        </span>
                        <span className='text-xs capitalize'>
                          {record.status}
                        </span>
                        <ArrowRight size={17} className='text-violet-700' />
                      </button>
                    ))}
                  </div>
                ) : (
                  <p className='p-6 text-center text-sm text-slate-500'>
                    No {detailTab} linked to this program.
                  </p>
                )}
                <div className='flex items-center justify-between gap-3 border-t border-violet-100 pt-4 text-xs'>
                  <button
                    className={outline}
                    disabled={memberPage <= 1 || detailFetching}
                    onClick={() => setMemberPage((p) => p - 1)}
                  >
                    Previous
                  </button>
                  <span>
                    Page {memberPage} · {number(detailPage?.meta.total || 0)}{" "}
                    records
                  </span>
                  <button
                    className={outline}
                    disabled={
                      memberPage >= (detailPage?.meta.total_pages || 1) ||
                      detailFetching
                    }
                    onClick={() => setMemberPage((p) => p + 1)}
                  >
                    Next
                  </button>
                </div>
              </>
            )
          )}
        </DialogContent>
      </Dialog>
      <Dialog
        open={enrollOpen}
        onOpenChange={(open) => {
          if (!enroll.isPending) setEnrollOpen(open);
        }}
      >
        <DialogContent className='rounded-2xl'>
          <DialogHeader>
            <DialogTitle>Add Program Mentees</DialogTitle>
            <DialogDescription>
              Enroll up to 100 active Mentee accounts. Rejoining preserves
              existing program progress and history.
            </DialogDescription>
          </DialogHeader>
          {errorBox}
          <ProgramPicker
            kind='mentees'
            activeOnly
            multiple
            label='Enrollment mentees'
            selected={people}
            onChange={setPeople}
          />
          <div className='flex justify-end gap-3'>
            <button
              className={outline}
              disabled={enroll.isPending}
              onClick={() => setEnrollOpen(false)}
            >
              Cancel
            </button>
            <button
              className={primary}
              disabled={!people.length || enroll.isPending}
              onClick={() => enroll.mutate()}
            >
              {enroll.isPending ? "Enrolling…" : "Enroll Selected"}
            </button>
          </div>
        </DialogContent>
      </Dialog>
      <Dialog
        open={memberChange !== null}
        onOpenChange={(open) => {
          if (!open && !memberAction.isPending) setMemberChange(null);
        }}
      >
        <DialogContent className='rounded-2xl'>
          <DialogHeader>
            <DialogTitle>
              {memberChange?.withdraw
                ? "Withdraw Enrollment"
                : "Update Enrollment Progress"}
            </DialogTitle>
            <DialogDescription>
              {memberChange?.withdraw
                ? `Withdraw ${memberChange.member.name}? Saved progress, completion and session history are retained.`
                : `Record program progress for ${memberChange?.member.name}. This is separate from the mentee’s overall learning goals.`}
            </DialogDescription>
          </DialogHeader>
          {errorBox}
          {memberChange && !memberChange.withdraw && (
            <Field label='Progress (%)'>
              <input
                className={input}
                type='number'
                min={0}
                max={100}
                step={1}
                aria-label='Enrollment progress'
                value={progress}
                onChange={(e) => setProgress(Number(e.target.value))}
              />
            </Field>
          )}
          <div className='flex justify-end gap-3'>
            <button
              className={outline}
              disabled={memberAction.isPending}
              onClick={() => setMemberChange(null)}
            >
              Cancel
            </button>
            <button
              className={primary}
              disabled={
                memberAction.isPending ||
                (!memberChange?.withdraw &&
                  (!Number.isInteger(progress) ||
                    progress < 0 ||
                    progress > 100))
              }
              onClick={() => memberAction.mutate()}
            >
              {memberAction.isPending ? "Saving…" : "Confirm Enrollment Change"}
            </button>
          </div>
        </DialogContent>
      </Dialog>
      <Dialog
        open={statusChange !== null}
        onOpenChange={(open) => {
          if (!open && !status.isPending) setStatusChange(null);
        }}
      >
        <DialogContent className='rounded-2xl'>
          <DialogHeader>
            <DialogTitle>Change Program Status</DialogTitle>
            <DialogDescription>
              Mark {statusChange?.programs.length} program(s) as{" "}
              {statusChange?.status}? Membership, progress and session records
              are retained. Archived programs cannot accept new enrollments or
              progress updates.
            </DialogDescription>
          </DialogHeader>
          {errorBox}
          <div className='flex justify-end gap-3'>
            <button
              className={outline}
              disabled={status.isPending}
              onClick={() => setStatusChange(null)}
            >
              Cancel
            </button>
            <button
              className={primary}
              disabled={status.isPending}
              onClick={() => status.mutate()}
            >
              {status.isPending ? "Updating…" : "Confirm Status"}
            </button>
          </div>
        </DialogContent>
      </Dialog>
      <Dialog
        open={importOpen}
        onOpenChange={(open) => {
          if (!importer.isPending) setImportOpen(open);
        }}
      >
        <DialogContent className='max-h-[90dvh] max-w-3xl overflow-y-auto rounded-2xl'>
          <DialogHeader>
            <DialogTitle>Import Programs</DialogTitle>
            <DialogDescription>
              Use the UTF-8 CSV template, up to 100 programs and 256 KB.
              Categories must already exist. Preview before committing; no
              memberships or accounts are created.
            </DialogDescription>
          </DialogHeader>
          {errorBox}
          <button
            className={`${outline} justify-self-start`}
            disabled={template.isPending}
            onClick={() => template.mutate()}
          >
            <Download size={16} />
            Download Template
          </button>
          <p className='text-xs text-slate-500'>
            Columns: title, description, category, status, starts_on, ends_on,
            icon. Dates use YYYY-MM-DD. Empty status becomes Draft. Duplicate
            titles are rejected during import.
          </p>
          <input
            className={input}
            type='file'
            accept='.csv,text/csv'
            aria-label='Program CSV file'
            disabled={importer.isPending}
            onChange={(e) => {
              setFile(e.target.files?.[0] || null);
              setPreview(null);
              setError("");
            }}
          />
          {preview && (
            <div>
              <p className='mb-2 text-sm font-bold'>
                {preview.ready} of {preview.total} rows ready
              </p>
              <div className='max-h-64 overflow-y-auto rounded-lg border border-violet-100'>
                {preview.rows.map((row) => (
                  <div
                    key={row.row}
                    className='border-b border-violet-100 p-3 text-xs'
                  >
                    <strong>
                      Row {row.row}: {row.title}
                    </strong>
                    <p>{row.category || "Uncategorized"}</p>
                    {row.errors.length ? (
                      <p className='text-red-600'>{row.errors.join("; ")}</p>
                    ) : (
                      <p className='text-green-700'>Ready</p>
                    )}
                  </div>
                ))}
              </div>
            </div>
          )}
          <div className='flex justify-end gap-3'>
            <button
              className={outline}
              disabled={!file || importer.isPending}
              onClick={() => {
                setError("");
                importer.mutate(false);
              }}
            >
              Preview Import
            </button>
            <button
              className={primary}
              disabled={!file || !preview?.valid || importer.isPending}
              onClick={() => importer.mutate(true)}
            >
              {importer.isPending ? "Processing…" : "Import Validated Programs"}
            </button>
          </div>
        </DialogContent>
      </Dialog>
      {data && (
        <DashboardOperations
          ref={operations}
          filter={{ period: "30" }}
          manage={manage}
          schedule={manage && platform.matching_enabled}
          onChanged={refresh}
        />
      )}
    </AdminWorkspace>
  );
}
