import { MailtrapIntegrationPanel } from "@/components/admin/mailtrap-integration-panel";
import { PageLoader } from "@/components/loaders/PageLoader";
import { DashboardSkeleton } from "@/components/loaders/DashboardSkeleton";
import { useDeferredValue, useEffect, useState } from "react";
import { Link, Navigate } from "react-router-dom";
import { useQuery, useQueryClient } from "@tanstack/react-query";
import {
  AlertTriangle,
  ArrowRight,
  BarChart3,
  CheckCircle2,
  ChevronRight,
  Cloud,
  Code2,
  CreditCard,
  ExternalLink,
  FileText,
  History,
  KeyRound,
  Layers,
  LayoutGrid,
  MessageCircle,
  MoreHorizontal,
  PauseCircle,
  Play,
  Plug,
  Plus,
  Puzzle,
  RefreshCw,
  Settings,
  Triangle,
  Video,
  Waypoints,
  Home,
} from "lucide-react";
import { toast } from "sonner";
import { AdminWorkspace } from "@/components/layout/admin-workspace";
import {
  goalInput,
  goalLabel,
  goalOutline,
  goalPanel,
  goalPrimary,
} from "@/components/admin/goal-ui";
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
import { operationError } from "@/components/admin/dashboard-operations";
import { useAuth } from "@/lib/auth-context";
import { hasRole, isPlatformAdmin } from "@/lib/utils";
import { usePlatform } from "@/lib/platform-context";
import {
  testMailtrapIntegration,
  checkIntegration,
  disconnectIntegration,
  registerIntegration,
  getIntegrationLogs,
  getIntegrations,
  integrationStatus,
  saveIntegration,
  type Integration,
  type IntegrationLog,
  type IntegrationStatus,
} from "@/lib/admin-integrations-api";
const categories = [
  { key: "all", label: "All Integrations", Icon: LayoutGrid },
  { key: "payments", label: "Payments", Icon: CreditCard },
  { key: "communication", label: "Communication", Icon: MessageCircle },
  { key: "storage", label: "Storage", Icon: Cloud },
  { key: "analytics", label: "Analytics", Icon: BarChart3 },
  { key: "productivity", label: "Productivity", Icon: Layers },
  { key: "other", label: "Other", Icon: MoreHorizontal },
];
const statusInfo: Record<IntegrationStatus, { label: string; tone: string }> = {
  active: { label: "Active", tone: "bg-green-100 text-green-800" },
  paused: { label: "Paused", tone: "bg-amber-100 text-amber-800" },
  attention: { label: "Needs Attention", tone: "bg-amber-100 text-amber-800" },
  available: { label: "Available", tone: "bg-violet-100 text-violet-800" },
};
function Brand({ item }: { item: Integration }) {
  const icons: Record<string, typeof Plug> = {
    mailtrap: MessageCircle,
    pesapal: CreditCard,
    sendgrid: LayoutGrid,
    sms_uganda: MessageCircle,
    google_analytics: BarChart3,
    google_drive: Triangle,
    youtube: Play,
    openai: Waypoints,
    zoom: Video,
    mtn_momo: CreditCard,
    microsoft365: Layers,
    slack: Puzzle,
    sentry: Triangle,
  };
  const Icon = icons[item.key] ?? Plug;
  const tones: Record<string, string> = {
    mailtrap: "bg-violet-100 text-violet-700",
    pesapal: "text-blue-700",
    sendgrid: "text-sky-500",
    sms_uganda: "text-blue-600",
    google_analytics: "text-amber-500",
    google_drive: "text-green-600",
    youtube: "bg-red-600 text-white",
    openai: "text-slate-950",
    zoom: "bg-blue-600 text-white",
    mtn_momo: "bg-yellow-400 text-slate-900",
    microsoft365: "text-red-600",
    slack: "text-fuchsia-700",
    sentry: "text-violet-950",
  };
  return (
    <span
      className={`grid size-11 shrink-0 place-items-center rounded-xl ${tones[item.key]??"bg-violet-100 text-violet-700"}`}
    >
      <Icon size={34} strokeWidth={2.4} />
    </span>
  );
}
function Status({ value }: { value: IntegrationStatus }) {
  return (
    <span
      className={`inline-flex items-center gap-1 whitespace-nowrap rounded-full px-2 py-1 text-[10px] font-bold ${statusInfo[value].tone}`}
    >
      {value === "active" ? (
        <CheckCircle2 size={12} />
      ) : value === "paused" ? (
        <PauseCircle size={12} />
      ) : value === "attention" ? (
        <AlertTriangle size={12} />
      ) : null}
      {statusInfo[value].label}
    </span>
  );
}
export default function AdminIntegrations() {
  const { user, isLoading } = useAuth();
  const platform = usePlatform();
  const client = useQueryClient();
  const [search, setSearch] = useState("");
  const q = useDeferredValue(search);
  const [category, setCategory] = useState("all");
  const [editor, setEditor] = useState<Integration | null>(null);
  const [registerOpen,setRegisterOpen]=useState(false);
  const [definition,setDefinition]=useState({provider_key:'',name:'',category:'other',label:'',description:'',docs_url:'',fieldText:''});
  const [credentials, setCredentials] = useState<Record<string, string>>({});
  const [environment, setEnvironment] = useState("live");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");
  const [panel, setPanel] = useState<"add" | "keys" | "docs" | "logs" | null>(
    null,
  );
  const [logPage, setLogPage] = useState(1);
  const [logProvider, setLogProvider] = useState("");
  const [logOutcome, setLogOutcome] = useState("");
  const [confirm, setConfirm] = useState<Integration | null>(null);
  const allowed = !!user?.access_token && isPlatformAdmin(user);
  const query = useQuery({
    queryKey: ["admin-integrations", user?.id, q, category],
    queryFn: () => getIntegrations(q, category),
    enabled: allowed,
    refetchInterval: 60000,
  });
  const catalog = useQuery({
    queryKey: ["admin-integration-catalog", user?.id],
    queryFn: () => getIntegrations("", "all"),
    enabled: allowed,
  });
  const editorKey = editor?.key;
  useEffect(() => {
    if (editorKey === "mailtrap") {
      const latest = catalog.data?.items.find(
        (item) => item.key === "mailtrap",
      );
      if (latest) setEditor(latest);
    }
  }, [catalog.data, editorKey]);
  const logs = useQuery({
    queryKey: [
      "admin-integration-logs",
      user?.id,
      logPage,
      logProvider,
      logOutcome,
    ],
    queryFn: () => getIntegrationLogs(logPage, logProvider, logOutcome),
    enabled: allowed && panel === "logs",
  });
  const refresh = async () => {
    await Promise.all([
      client.invalidateQueries({ queryKey: ["admin-integrations"] }),
      client.invalidateQueries({ queryKey: ["admin-integration-catalog"] }),
      client.invalidateQueries({ queryKey: ["admin-integration-logs"] }),
    ]);
  };
  const open = (item: Integration) => {
    if(item.can_manage===false&&item.category==='payments'){toast.error('Payment-provider configuration requires a adult administrator with Finance Gateway permission.');return;}
    setEditor(item);
    setCredentials({});
    setEnvironment(item.environment);
    setError("");
    setPanel(null);
  };
  const run = async (action: () => Promise<Integration>, success?: string) => {
    setBusy(true);
    setError("");
    try {
      const item = await action();
      if (editor?.key === item.key) setEditor(item);
      await refresh();
      if (success) toast.success(success);
      return item;
    } catch (e) {
      setError(operationError(e));
      toast.error(operationError(e));
      await refresh();
    } finally {
      setBusy(false);
    }
  };
  const check = (item: Integration) =>
    run(async () => {
      const result = await checkIntegration(item);
      if (result.status === "active")
        toast.success(result.last_message ?? "Provider access verified");
      else toast.warning(result.last_message ?? "Connection needs attention");
      return result;
    });
  const date = (value: string) =>
    new Date(value).toLocaleString(platform.language, {
      timeZone: platform.timezone,
      month: "short",
      day: "numeric",
      hour: "numeric",
      minute: "2-digit",
    });
  if (isLoading) return <PageLoader label='Loading integrations…' />;
  if (!user) return <Navigate to='/login' replace />;
  if (!allowed)
    return (
      <main className='p-12 text-center'>
        <h1 className='text-2xl font-bold'>Administrator access required</h1>
        <Link to='/'>Return home</Link>
      </main>
    );
  const data = query.data;
  const manage = !!data?.capabilities.manage;
  const all = catalog.data?.items ?? [];
  const connected = data?.items.filter((i) => i.status !== "available") ?? [];
  const available = data?.items.filter((i) => i.status === "available") ?? [];
  const history = (items: IntegrationLog[]) =>
    items.length ? (
      <ol className='space-y-0'>
        {items.map((log) => (
          <li
            key={log.id}
            className='flex items-start gap-3 border-b border-violet-100 py-3 last:border-0'
          >
            <span
              className={`mt-0.5 grid size-6 shrink-0 place-items-center rounded-full ${log.outcome === "success" ? "bg-green-100 text-green-700" : log.outcome === "error" ? "bg-red-100 text-red-600" : "bg-amber-100 text-amber-700"}`}
            >
              {log.outcome === "success" ? (
                <CheckCircle2 size={17} />
              ) : (
                <AlertTriangle size={17} />
              )}
            </span>
            <div className='min-w-0 flex-1'>
              <strong className='text-xs'>
                {all.find((p) => p.key === log.provider_key)?.name ??
                  goalLabel(log.provider_key)}
              </strong>
              <p className='text-xs'>{log.message}</p>
              {panel === "logs" && (
                <small className='text-[10px] text-slate-500'>
                  {log.actor_name} · {goalLabel(log.action)}
                  {log.http_status && ` · HTTP ${log.http_status}`}
                </small>
              )}
            </div>
            <time className='shrink-0 text-right text-[10px]'>
              {date(log.created_at)}
            </time>
          </li>
        ))}
      </ol>
    ) : (
      <p className='py-8 text-center text-sm text-slate-500'>
        No integration activity recorded.
      </p>
    );
  const card = (item: Integration, compact = false) => (
    <article
      key={item.key}
      className={`${goalPanel} flex min-w-0 flex-col p-3`}
    >
      <header className='flex items-start gap-2'>
        <Brand item={item} />
        <div className='min-w-0 flex-1'>
          <h3 className='text-base font-extrabold leading-tight tracking-tight'>
            {item.name}
          </h3>
          <span className='text-xs text-violet-800'>{item.label}</span>
        </div>
        {!compact && <Status value={item.status} />}
      </header>
      <p className='mb-2 mt-3 min-h-10 text-xs leading-relaxed'>
        {item.description}
      </p>
      {!compact && (
        <p className='mb-2 text-[10px]'>
          Last checked:{" "}
          {item.last_checked_at ? date(item.last_checked_at) : "Not checked"}
          {item.environment === "sandbox" && " · Sandbox"}
        </p>
      )}
      <footer className='mt-auto flex items-center gap-3'>
        {compact ? (
          <button
            className={`${goalPrimary} mx-auto min-w-28`}
            disabled={!manage || busy}
            onClick={() => open(item)}
          >
            {item.key === "mailtrap" ? "Set Up Mailtrap" : "Connect"}
          </button>
        ) : (
          <>
            <button
              className={`${goalOutline} flex-1`}
              onClick={() => open(item)}
            >
              <Settings size={15} />
              Manage
            </button>
            <DropdownMenu>
              <DropdownMenuTrigger asChild>
                <button
                  className={goalOutline}
                  aria-label={`More actions for ${item.name}`}
                >
                  <MoreHorizontal size={18} />
                </button>
              </DropdownMenuTrigger>
              <DropdownMenuContent align='end'>
                <DropdownMenuItem
                  disabled={!manage || busy || item.status === "paused"}
                  onClick={() => check(item)}
                >
                  Check Connection
                </DropdownMenuItem>
                <DropdownMenuItem
                  disabled={!manage || busy}
                  onClick={() =>
                    run(
                      () =>
                        integrationStatus(
                          item,
                          item.status === "paused" ? "resume" : "pause",
                        ),
                      item.status === "paused"
                        ? "Integration resumed; check the connection"
                        : "Integration paused",
                    )
                  }
                >
                  {item.status === "paused" ? "Resume" : "Pause"}
                </DropdownMenuItem>
                <DropdownMenuItem
                  onClick={() => {
                    setLogProvider(item.key);
                    setLogPage(1);
                    setPanel("logs");
                  }}
                >
                  View Logs
                </DropdownMenuItem>
                <DropdownMenuItem
                  disabled={!manage || busy}
                  className='text-red-600'
                  onClick={() => {
                    setError("");
                    setConfirm(item);
                  }}
                >
                  {item.key === "mailtrap" ? "Disable Sending" : "Disconnect"}
                </DropdownMenuItem>
              </DropdownMenuContent>
            </DropdownMenu>
          </>
        )}
      </footer>
    </article>
  );
  return (
    <AdminWorkspace
      active='integrations'
      search={search}
      onSearch={setSearch}
      searchPlaceholder='Search programs, users, integrations or settings…'
    >
      <div className='space-y-4 text-[#100b35]'>
        <nav
          aria-label='Breadcrumb'
          className='flex items-center gap-2 text-xs font-bold'
        >
          <Link to='/admin' aria-label='Dashboard'>
            <Home size={18} />
          </Link>
          <ChevronRight size={14} />
          <span>{hasRole(user, "super_admin") ? "Super Admin" : "Admin"}</span>
          <ChevronRight size={14} />
          <span>Integrations</span>
        </nav>
        <header className='flex flex-wrap items-center justify-between gap-3'>
          <div>
            <h1 className='flex items-center gap-3 text-3xl font-extrabold tracking-tight'>
              <Plug size={39} className='text-violet-700' />
              Integrations
            </h1>
            <p className='mt-1 text-sm'>
              Connect and manage third-party services to extend platform
              capabilities.
            </p>
          </div>
          <div className='flex flex-wrap gap-2'>
            <button
              className={goalOutline}
              onClick={() => {
                setLogProvider("");
                setLogPage(1);
                setPanel("logs");
              }}
            >
              <FileText size={18} />
              Integration Logs
            </button>
            <button className={goalOutline} onClick={() => setPanel("keys")}>
              <KeyRound size={18} />
              API Keys
            </button>
            <button className={goalOutline} onClick={() => setPanel("docs")}>
              <Code2 size={18} />
              Developer Docs
            </button>
            <button
              className={goalPrimary}
              disabled={!manage || busy}
              onClick={() => setPanel("add")}
            >
              <Plus size={20} />
              Add Integration
            </button>
            <button
              className={goalOutline}
              disabled={query.isFetching || busy}
              onClick={() => refresh()}
            >
              <RefreshCw size={17} />
              Refresh
            </button>
          </div>
        </header>
        <input
          className={`${goalInput} lg:hidden`}
          aria-label='Search integrations'
          placeholder='Search integrations…'
          value={search}
          onChange={(e) => setSearch(e.target.value)}
        />
        {query.isPending ? (
          <DashboardSkeleton variant='list' />
        ) : query.isError ? (
          <div className={`${goalPanel} p-8`} role='alert'>
            <p>{operationError(query.error)}</p>
            <button className={goalOutline} onClick={() => query.refetch()}>
              Retry
            </button>
          </div>
        ) : (
          data && (
            <>
              <div className='grid gap-3 sm:grid-cols-2 xl:grid-cols-5'>
                {[
                  {
                    key: "total",
                    label: "Total Integrations",
                    Icon: Plug,
                    tone: "bg-violet-100 text-violet-700",
                  },
                  {
                    key: "active",
                    label: "Active",
                    Icon: CheckCircle2,
                    tone: "bg-green-100 text-green-700",
                  },
                  {
                    key: "paused",
                    label: "Paused",
                    Icon: PauseCircle,
                    tone: "bg-amber-50 text-amber-500",
                  },
                  {
                    key: "attention",
                    label: "Needs Attention",
                    Icon: AlertTriangle,
                    tone: "bg-amber-50 text-amber-500",
                  },
                  {
                    key: "available",
                    label: "Available",
                    Icon: LayoutGrid,
                    tone: "bg-violet-100 text-violet-700",
                  },
                ].map((m) => (
                  <section
                    key={m.key}
                    className={`${goalPanel} flex items-center gap-3 p-3`}
                  >
                    <span
                      className={`grid size-12 shrink-0 place-items-center rounded-full ${m.tone}`}
                    >
                      <m.Icon size={32} />
                    </span>
                    <div>
                      <strong className='text-3xl font-extrabold'>
                        {data.stats[m.key as keyof typeof data.stats]}
                      </strong>
                      <p className='text-xs font-semibold'>{m.label}</p>
                    </div>
                  </section>
                ))}
              </div>
              <nav
                aria-label='Integration categories'
                className={`${goalPanel} flex overflow-x-auto p-1`}
              >
                {categories.map((c) => (
                  <button
                    key={c.key}
                    aria-current={category === c.key ? "page" : undefined}
                    className={`flex flex-1 items-center justify-center gap-2 whitespace-nowrap rounded-lg px-4 py-3 text-xs font-bold ${category === c.key ? "bg-gradient-to-b from-violet-600 to-violet-800 text-white" : "hover:bg-violet-50"}`}
                    onClick={() => setCategory(c.key)}
                  >
                    <c.Icon size={19} />
                    {c.label} (
                    {c.key === "all"
                      ? data.stats.total
                      : (data.categories.find((v) => v.key === c.key)?.count ??
                        0)}
                    )
                  </button>
                ))}
              </nav>
              <section className={`${goalPanel} p-3`}>
                <header className='mb-3 flex items-center justify-between gap-3'>
                  <h2 className='flex items-center gap-2 text-lg font-extrabold'>
                    <Plug className='text-violet-700' />
                    Connected Integrations
                  </h2>
                  <span className='text-xs font-bold text-violet-700'>
                    Active ({data.stats.active})
                  </span>
                </header>
                <div className='grid gap-3 md:grid-cols-2 2xl:grid-cols-4 xl:grid-cols-3'>
                  {connected.map((item) => card(item))}
                </div>
                {!connected.length && (
                  <p className='p-8 text-center text-sm text-slate-500'>
                    No connected integrations match these filters. Choose an
                    available provider to get started.
                  </p>
                )}
              </section>
              <div className='grid gap-3 xl:grid-cols-2'>
                <section className={`${goalPanel} p-3`}>
                  <h2 className='mb-3 flex items-center gap-2 text-lg font-extrabold'>
                    <Puzzle className='text-violet-700' />
                    Available Integrations
                  </h2>
                  <div className='grid gap-3 sm:grid-cols-2'>
                    {available.map((item) => card(item, true))}
                  </div>
                  {!available.length && (
                    <p className='py-8 text-center text-sm text-slate-500'>
                      No available integrations match these filters.
                    </p>
                  )}
                </section>
                <section className={`${goalPanel} self-start p-4`}>
                  <header className='mb-2 flex items-center justify-between'>
                    <h2 className='flex items-center gap-2 text-lg font-extrabold'>
                      <History className='text-violet-700' />
                      Integration Activity
                    </h2>
                    <button
                      className='flex items-center gap-1 text-xs font-bold text-violet-700'
                      onClick={() => {
                        setLogProvider("");
                        setLogPage(1);
                        setPanel("logs");
                      }}
                    >
                      View All <ArrowRight size={16} />
                    </button>
                  </header>
                  {history(data.activity)}
                </section>
              </div>
              <p className='text-[11px] text-slate-500'>
                Mailtrap controls actual platform email delivery. Other provider
                cards configure credentials and verify API access; a successful
                check does not enable a payment, meeting or other business
                workflow by itself. Active means the latest connection check
                succeeded. OAuth access tokens need replacement when they
                expire.
              </p>
            </>
          )
        )}
        <Dialog
          open={!!editor}
          onOpenChange={(value) => {
            if (!value && !busy) {
              setEditor(null);
              setCredentials({});
            }
          }}
        >
          <DialogContent className='max-h-[90vh] overflow-y-auto'>
            <DialogHeader>
              <DialogTitle>{editor?.name} Integration</DialogTitle>
              <DialogDescription>
                {editor?.key === "mailtrap"
                  ? "Check SMTP, monitor delivery and control sending. Super Admins can update encrypted SMTP settings here."
                  : "Save credentials, then check provider access. Existing credentials stay private; leave a field blank to retain its saved value."}
              </DialogDescription>
            </DialogHeader>
            {editor?.key === "mailtrap" ? (
              <MailtrapIntegrationPanel
                item={editor}
                manage={manage}
                busy={busy}
                superAdmin={hasRole(user, "super_admin")}
                error={error}
                onSave={async values=>!!(await run(async()=>{const result=await saveIntegration(editor,values,environment);return result},"Encrypted SMTP settings saved"))}
                onCheck={() => check(editor)}
                onStatus={() =>
                  run(
                    () =>
                      integrationStatus(
                        editor,
                        editor.runtime?.paused ? "resume" : "pause",
                      ),
                    editor.runtime?.paused
                      ? "Mailtrap sending resumed"
                      : "Mailtrap sending paused",
                  )
                }
                onTest={() =>
                  run(async () => {
                    const result = await testMailtrapIntegration();
                    toast.success(result.detail);
                    return (
                      (await getIntegrations("Mailtrap", "all")).items.find(
                        (i) => i.key === "mailtrap",
                      ) ?? editor
                    );
                  })
                }
                onLogs={() => {
                  setEditor(null);
                  setLogProvider("mailtrap");
                  setLogPage(1);
                  setPanel("logs");
                }}
              />
            ) : (
              editor && (
                <form
                  className='space-y-4'
                  onSubmit={(e) => {
                    e.preventDefault();
                    run(async () => {
                      const result = await saveIntegration(
                        editor,
                        credentials,
                        environment,
                      );
                      setCredentials({});
                      return result;
                    }, "Credentials saved; check the connection");
                  }}
                >
                  <div className='flex items-center justify-between'>
                    <Status value={editor.status} />
                    <a
                      className='flex items-center gap-1 text-xs font-bold text-violet-700'
                      href={editor.docs_url}
                      target='_blank'
                      rel='noreferrer'
                    >
                      Provider Docs <ExternalLink size={14} />
                    </a>
                  </div>
                  {(editor.environments?.includes("sandbox") ?? ["pesapal", "sms_uganda", "mtn_momo"].includes(editor.key)) && (
                    <label className='block text-sm font-semibold'>
                      Environment
                      <select
                        disabled={!manage || busy}
                        className={goalInput}
                        value={environment}
                        onChange={(e) => setEnvironment(e.target.value)}
                      >
                        <option value='live'>Live</option>
                        <option value='sandbox'>Sandbox</option>
                      </select>
                    </label>
                  )}
                  {editor.key === "sms_uganda" && (
                    <p className='text-xs text-slate-500'>
                      SMS Uganda uses an Africa’s Talking account and API key.
                    </p>
                  )}
                  {editor.fields.map((field) => (
                    <label
                      key={field.key}
                      className='block text-sm font-semibold'
                    >
                      {field.label}
                      {editor.credential_fields.includes(field.key) && (
                        <span className='ml-2 text-xs font-normal text-green-700'>
                          Saved
                        </span>
                      )}
                      <input
                        type={field.secret ? "password" : "text"}
                        autoComplete='off'
                        disabled={!manage || busy}
                        required={field.required!==false&&!editor.credential_fields.includes(field.key)}
                        maxLength={8192}
                        className={goalInput}
                        value={credentials[field.key] ?? ""}
                        placeholder={
                          editor.credential_fields.includes(field.key)
                            ? "Saved · enter a value to replace"
                            : ""
                        }
                        onChange={(e) =>
                          setCredentials((v) => ({
                            ...v,
                            [field.key]: e.target.value,
                          }))
                        }
                      />
                    </label>
                  ))}
                  {editor.fields.some((f) => f.key === "access_token") && (
                    <p className='text-xs text-slate-500'>
                      Use an unexpired provider-issued OAuth access token with
                      the read permissions listed in Provider Docs.
                    </p>
                  )}
                  {editor.last_message && (
                    <p className='rounded-lg bg-violet-50 p-3 text-xs'>
                      {editor.custom&&<p className="rounded-lg bg-amber-50 p-3 text-xs text-amber-900">Configuration can be stored securely. This provider needs an installed connector before connection checks or automated workflows are available.</p>}
                    {editor.last_message}
                      {editor.last_checked_at &&
                        ` · ${date(editor.last_checked_at)}`}
                    </p>
                  )}
                  {error && (
                    <p role='alert' className='text-sm text-red-700'>
                      {error}
                    </p>
                  )}
                  <footer className='flex flex-wrap justify-end gap-2'>
                    <button
                      type='button'
                      className={goalOutline}
                      disabled={
                        editor.custom || busy ||
                        !manage ||
                        editor.status === "available" ||
                        editor.status === "paused" ||
                        Object.values(credentials).some(Boolean) ||
                        environment !== editor.environment
                      }
                      onClick={() => check(editor)}
                    >
                      <RefreshCw size={15} />
                      Check Connection
                    </button>
                    <button className={goalPrimary} disabled={busy || !manage}>
                      {busy ? "Working…" : "Save Credentials"}
                    </button>
                  </footer>
                </form>
              )
            )}
          </DialogContent>
        </Dialog>
        <Dialog
          open={panel !== null}
          onOpenChange={(value) => {
            if (!value) setPanel(null);
          }}
        >
          <DialogContent className='max-h-[90vh] max-w-4xl overflow-y-auto'>
            <DialogHeader>
              <DialogTitle>
                {panel === "logs"
                  ? "Integration Logs"
                  : panel === "keys"
                    ? "API Keys & Credentials"
                    : panel === "docs"
                      ? "Developer Documentation"
                      : "Add Integration"}
              </DialogTitle>
              <DialogDescription>
                {panel === "keys"
                  ? "Provider credentials are encrypted and never returned to the browser. Choose Manage to replace credentials."
                  : panel === "docs"
                    ? "Provider documentation and the connection checks used by NishioHub."
                    : panel === "logs"
                      ? "Recorded configuration changes and connection checks."
                      : "Choose an available provider to configure."}
              </DialogDescription>
            </DialogHeader>
            {catalog.isPending && panel !== "logs" ? (
              <PageLoader label='Loading providers…' />
            ) : catalog.isError ? (
              <div role='alert'>
                <p>{operationError(catalog.error)}</p>
                <button
                  className={goalOutline}
                  onClick={() => catalog.refetch()}
                >
                  Retry
                </button>
              </div>
            ) : panel === "logs" ? (
              <>
                <div className='grid gap-3 sm:grid-cols-2'>
                  <select
                    aria-label='Log provider'
                    className={goalInput}
                    value={logProvider}
                    onChange={(e) => {
                      setLogProvider(e.target.value);
                      setLogPage(1);
                    }}
                  >
                    <option value=''>All Providers</option>
                    {all.map((i) => (
                      <option key={i.key} value={i.key}>
                        {i.name}
                      </option>
                    ))}
                  </select>
                  <select
                    aria-label='Log outcome'
                    className={goalInput}
                    value={logOutcome}
                    onChange={(e) => {
                      setLogOutcome(e.target.value);
                      setLogPage(1);
                    }}
                  >
                    <option value=''>All Outcomes</option>
                    {["success", "warning", "error"].map((v) => (
                      <option key={v} value={v}>
                        {goalLabel(v)}
                      </option>
                    ))}
                  </select>
                </div>
                {logs.isPending ? (
                  <PageLoader label='Loading logs…' />
                ) : logs.isError ? (
                  <div role='alert'>
                    <p>{operationError(logs.error)}</p>
                    <button
                      className={goalOutline}
                      onClick={() => logs.refetch()}
                    >
                      Retry
                    </button>
                  </div>
                ) : (
                  history(logs.data.items)
                )}
                <footer className='flex items-center justify-end gap-3 text-xs'>
                  <button
                    className={goalOutline}
                    disabled={logPage <= 1}
                    onClick={() => setLogPage(logPage - 1)}
                  >
                    Previous
                  </button>
                  Page {logPage}
                  <button
                    className={goalOutline}
                    disabled={logPage >= (logs.data?.meta.total_pages ?? 0)}
                    onClick={() => setLogPage(logPage + 1)}
                  >
                    Next
                  </button>
                </footer>
              </>
            ) : (
              <div className='grid gap-3 sm:grid-cols-2'>
                {panel==="add"&&data?.capabilities.register&&<button className={`${goalOutline} sm:col-span-2`} onClick={()=>{setError('');setPanel(null);setRegisterOpen(true)}}><Plus size={17}/>Register a Custom Integration</button>}
                {all
                  .filter((i) => panel !== "add" || i.status === "available")
                  .map((i) => (
                    <article
                      key={i.key}
                      className='flex items-start gap-3 rounded-xl border border-violet-100 p-3'
                    >
                      <Brand item={i} />
                      <div className='min-w-0 flex-1'>
                        <h3 className='font-bold'>{i.name}</h3>
                        {panel === "keys" ? (
                          <p className='my-2 text-xs'>
                            {i.management_mode === "server"
                              ? "Credentials managed on the server"
                              : i.credential_fields.length
                                ? `${i.credential_fields.length} credential fields saved`
                                : "No saved credentials"}
                          </p>
                        ) : (
                          <p className='my-2 text-xs'>{i.description}</p>
                        )}
                        {panel === "docs" ? (
                          <a
                            className={goalOutline}
                            href={i.docs_url}
                            target='_blank'
                            rel='noreferrer'
                          >
                            Open Documentation <ExternalLink size={14} />
                          </a>
                        ) : (
                          <button
                            className={goalOutline}
                            disabled={panel === "add" && !manage}
                            onClick={() => open(i)}
                          >
                            {panel === "add" ? "Configure" : "Manage"}
                          </button>
                        )}
                      </div>
                    </article>
                  ))}
              </div>
            )}
          </DialogContent>
        </Dialog>
        <Dialog open={registerOpen} onOpenChange={open=>{if(!busy)setRegisterOpen(open)}}><DialogContent className="max-h-[90vh] overflow-y-auto"><DialogHeader><DialogTitle>Register Integration</DialogTitle><DialogDescription>Add a service to your catalog. Custom services store encrypted configuration; an installed connector is required for API checks and automated workflows.</DialogDescription></DialogHeader><form className="space-y-3" onSubmit={event=>{event.preventDefault();run(async()=>{const fields=definition.fieldText.split('\n').map(line=>line.trim()).filter(Boolean).map(line=>{const [key,...label]=line.split('|');return {key:key.trim(),label:label.join('|').trim()||key.trim(),secret:true,required:true}});const registered=await registerIntegration({...definition,fields});await refresh();setRegisterOpen(false);setDefinition({provider_key:'',name:'',category:'other',label:'',description:'',docs_url:'',fieldText:''});return registered},"Integration registered")}}>{[{key:'provider_key',label:'Unique key (lowercase letters, numbers and underscores)'},{key:'name',label:'Service name'},{key:'label',label:'Short label'},{key:'description',label:'Description'},{key:'docs_url',label:'HTTPS documentation URL (optional)'}].map(field=><label className="block text-xs font-bold" key={field.key}>{field.label}<input className={goalInput} required={field.key!=='docs_url'} maxLength={field.key==='description'?1000:field.key==='docs_url'?2048:100} value={definition[field.key as keyof typeof definition]} onChange={event=>setDefinition(previous=>({...previous,[field.key]:event.target.value}))}/></label>)}<label className="block text-xs font-bold">Category<select className={goalInput} value={definition.category} onChange={event=>setDefinition(previous=>({...previous,category:event.target.value}))}>{['payments','communication','storage','analytics','productivity','other'].map(value=><option key={value}>{value}</option>)}</select></label><label className="block text-xs font-bold">Credential fields (one key | label per line)<textarea className={`${goalInput} min-h-24`} placeholder={'api_key | API Key'} value={definition.fieldText} onChange={event=>setDefinition(previous=>({...previous,fieldText:event.target.value}))}/></label>{error&&<p role="alert" className="text-sm text-red-700">{error}</p>}<button className={goalPrimary} disabled={busy}>{busy?'Registering…':'Register Integration'}</button></form></DialogContent></Dialog>
        <Dialog
          open={!!confirm}
          onOpenChange={(v) => {
            if (!v && !busy) setConfirm(null);
          }}
        >
          <DialogContent>
            <DialogHeader>
              <DialogTitle>
                {confirm?.key === "mailtrap"
                  ? "Disable Sending with"
                  : "Disconnect"}{" "}
                {confirm?.name}?
              </DialogTitle>
              <DialogDescription>
                {confirm?.key === "mailtrap"
                  ? "Pause platform email delivery. Queued emails remain pending and server credentials are unchanged. Resume sending in the Mailtrap panel when ready."
                  : "Remove the credentials saved in NishioHub. Revoke the credentials in the provider’s account settings if they should no longer be usable elsewhere."}
              </DialogDescription>
            </DialogHeader>
            {error && (
              <p role='alert' className='text-sm text-red-700'>
                {error}
              </p>
            )}
            <footer className='flex justify-end gap-2'>
              <button
                className={goalOutline}
                disabled={busy}
                onClick={() => setConfirm(null)}
              >
                Cancel
              </button>
              <button
                className={`${goalPrimary} !bg-red-600`}
                disabled={busy || !manage}
                onClick={() => {
                  if (confirm)
                    run(
                      async () => {
                        const item = await disconnectIntegration(confirm);
                        setConfirm(null);
                        return item;
                      },
                      confirm?.key === "mailtrap"
                        ? "Mailtrap sending disabled"
                        : "Integration disconnected",
                    );
                }}
              >
                {confirm?.key === "mailtrap" ? "Disable Sending" : "Disconnect"}
              </button>
            </footer>
          </DialogContent>
        </Dialog>
      </div>
    </AdminWorkspace>
  );
}
