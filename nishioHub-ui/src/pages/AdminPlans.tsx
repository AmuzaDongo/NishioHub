import { useEffect, useRef, useState } from "react";
import { Link, Navigate, useSearchParams } from "react-router-dom";
import { useQuery, useQueryClient } from "@tanstack/react-query";
import {
  Building2,
  CalendarDays,
  Check,
  CheckCircle2,
  ChevronLeft,
  ChevronRight,
  Clock3,
  Copy,
  Crown,
  Eye,
  Layers,
  MoreHorizontal,
  Pencil,
  Plus,
  Search,
  Settings,
  ShieldBan,
  Sprout,
  Tag,
  Users,
  UserRound,
  Zap,
} from "lucide-react";
import { toast } from "sonner";
import { AdminWorkspace } from "@/components/layout/admin-workspace";
import { DashboardSkeleton } from "@/components/loaders/DashboardSkeleton";
import { ButtonLoader } from "@/components/loaders/ButtonLoader";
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
import { hasRole } from "@/lib/utils";
import { usePlatform } from "@/lib/platform-context";
import { operationError } from "@/components/admin/dashboard-operations";
import {
  annualSavings,
  featureLabel,
  pricingMoney,
} from "@/lib/pricing-display";
import {
  getPlanCatalog,
  saveManagedPlan,
  duplicatePlan,
  changePlanStatus,
  currentPrices,
  parsePrice,
  inputPrice,
  parsePlanBenefits,
  type ManagedPlan,
  type PlanGroup,
  type PlanStatus,
  type PlanChanges,
  type PriceVersion,
} from "@/lib/admin-plans-api";
import "./admin-plans.css";
const groups = [
  { key: "membership", label: "Membership Plans", Icon: UserRound },
  { key: "school", label: "School Plans", Icon: Building2 },
  { key: "organization", label: "Organization Plans", Icon: Users },
  { key: "program", label: "Program Pricing", Icon: Layers },
  { key: "event", label: "Event Pricing", Icon: CalendarDays },
] as const;
const panel = "rounded-xl border border-[#d7dfef] bg-white/80 shadow-sm";
const field =
  "h-10 w-full rounded-lg border border-[#bccae0] bg-white px-3 text-sm text-[#102346] outline-none focus:border-blue-600 focus:ring-2 focus:ring-blue-100 disabled:bg-slate-50";
const outline =
  "inline-flex min-h-9 items-center justify-center gap-2 rounded-lg border border-[#aebfde] bg-white px-4 py-2 text-xs font-bold text-[#13396f] hover:bg-blue-50 disabled:opacity-40";
const primary =
  "inline-flex min-h-10 items-center justify-center gap-2 rounded-lg bg-gradient-to-b from-blue-500 to-blue-700 px-5 py-2.5 text-sm font-bold text-white shadow-sm disabled:opacity-40";
const statusLabels: Record<PlanStatus, string> = {
  active: "Active",
  draft: "Draft",
  inactive: "Inactive",
};
function Status({ value }: { value: PlanStatus }) {
  return (
    <span
      className={`inline-flex rounded-full px-3 py-1 text-[10px] font-semibold ${value === "active" ? "bg-green-100 text-green-800" : value === "draft" ? "bg-amber-100 text-amber-800" : "bg-slate-200 text-slate-700"}`}
    >
      {statusLabels[value]}
    </span>
  );
}
interface FormPrice {
  key: string;
  id?: number;
  amount: string;
  currency: string;
  months: string;
  eligibility: string;
}
interface Editor {
  name: string;
  audience: string;
  subtitle: string;
  badge: string;
  tone: string;
  position: string;
  features: string;
  seatLimit: string;
  status: PlanStatus;
  prices: FormPrice[];
  sourceId: string;
  amount: string;
  currency: string;
  policy: string;
}
const blank = (): Editor => ({
  name: "",
  audience: "school",
  subtitle: "",
  badge: "",
  tone: "soft",
  position: "0",
  features: "",
  seatLimit: "",
  status: "draft",
  prices: [],
  sourceId: "",
  amount: "",
  currency: "UGX",
  policy: "",
});
const newPrice = (): FormPrice => ({
  key: crypto.randomUUID(),
  amount: "",
  currency: "UGX",
  months: "1",
  eligibility: "all",
});
function editorFor(row: ManagedPlan): Editor {
  return {
    name: row.name,
    audience: row.audience,
    subtitle: row.presentation?.subtitle || "",
    badge: row.presentation?.badge || "",
    tone: row.presentation?.tone || "soft",
    position: String(row.presentation?.position || 0),
    features: row.features.map((key) => featureLabel(row, key)).join("\n"),
    seatLimit: row.seat_limit ? String(row.seat_limit) : "",
    status: row.status,
    prices: currentPrices(row).map((price) => ({
      key: String(price.id),
      id: price.id,
      amount: inputPrice(price.amount, price.currency),
      currency: price.currency,
      months: String(price.months),
      eligibility: price.eligibility,
    })),
    sourceId: String(row.source_id || ""),
    amount:
      row.amount !== undefined
        ? inputPrice(row.amount, row.currency || "UGX")
        : "",
    currency: row.currency || "UGX",
    policy: row.policy || "",
  };
}
export default function AdminPlans() {
  const { user, isLoading } = useAuth();
  const platform = usePlatform();
  const client = useQueryClient();
  const [params, setParams] = useSearchParams();
  const group = (groups.find((item) => item.key === params.get("group"))?.key ||
    "membership") as PlanGroup;
  const offerings = group === "program" || group === "event";
  const allowed =
    !!user &&
    (hasRole(user, "super_admin") ||
      !!user.management_permissions?.includes("finance.read"));
  const [search, setSearch] = useState("");
  const [q, setQ] = useState("");
  const [status, setStatus] = useState("");
  const [months, setMonths] = useState("");
  const [page, setPage] = useState(1);
  const [size, setSize] = useState(5);
  const [checked, setChecked] = useState<number[]>([]);
  const [editorOpen, setEditorOpen] = useState(false);
  const [editing, setEditing] = useState<ManagedPlan>();
  const [form, setForm] = useState<Editor>(blank);
  const [busy, setBusy] = useState(false);
  const guard = useRef(false);
  const [error, setError] = useState("");
  const [confirm, setConfirm] = useState<{
    rows: ManagedPlan[];
    status: PlanStatus;
  } | null>(null);
  useEffect(() => {
    const timer = setTimeout(() => {
      setQ(search.trim());
      setPage(1);
    }, 250);
    return () => clearTimeout(timer);
  }, [search]);
  useEffect(() => {
    setChecked([]);
    setPage(1);
    setStatus("");
    setMonths("");
    setSearch("");
    setEditorOpen(false);
    setConfirm(null);
  }, [group]);
  useEffect(() => {
    setChecked([]);
  }, [q, status, months, page, size]);
  const query = useQuery({
    queryKey: [
      "admin-plan-catalog",
      group,
      q,
      status,
      months,
      page,
      size,
      user?.id,
    ],
    queryFn: () =>
      getPlanCatalog({
        group,
        q,
        status,
        months: offerings ? "" : months,
        page,
        per_page: size,
      }),
    enabled: allowed,
  });
  const data = query.data;
  const manage = !!data?.capabilities.manage;
  async function refresh() {
    await Promise.all([
      client.invalidateQueries({ queryKey: ["admin-plan-catalog"] }),
      client.invalidateQueries({ queryKey: ["admin-finance-plans"] }),
      client.invalidateQueries({ queryKey: ["billing-plans"] }),
    ]);
  }
  async function run(action: () => Promise<void>) {
    if (guard.current) return;
    guard.current = true;
    setBusy(true);
    setError("");
    try {
      await action();
    } catch (error) {
      const message = operationError(error);
      setError(message);
      toast.error(message);
      await refresh();
    } finally {
      guard.current = false;
      setBusy(false);
    }
  }
  function open(row?: ManagedPlan) {
    setEditing(row);
    setForm(row ? editorFor(row) : blank());
    setError("");
    setEditorOpen(true);
  }
  function changeGroup(value: PlanGroup) {
    setParams(value === "membership" ? {} : { group: value }, {
      replace: true,
    });
  }
  function set(key: keyof Editor, value: Editor[keyof Editor]) {
    setForm((previous) => ({ ...previous, [key]: value }));
  }
  async function save() {
    const changes: PlanChanges = { status: form.status };
    if (offerings) {
      changes.title = form.name.trim();
      changes.source_id = Number(form.sourceId);
      changes.amount = parsePrice(form.amount, form.currency);
      changes.currency = form.currency;
      changes.policy = form.policy.trim();
    } else {
      const { features, labels } = parsePlanBenefits(
        form.features,
        editing
          ? Object.fromEntries(
              editing.features.map((key) => [key, featureLabel(editing, key)]),
            )
          : {},
      );
      changes.name = form.name.trim();
      changes.audience = form.audience;
      changes.seat_limit = form.seatLimit ? Number(form.seatLimit) : null;
      changes.features = features;
      changes.presentation = {
        subtitle: form.subtitle.trim(),
        badge: form.badge.trim(),
        tone: form.tone as "free" | "soft" | "featured",
        position: Number(form.position),
        feature_labels: labels,
      };
      const originals = editing?.prices || [];
      const versions: PriceVersion[] = [];
      for (const price of form.prices) {
        const amount = parsePrice(price.amount, price.currency);
        const version = {
          amount,
          currency: price.currency,
          months: Number(price.months),
          eligibility: price.eligibility,
        };
        const old = originals.find((item) => item.id === price.id);
        if (
          !old ||
          old.amount !== amount ||
          old.currency !== price.currency ||
          old.months !== version.months ||
          old.eligibility !== price.eligibility
        )
          versions.push(version);
      }
      const combinations = form.prices.map(
        (price) => `${price.currency}-${price.months}-${price.eligibility}`,
      );
      if (new Set(combinations).size !== combinations.length)
        throw new Error(
          "Use one current price for each currency, interval and eligibility category.",
        );
      changes.prices = versions;
    }
    await saveManagedPlan(group, changes, editing);
    await refresh();
    setEditorOpen(false);
    toast.success(
      editing ? "Plan updated; historical prices preserved." : "Plan created.",
    );
  }
  function statusAction(rows: ManagedPlan[], status: PlanStatus) {
    setError("");
    setConfirm({ rows, status });
  }
  const title = groups.find((item) => item.key === group)?.label || "Plans";
  const rows = data?.items || [];
  const allChecked =
    rows.length > 0 && rows.every((row) => checked.includes(row.id));
  function actions(row: ManagedPlan) {
    return (
      <DropdownMenu>
        <DropdownMenuTrigger asChild>
          <button
            aria-label={`Actions for ${row.name}`}
            className='rounded-lg border border-[#bfcee5] bg-white p-1.5'
          >
            <MoreHorizontal size={17} />
          </button>
        </DropdownMenuTrigger>
        <DropdownMenuContent>
          <DropdownMenuItem
            disabled={!manage || busy}
            onClick={() => open(row)}
          >
            Edit Plan
          </DropdownMenuItem>
          {!offerings && (
            <DropdownMenuItem
              disabled={!manage || busy}
              onClick={() =>
                run(async () => {
                  await duplicatePlan(group, row);
                  await refresh();
                  toast.success("Draft copy created.");
                })
              }
            >
              Duplicate as Draft
            </DropdownMenuItem>
          )}
          {(["active", "draft", "inactive"] as PlanStatus[])
            .filter((value) => value !== row.status)
            .map((value) => (
              <DropdownMenuItem
                disabled={!manage || busy}
                key={value}
                onClick={() => statusAction([row], value)}
              >
                {value === "active"
                  ? "Publish"
                  : value === "inactive"
                    ? "Archive"
                    : "Move to Draft"}
              </DropdownMenuItem>
            ))}
        </DropdownMenuContent>
      </DropdownMenu>
    );
  }
  if (isLoading)
    return (
      <div className='p-8'>
        <DashboardSkeleton variant='list' />
      </div>
    );
  if (!user) return <Navigate to='/login' replace />;
  if (!allowed) {
    if (!hasRole(user, "admin")) return <Navigate to='/' replace />;
    return (
      <AdminWorkspace
        active='pricing'
        search={search}
        onSearch={setSearch}
        searchPlaceholder='Search plans, features…'
      >
        <section className={`${panel} space-y-4 p-6`}>
          <h1 className='text-2xl font-bold'>Pricing &amp; Plans</h1>
          <p>
            Your account needs finance viewing permission to open the plan
            catalog. Ask a super admin to grant Finance Read in Users &amp;
            Roles. Editing plans requires Finance Configure permission.
          </p>
          <Link className={outline} to='/admin'>
            Back to Dashboard
          </Link>
        </section>
      </AdminWorkspace>
    );
  }
  return (
    <AdminWorkspace
      active='pricing'
      search={search}
      onSearch={setSearch}
      searchPlaceholder='Search plans, features…'
    >
      <div className='space-y-5 text-[#0b1735]'>
        <div className='flex items-center gap-2 text-xs'>
          <Link to='/admin/finance'>Finance & Payments</Link>
          <ChevronRight size={14} />
          <strong>Pricing & Plans</strong>
        </div>
        <header className='flex flex-wrap items-center justify-between gap-3'>
          <div>
            <h1 className='text-3xl font-extrabold tracking-tight'>
              Pricing & Plans
            </h1>
            <p className='mt-2 text-sm'>
              Create, manage and publish subscription and institutional pricing
              plans.
            </p>
          </div>
          <div className='flex gap-3'>
            {manage && (
              <Link className={outline} to='/admin/finance?tab=settings'>
                <Settings size={18} />
                Plan Settings
              </Link>
            )}
            {manage && (
              <button
                className={primary}
                disabled={busy}
                onClick={() => open()}
              >
                <Plus size={19} />
                {offerings ? "Configure Product Price" : "Create New Plan"}
              </button>
            )}
          </div>
        </header>
        <nav
          role='tablist'
          aria-label='Pricing categories'
          className={`${panel} flex overflow-x-auto`}
        >
          {groups.map(({ key, label, Icon }) => (
            <button
              key={key}
              role='tab'
              aria-selected={group === key}
              className={`flex min-w-40 flex-1 items-center justify-center gap-3 rounded-lg px-4 py-3 text-sm font-semibold ${group === key ? "bg-gradient-to-b from-blue-500 to-blue-700 text-white shadow" : "hover:bg-blue-50"}`}
              onClick={() => changeGroup(key)}
            >
              <Icon size={21} />
              {label}
            </button>
          ))}
        </nav>
        {query.isPending ? (
          <DashboardSkeleton variant='list' />
        ) : query.isError ? (
          <section className={`${panel} p-6`} role='alert'>
            <p>{operationError(query.error)}</p>
            <button
              className={`${outline} mt-4`}
              onClick={() => query.refetch()}
            >
              Retry
            </button>
          </section>
        ) : (
          data && (
            <>
              <div className='grid grid-cols-2 gap-4 lg:grid-cols-4'>
                {[
                  {
                    key: "total",
                    label: "Total Plans",
                    Icon: Tag,
                    tone: "bg-blue-100 text-blue-600",
                  },
                  {
                    key: "active",
                    label: "Active Plans",
                    Icon: Check,
                    tone: "bg-green-50 text-green-600",
                  },
                  {
                    key: "draft",
                    label: "Draft Plans",
                    Icon: Clock3,
                    tone: "bg-amber-50 text-amber-500",
                  },
                  {
                    key: "inactive",
                    label: "Inactive Plans",
                    Icon: ShieldBan,
                    tone: "bg-rose-50 text-rose-500",
                  },
                ].map(({ key, label, Icon, tone }) => (
                  <section
                    className={`${panel} flex items-center gap-4 p-4`}
                    key={key}
                  >
                    <span
                      className={`grid size-14 shrink-0 place-items-center rounded-full ${tone}`}
                    >
                      <Icon size={31} />
                    </span>
                    <div>
                      <strong className='text-3xl font-extrabold'>
                        {data.stats[
                          key as keyof typeof data.stats
                        ].toLocaleString()}
                      </strong>
                      <p className='text-xs'>{label}</p>
                    </div>
                  </section>
                ))}
              </div>
              {data.highlights.length > 0 && (
                <section
                  aria-label='Published plan highlights'
                  className='grid gap-4 md:grid-cols-2 xl:grid-cols-3'
                >
                  {data.highlights.map((row, index) => {
                    const prices = currentPrices(row).filter(
                      (price) => price.eligibility === "all",
                    );
                    const monthly = prices.find((price) => price.months === 1);
                    const annual = prices.find(
                      (price) =>
                        price.months === 12 &&
                        (!monthly || price.currency === monthly.currency),
                    );
                    const price = monthly || annual || prices[0];
                    const free = price?.amount === 0;
                    const Icon =
                      group === "school"
                        ? Building2
                        : group === "organization"
                          ? Users
                          : group === "program"
                            ? Layers
                            : group === "event"
                              ? CalendarDays
                              : free
                                ? Sprout
                                : index === data.highlights.length - 1
                                  ? Crown
                                  : Zap;
                    const saving = annualSavings(monthly, annual);
                    return (
                      <article
                        key={row.id}
                        className={`${panel} flex flex-col p-5 ${index === 0 ? "" : index === 1 ? "!bg-gradient-to-br from-white to-blue-50" : "!bg-gradient-to-br from-blue-50 to-blue-100"}`}
                      >
                        <div className='flex items-start gap-3'>
                          <span
                            className={`grid size-12 shrink-0 place-items-center rounded-xl ${free ? "bg-green-50 text-green-700" : Icon === Crown ? "bg-amber-50 text-amber-500" : "bg-blue-100 text-blue-600"}`}
                          >
                            <Icon size={29} />
                          </span>
                          <div className='min-w-0 flex-1'>
                            <h2 className='text-xl font-extrabold'>
                              {row.name.replace(/^NishioHub\s+/i, "")}
                            </h2>
                            <p className='mt-1 text-xs'>
                              {row.presentation?.subtitle || row.source_title}
                            </p>
                          </div>
                          <Status value={row.status} />
                        </div>
                        <div className='my-5 min-h-12'>
                          {price ? (
                            <>
                              <strong className='text-2xl font-extrabold'>
                                {pricingMoney(price.amount, price.currency)}
                              </strong>
                              <span className='text-xs'>
                                {" "}
                                /{" "}
                                {price.months === 1
                                  ? "month"
                                  : price.months === 12
                                    ? "year"
                                    : `${price.months} months`}
                              </span>
                              {monthly && annual && annual.amount > 0 && (
                                <p className='mt-2 text-xs'>
                                  {pricingMoney(annual.amount, annual.currency)}{" "}
                                  / year{" "}
                                  {saving && (
                                    <span className='ml-2 rounded-full bg-green-100 px-2 py-1 text-[10px] font-bold text-green-800'>
                                      Save {saving}%
                                    </span>
                                  )}
                                </p>
                              )}
                            </>
                          ) : offerings ? (
                            <strong className='text-2xl font-extrabold'>
                              {pricingMoney(
                                row.amount || 0,
                                row.currency || "UGX",
                              )}
                            </strong>
                          ) : (
                            <p className='text-sm'>Custom pricing</p>
                          )}
                        </div>
                        <ul className='mb-5 flex-1 space-y-2 border-t border-[#d4dfef] pt-4'>
                          {row.features.slice(0, 6).map((feature) => (
                            <li className='flex gap-2 text-xs' key={feature}>
                              <Check
                                className='shrink-0 text-green-600'
                                size={17}
                              />
                              {featureLabel(row, feature)}
                            </li>
                          ))}
                          {offerings && (
                            <li className='text-xs'>
                              {row.policy ||
                                "Payment and eligibility are checked separately."}
                            </li>
                          )}
                        </ul>
                        <div className='flex justify-center gap-3'>
                          <button
                            className={`${outline} min-w-40`}
                            disabled={!manage || busy}
                            onClick={() => open(row)}
                          >
                            <Pencil size={15} />
                            Edit {offerings ? "Pricing" : "Plan"}
                          </button>
                          {actions(row)}
                        </div>
                      </article>
                    );
                  })}
                </section>
              )}
              <section className='space-y-4'>
                <div className='flex flex-wrap items-center justify-between gap-3'>
                  <h2 className='text-lg font-extrabold'>All {title}</h2>
                  <div className='flex flex-wrap gap-3'>
                    <label className='relative'>
                      <Search
                        size={16}
                        className='absolute left-3 top-3 text-[#193963]'
                      />
                      <input
                        aria-label='Search plan catalog'
                        className={`${field} !w-56 pl-9`}
                        placeholder='Search plans…'
                        value={search}
                        onChange={(event) => setSearch(event.target.value)}
                      />
                    </label>
                    <select
                      aria-label='Plan status'
                      className={`${field} !w-40`}
                      value={status}
                      onChange={(event) => {
                        setStatus(event.target.value);
                        setPage(1);
                        setChecked([]);
                      }}
                    >
                      <option value=''>Status: All</option>
                      {Object.entries(statusLabels).map(([value, label]) => (
                        <option key={value} value={value}>
                          {label}
                        </option>
                      ))}
                    </select>
                    {!offerings && (
                      <select
                        aria-label='Billing interval'
                        className={`${field} !w-44`}
                        value={months}
                        onChange={(event) => {
                          setMonths(event.target.value);
                          setPage(1);
                          setChecked([]);
                        }}
                      >
                        <option value=''>Billing Interval: All</option>
                        <option value='1'>Monthly</option>
                        <option value='3'>Quarterly</option>
                        <option value='4'>Every 4 months</option>
                        <option value='12'>Annual</option>
                      </select>
                    )}
                  </div>
                </div>
                {checked.length > 0 && manage && (
                  <div className='flex items-center gap-3 rounded-lg bg-blue-50 p-3 text-xs'>
                    <strong>{checked.length} selected on this page</strong>
                    <button
                      className={outline}
                      onClick={() =>
                        statusAction(
                          rows.filter((row) => checked.includes(row.id)),
                          "active",
                        )
                      }
                    >
                      Publish Selected
                    </button>
                    <button
                      className={outline}
                      onClick={() =>
                        statusAction(
                          rows.filter((row) => checked.includes(row.id)),
                          "inactive",
                        )
                      }
                    >
                      Archive Selected
                    </button>
                  </div>
                )}
                <div className={`${panel} overflow-x-auto`}>
                  <table className='w-full min-w-[900px] text-left text-xs'>
                    <thead className='border-b border-[#d7dfef] bg-slate-50/80'>
                      <tr>
                        <th className='p-3'>
                          <input
                            type='checkbox'
                            aria-label='Select this page'
                            checked={allChecked}
                            onChange={(event) =>
                              setChecked(
                                event.target.checked
                                  ? rows.map((row) => row.id)
                                  : [],
                              )
                            }
                          />
                        </th>
                        {[
                          "Plan Name",
                          "Price",
                          "Billing Interval",
                          "Features",
                          "Subscribers",
                          "Status",
                          "Last Updated",
                          "Actions",
                        ].map((label) => (
                          <th
                            className='whitespace-nowrap p-3 font-semibold'
                            key={label}
                          >
                            {label}
                          </th>
                        ))}
                      </tr>
                    </thead>
                    <tbody>
                      {rows.map((row) => {
                        const prices = currentPrices(row).filter(
                          (price) => price.eligibility === "all",
                        );
                        const price =
                          prices.find((price) => price.months === 1) ||
                          prices[0];
                        return (
                          <tr
                            className='border-b border-[#e0e7f1] last:border-0 hover:bg-blue-50/30'
                            key={row.id}
                          >
                            <td className='p-3'>
                              <input
                                type='checkbox'
                                aria-label={`Select ${row.name}`}
                                checked={checked.includes(row.id)}
                                onChange={(event) =>
                                  setChecked((previous) =>
                                    event.target.checked
                                      ? [...previous, row.id]
                                      : previous.filter((id) => id !== row.id),
                                  )
                                }
                              />
                            </td>
                            <td className='p-3 font-bold'>
                              <button
                                onClick={() => open(row)}
                                className='flex items-center gap-2 text-left'
                              >
                                <span className='rounded-lg bg-blue-50 p-1 text-blue-600'>
                                  {price?.amount === 0 ? (
                                    <Sprout size={18} />
                                  ) : (
                                    <GraduationIcon group={group} />
                                  )}
                                </span>
                                {row.name}
                              </button>
                            </td>
                            <td className='whitespace-nowrap p-3'>
                              {offerings
                                ? pricingMoney(
                                    row.amount || 0,
                                    row.currency || "UGX",
                                  )
                                : price
                                  ? pricingMoney(price.amount, price.currency)
                                  : "Custom"}
                            </td>
                            <td className='p-3'>
                              {offerings
                                ? "One-time"
                                : [
                                    ...new Set(
                                      prices
                                        .slice()
                                        .sort((a, b) => a.months - b.months)
                                        .map((price) =>
                                          price.months === 1
                                            ? "Monthly"
                                            : price.months === 12
                                              ? "Annual"
                                              : `${price.months} months`,
                                        ),
                                    ),
                                  ].join(" / ") || "Not configured"}
                            </td>
                            <td className='p-3'>
                              {row.features.length} features
                            </td>
                            <td className='p-3'>
                              {row.subscribers.toLocaleString()}
                            </td>
                            <td className='p-3'>
                              <Status value={row.status} />
                            </td>
                            <td className='whitespace-nowrap p-3'>
                              {new Intl.DateTimeFormat(platform.language, {
                                timeZone: platform.timezone,
                                month: "short",
                                day: "numeric",
                                year: "numeric",
                              }).format(new Date(row.updated_at))}
                            </td>
                            <td className='p-3'>
                              <div className='flex gap-2'>
                                <button
                                  aria-label={`Edit ${row.name}`}
                                  className='rounded-lg border border-[#bfcee4] bg-white p-1.5'
                                  disabled={!manage || busy}
                                  onClick={() => open(row)}
                                >
                                  <Pencil size={15} />
                                </button>
                                {!offerings && (
                                  <button
                                    aria-label={`Duplicate ${row.name}`}
                                    className='rounded-lg border border-[#bfcee4] bg-white p-1.5'
                                    disabled={!manage || busy}
                                    onClick={() =>
                                      run(async () => {
                                        await duplicatePlan(group, row);
                                        await refresh();
                                        toast.success("Draft copy created.");
                                      })
                                    }
                                  >
                                    <Copy size={15} />
                                  </button>
                                )}
                                {actions(row)}
                              </div>
                            </td>
                          </tr>
                        );
                      })}
                    </tbody>
                  </table>
                  {!rows.length && (
                    <div className='p-12 text-center'>
                      <Tag className='mx-auto mb-3 text-blue-500' />
                      <h3 className='text-lg font-bold'>
                        No plans match this view
                      </h3>
                      <p className='mt-2 text-sm'>
                        Adjust your filters
                        {manage ? " or create a new draft plan." : "."}
                      </p>
                    </div>
                  )}
                </div>
                <footer className='flex flex-wrap items-center justify-between gap-3 px-2 text-xs'>
                  <p>
                    Showing{" "}
                    {data.meta.total ? (data.meta.page - 1) * size + 1 : 0} –{" "}
                    {Math.min(data.meta.page * size, data.meta.total)} of{" "}
                    {data.meta.total} plans
                  </p>
                  <div className='flex items-center gap-2'>
                    <select
                      aria-label='Plans per page'
                      className='mr-3 rounded-lg border p-2'
                      value={size}
                      onChange={(event) => {
                        setSize(Number(event.target.value));
                        setPage(1);
                        setChecked([]);
                      }}
                    >
                      {[5, 10, 20].map((value) => (
                        <option key={value}>{value}</option>
                      ))}
                    </select>
                    <button
                      className='rounded-lg border bg-white p-2 disabled:opacity-40'
                      aria-label='Previous page'
                      disabled={data.meta.page <= 1}
                      onClick={() => {
                        setPage(data.meta.page - 1);
                        setChecked([]);
                      }}
                    >
                      <ChevronLeft size={16} />
                    </button>
                    {Array.from(
                      new Set([
                        1,
                        data.meta.page - 1,
                        data.meta.page,
                        data.meta.page + 1,
                        data.meta.total_pages,
                      ]),
                    )
                      .filter(
                        (value) => value > 0 && value <= data.meta.total_pages,
                      )
                      .sort((a, b) => a - b)
                      .map((value) => (
                        <button
                          className={`size-8 rounded-lg border font-bold ${value === data.meta.page ? "bg-blue-600 text-white" : "bg-white"}`}
                          key={value}
                          onClick={() => {
                            setPage(value);
                            setChecked([]);
                          }}
                        >
                          {value}
                        </button>
                      ))}
                    <button
                      className='rounded-lg border bg-white p-2 disabled:opacity-40'
                      aria-label='Next page'
                      disabled={data.meta.page >= data.meta.total_pages}
                      onClick={() => {
                        setPage(data.meta.page + 1);
                        setChecked([]);
                      }}
                    >
                      <ChevronRight size={16} />
                    </button>
                  </div>
                </footer>
              </section>
            </>
          )
        )}
        {error && !editorOpen && !confirm && (
          <p role='alert' className='text-sm text-red-700'>
            {error}
          </p>
        )}
        <Dialog
          open={editorOpen}
          onOpenChange={(open) => {
            if (!busy) setEditorOpen(open);
          }}
        >
          <DialogContent className='max-h-[92vh] max-w-3xl overflow-y-auto'>
            <DialogHeader>
              <DialogTitle>
                {editing ? "Edit" : "Create"}{" "}
                {offerings ? "Product Pricing" : "Plan"}
              </DialogTitle>
              <DialogDescription>
                Price changes create new versions. Existing orders and paid
                memberships retain their original prices and benefits.
              </DialogDescription>
            </DialogHeader>
            <form
              className='space-y-5'
              onSubmit={(event) => {
                event.preventDefault();
                run(save);
              }}
            >
              <fieldset
                disabled={busy || !manage}
                className='grid gap-4 sm:grid-cols-2'
              >
                <label className='text-xs font-bold'>
                  {offerings ? "Checkout Title" : "Plan Name"}
                  <input
                    className={`${field} mt-2`}
                    required
                    minLength={2}
                    maxLength={100}
                    value={form.name}
                    onChange={(event) => set("name", event.target.value)}
                  />
                </label>
                <label className='text-xs font-bold'>
                  Status
                  <select
                    className={`${field} mt-2`}
                    value={form.status}
                    onChange={(event) =>
                      set("status", event.target.value as PlanStatus)
                    }
                  >
                    {Object.entries(statusLabels).map(([key, label]) => (
                      <option value={key} key={key}>
                        {label}
                      </option>
                    ))}
                  </select>
                </label>
                {offerings ? (
                  <>
                    <label className='text-xs font-bold'>
                      Existing {group === "program" ? "Program" : "Event"}
                      <select
                        className={`${field} mt-2`}
                        required
                        disabled={!!editing}
                        value={form.sourceId}
                        onChange={(event) =>
                          set("sourceId", event.target.value)
                        }
                      >
                        <option value=''>Select a product</option>
                        {data?.products.map((product) => (
                          <option key={product.id} value={product.id}>
                            {product.title} ({product.status})
                          </option>
                        ))}
                        {editing &&
                          !data?.products.some(
                            (product) => String(product.id) === form.sourceId,
                          ) && (
                            <option value={form.sourceId}>
                              {editing.source_title || editing.name}
                            </option>
                          )}
                      </select>
                    </label>
                    <label className='text-xs font-bold'>
                      Price
                      <input
                        className={`${field} mt-2`}
                        inputMode='decimal'
                        required
                        value={form.amount}
                        onChange={(event) => set("amount", event.target.value)}
                      />
                    </label>
                    <label className='text-xs font-bold'>
                      Currency
                      <select
                        className={`${field} mt-2`}
                        value={form.currency}
                        onChange={(event) =>
                          set("currency", event.target.value)
                        }
                      >
                        {[
                          "UGX",
                          "USD",
                          "EUR",
                          "GBP",
                          "KES",
                          "TZS",
                          "CAD",
                          "AUD",
                        ].map((value) => (
                          <option key={value}>{value}</option>
                        ))}
                      </select>
                    </label>
                    <label className='text-xs font-bold sm:col-span-2'>
                      Cancellation & Refund Policy
                      <textarea
                        className='mt-2 min-h-24 w-full rounded-lg border p-3 text-sm font-normal'
                        maxLength={4000}
                        value={form.policy}
                        onChange={(event) => set("policy", event.target.value)}
                      />
                    </label>
                  </>
                ) : (
                  <>
                    <label className='text-xs font-bold sm:col-span-2'>
                      Short Description
                      <input
                        className={`${field} mt-2`}
                        maxLength={200}
                        value={form.subtitle}
                        onChange={(event) =>
                          set("subtitle", event.target.value)
                        }
                      />
                    </label>
                    {group === "school" && (
                      <label className='text-xs font-bold'>
                        Institution Type
                        <select
                          className={`${field} mt-2`}
                          value={form.audience}
                          onChange={(event) =>
                            set("audience", event.target.value)
                          }
                        >
                          <option value='school'>School</option>
                          <option value='university'>University</option>
                        </select>
                      </label>
                    )}
                    {group !== "membership" && (
                      <label className='text-xs font-bold'>
                        Learner Seat Limit (Optional)
                        <input
                          className={`${field} mt-2`}
                          type='number'
                          min={1}
                          value={form.seatLimit}
                          onChange={(event) =>
                            set("seatLimit", event.target.value)
                          }
                        />
                      </label>
                    )}
                    <label className='text-xs font-bold'>
                      Public Card Style
                      <select
                        className={`${field} mt-2`}
                        value={form.tone}
                        onChange={(event) => set("tone", event.target.value)}
                      >
                        <option value='free'>Free / Green</option>
                        <option value='soft'>Standard / Lavender</option>
                        <option value='featured'>Featured / Purple</option>
                      </select>
                    </label>
                    <label className='text-xs font-bold'>
                      Approved Badge (Optional)
                      <input
                        className={`${field} mt-2`}
                        maxLength={40}
                        value={form.badge}
                        onChange={(event) => set("badge", event.target.value)}
                      />
                    </label>
                    <label className='text-xs font-bold'>
                      Public Display Position
                      <input
                        className={`${field} mt-2`}
                        type='number'
                        min={0}
                        max={1000}
                        value={form.position}
                        onChange={(event) =>
                          set("position", event.target.value)
                        }
                      />
                    </label>
                    <label className='text-xs font-bold sm:col-span-2'>
                      Benefits (one per line)
                      <textarea
                        className='mt-2 min-h-32 w-full rounded-lg border p-3 text-sm font-normal'
                        placeholder={
                          "Create your profile\nPremium learning resources\nConnect with verified mentors"
                        }
                        value={form.features}
                        onChange={(event) =>
                          set("features", event.target.value)
                        }
                      />
                      <span className='mt-2 block text-[10px] font-normal text-slate-500'>
                        Enter a benefit description on each line. Existing
                        benefit identifiers are preserved when editing.
                      </span>
                    </label>
                  </>
                )}
              </fieldset>
              {!offerings && (
                <section className='space-y-3 rounded-xl border border-blue-100 bg-blue-50/30 p-4'>
                  <div className='flex items-center justify-between'>
                    <h3 className='text-sm font-bold'>Current Prices</h3>
                    <button
                      className={outline}
                      type='button'
                      disabled={busy || !manage}
                      onClick={() =>
                        set("prices", [...form.prices, newPrice()])
                      }
                    >
                      <Plus size={15} />
                      Add Price
                    </button>
                  </div>
                  {form.prices.map((price, index) => (
                    <div
                      className='grid gap-3 rounded-lg border bg-white p-3 sm:grid-cols-4'
                      key={price.key}
                    >
                      <label className='text-[10px] font-bold'>
                        Amount
                        <input
                          className={`${field} mt-1`}
                          aria-label={`Price ${index + 1} amount`}
                          inputMode='decimal'
                          required
                          disabled={busy || !manage}
                          value={price.amount}
                          onChange={(event) =>
                            set(
                              "prices",
                              form.prices.map((item) =>
                                item.key === price.key
                                  ? { ...item, amount: event.target.value }
                                  : item,
                              ),
                            )
                          }
                        />
                      </label>
                      {[
                        {
                          key: "currency",
                          label: "Currency",
                          options: [
                            "UGX",
                            "USD",
                            "EUR",
                            "GBP",
                            "KES",
                            "TZS",
                            "CAD",
                            "AUD",
                          ],
                        },
                        {
                          key: "months",
                          label: "Billing Period",
                          options: ["1", "3", "4", "6", "12", "24"],
                        },
                        {
                          key: "eligibility",
                          label: "Eligibility",
                          options: [
                            "all",
                            "primary",
                            "secondary",
                            "university",
                            "career",
                            "professionals",
                          ],
                        },
                      ].map((control) => (
                        <label
                          className='text-[10px] font-bold'
                          key={control.key}
                        >
                          {control.label}
                          <select
                            className={`${field} mt-1 !px-2`}
                            disabled={busy || !manage}
                            value={
                              price[
                                control.key as
                                  | "currency"
                                  | "months"
                                  | "eligibility"
                              ]
                            }
                            onChange={(event) =>
                              set(
                                "prices",
                                form.prices.map((item) =>
                                  item.key === price.key
                                    ? {
                                        ...item,
                                        [control.key]: event.target.value,
                                      }
                                    : item,
                                ),
                              )
                            }
                          >
                            {[
                              ...new Set([
                                ...control.options,
                                price[
                                  control.key as
                                    | "currency"
                                    | "months"
                                    | "eligibility"
                                ],
                              ]),
                            ].map((value) => (
                              <option key={value} value={value}>
                                {control.key === "months"
                                  ? value === "1"
                                    ? "Monthly"
                                    : value === "12"
                                      ? "Annual"
                                      : `${value} months`
                                  : value === "all"
                                    ? "All eligible learners"
                                    : value}
                              </option>
                            ))}
                          </select>
                        </label>
                      ))}
                      {!price.id && (
                        <button
                          type='button'
                          className='text-left text-xs text-red-600'
                          disabled={busy}
                          onClick={() =>
                            set(
                              "prices",
                              form.prices.filter(
                                (item) => item.key !== price.key,
                              ),
                            )
                          }
                        >
                          Remove unsaved price
                        </button>
                      )}
                      {price.id && (
                        <p className='text-[10px] text-slate-500 sm:col-span-4'>
                          Version #{price.id}. Edits create a new effective
                          version; old purchases keep this price.
                        </p>
                      )}
                    </div>
                  ))}
                  {!form.prices.length && (
                    <p className='text-xs text-slate-500'>
                      A draft can be saved without prices. Add a current price
                      before publishing.
                    </p>
                  )}
                  {editing && (
                    <details className='text-xs'>
                      <summary className='cursor-pointer font-bold'>
                        Price History ({editing.prices.length} versions)
                      </summary>
                      <div className='mt-3 space-y-2'>
                        {editing.prices.map((price) => (
                          <p key={price.id}>
                            #{price.id} ·{" "}
                            {pricingMoney(price.amount, price.currency)} /{" "}
                            {price.months} months · {price.eligibility} ·{" "}
                            {new Date(price.effective_at).toLocaleDateString()}{" "}
                            · {price.active ? "Enabled" : "Archived"}
                          </p>
                        ))}
                      </div>
                    </details>
                  )}
                </section>
              )}
              {error && (
                <p role='alert' className='text-sm text-red-700'>
                  {error}
                </p>
              )}
              <div className='flex flex-wrap justify-between gap-3 border-t pt-4'>
                <Link
                  className={outline}
                  to='/pricing'
                  target='_blank'
                  rel='noreferrer'
                >
                  <Eye size={16} />
                  Public Pricing
                </Link>
                <ButtonLoader
                  type='submit'
                  className={primary}
                  loading={busy}
                  loadingText='Saving Plan…'
                  disabled={!manage}
                >
                  {editing ? "Save Changes" : "Create Plan"}
                </ButtonLoader>
              </div>
            </form>
          </DialogContent>
        </Dialog>
        <Dialog
          open={!!confirm}
          onOpenChange={(open) => {
            if (!busy && !open) setConfirm(null);
          }}
        >
          <DialogContent>
            <DialogHeader>
              <DialogTitle>
                {confirm?.status === "active" ? "Publish" : "Change Status of"}{" "}
                {confirm?.rows.length} Plan
                {confirm?.rows.length === 1 ? "" : "s"}?
              </DialogTitle>
              <DialogDescription>
                {confirm?.status === "active"
                  ? "Active plans and their effective prices become publicly visible."
                  : "Existing paid memberships retain their original benefits and pricing. This removes the plan from new purchases."}
              </DialogDescription>
            </DialogHeader>
            <p className='text-sm'>
              {confirm?.rows.map((row) => row.name).join(", ")}
            </p>
            {error && (
              <p role='alert' className='text-sm text-red-700'>
                {error}
              </p>
            )}
            <ButtonLoader
              className={primary}
              loading={busy}
              loadingText='Updating…'
              onClick={() =>
                confirm &&
                run(async () => {
                  await changePlanStatus(group, confirm.rows, confirm.status);
                  await refresh();
                  setChecked([]);
                  setConfirm(null);
                  toast.success("Plan status updated.");
                })
              }
            >
              Confirm Status Change
            </ButtonLoader>
          </DialogContent>
        </Dialog>
      </div>
    </AdminWorkspace>
  );
}
function GraduationIcon({ group }: { group: PlanGroup }) {
  const Icon =
    group === "school"
      ? Building2
      : group === "organization"
        ? BriefcaseIcon
        : group === "program"
          ? Layers
          : group === "event"
            ? CalendarDays
            : UserRound;
  return <Icon size={18} />;
}
function BriefcaseIcon({ size = 18 }: { size?: number }) {
  return <Building2 size={size} />;
}
