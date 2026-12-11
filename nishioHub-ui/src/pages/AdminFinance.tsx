import { useState } from "react";
import { Link, Navigate, useSearchParams } from "react-router-dom";
import { useQuery, useQueryClient } from "@tanstack/react-query";
import { toast } from "sonner";
import { Download, Plus, ShieldCheck, RefreshCw, Landmark, Search } from "lucide-react";
import { AdminWorkspace } from "@/components/layout/admin-workspace";
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogHeader,
  DialogTitle,
} from "@/components/ui/dialog";
import { DashboardSkeleton } from "@/components/loaders/DashboardSkeleton";
import { useAuth } from "@/lib/auth-context";
import { roleName } from "@/lib/utils";
import {
  adminFinance,
  adminBillingPlans,
  financeAction,
  financeExport,
  saveFinanceSettings,
  money,
  publishPlan,
  updatePlanPresentation,
} from "@/lib/billing-api";
import { operationError } from "@/components/admin/dashboard-operations";
import { saveDownload } from "@/lib/achievements-api";
const button =
  "inline-flex items-center justify-center gap-2 rounded-lg border border-violet-300 px-4 py-2 text-sm font-bold text-violet-700 hover:bg-violet-50 disabled:opacity-40";
type FormKind =
  | "presentation"
  | "plan"
  | "price"
  | "commission"
  | "offering"
  | "relationship"
  | "settlement"
  | "complete-payout"
  | "payout-method";
const forms: Record<
  FormKind,
  {
    title: string;
    fields: { key: string; label: string; type?: string; options?: string[] }[];
  }
> = {
  presentation: {
    title: "Plan Display Settings",
    fields: [
      { key: "id", label: "Plan ID", type: "number" },
      { key: "subtitle", label: "Short description (optional)" },
      { key: "badge", label: "Approved badge text (optional)" },
      {
        key: "tone",
        label: "Card style",
        options: ["free", "soft", "featured"],
      },
      { key: "position", label: "Display position", type: "number" },
      {
        key: "feature_labels",
        label:
          "Benefit labels: one feature_key: description per line (optional)",
        type: "textarea",
      },
    ],
  },
  plan: {
    title: "Create Membership Plan",
    fields: [
      { key: "name", label: "Plan name" },
      {
        key: "audience",
        label: "Audience",
        options: ["individual", "school", "university", "organization"],
      },
      { key: "features", label: "Feature keys, separated by commas" },
      { key: "seat_limit", label: "Seat limit (optional)", type: "number" },
    ],
  },
  price: {
    title: "Add Immutable Plan Price",
    fields: [
      { key: "id", label: "Plan ID", type: "number" },
      {
        key: "amount",
        label: "Amount in minor units (UGX: whole shillings)",
        type: "number",
      },
      {
        key: "currency",
        label: "Currency",
        options: ["UGX", "USD", "EUR", "GBP", "KES", "TZS"],
      },
      { key: "months", label: "Billing period in months", type: "number" },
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
      { key: "effective_at", label: "Effective date", type: "datetime-local" },
    ],
  },
  commission: {
    title: "Create Commission Rule",
    fields: [
      {
        key: "scope_type",
        label: "Scope",
        options: [
          "global",
          "User",
          "Service",
          "Category",
          "PlatformProgram",
          "Event",
        ],
      },
      { key: "scope_id", label: "Scope ID (blank for global)", type: "number" },
      {
        key: "basis_points",
        label: "Basis points (1500 = 15%)",
        type: "number",
      },
      { key: "effective_at", label: "Effective date", type: "datetime-local" },
    ],
  },
  offering: {
    title: "Configure Paid Offering",
    fields: [
      {
        key: "source_type",
        label: "Existing product type",
        options: ["PlatformProgram", "PlatformResource", "Event"],
      },
      { key: "source_id", label: "Product ID", type: "number" },
      { key: "title", label: "Checkout title" },
      { key: "amount", label: "Amount in minor units", type: "number" },
      {
        key: "currency",
        label: "Currency",
        options: ["UGX", "USD", "EUR", "GBP", "KES", "TZS"],
      },
      { key: "policy", label: "Cancellation and refund policy" },
    ],
  },
  relationship: {
    title: "Verify Responsible Payer Relationship",
    fields: [
      { key: "payer_id", label: "Adult payer user ID", type: "number" },
      { key: "beneficiary_id", label: "Beneficiary user ID", type: "number" },
      {
        key: "relationship",
        label: "Verified relationship",
        options: ["guardian", "school", "organization", "sponsor"],
      },
      {
        key: "expires_at",
        label: "Authorization expiry",
        type: "datetime-local",
      },
      { key: "evidence_reference", label: "Verification evidence reference" },
    ],
  },
  settlement: {
    title: "Record Verified Provider Settlement",
    fields: [
      { key: "id", label: "Order ID", type: "number" },
      {
        key: "fee",
        label: "Recorded processing fee, minor units",
        type: "number",
      },
      { key: "evidence_reference", label: "Settlement evidence reference" },
    ],
  },
  "complete-payout": {
    title: "Record Completed External Payout",
    fields: [
      { key: "id", label: "Approved payout request ID", type: "number" },
      {
        key: "evidence_reference",
        label: "Verified transfer evidence reference",
      },
    ],
  },
  "payout-method": {
    title: "Verify Payout Arrangement",
    fields: [
      { key: "id", label: "Payout method ID", type: "number" },
      {
        key: "evidence_reference",
        label: "Verified destination evidence reference",
      },
    ],
  },
};
export default function AdminFinance() {
    const [params] = useSearchParams();
    const [search, setSearch] = useState("");
  const { user, isLoading } = useAuth();
  const permitted =
    roleName(user)?.replace(/[ _-]/g, "").toLowerCase() === "superadmin" ||
    user?.management_permissions?.includes("finance.read");
  const client = useQueryClient();
  const [routeParams, setRouteParams] = useSearchParams();
  const validTabs = [
    "orders",
    "plans",
    "commissions",
    "offerings",
    "requests",
    "reconciliation",
    "settings",
    "audit",
  ];
  const tab = validTabs.includes(routeParams.get("tab") || "")
    ? routeParams.get("tab")!
    : "orders";
  const setTab = (value: string) =>
    setRouteParams({ tab: value }, { replace: true });
  const [page, setPage] = useState(1);
  const [q, setQ] = useState("");
  const [status, setStatus] = useState("");
  const [currency, setCurrency] = useState("");
  const [from, setFrom] = useState("");
  const [to, setTo] = useState("");
  const [busy, setBusy] = useState(false);
  const [form, setForm] = useState<FormKind | null>(null);
  const [values, setValues] = useState<Record<string, string>>({});
  const [error, setError] = useState("");
  const [result, setResult] = useState("");
  const query = useQuery({
    queryKey: ["admin-finance", q, status, currency, page, from, to, user?.id],
    queryFn: () => adminFinance({ q, status, currency, page, from, to }),
    enabled: !!permitted,
  });
  const catalog = useQuery({
    queryKey: ["admin-finance-plans"],
    queryFn: adminBillingPlans,
    enabled: !!permitted,
  });
  async function run(fn: () => Promise<unknown>) {
    if (busy) return;
    setBusy(true);
    setError("");
    try {
      const response = await fn();
      await Promise.all([
        client.invalidateQueries({ queryKey: ["admin-finance"] }),
        client.invalidateQueries({ queryKey: ["admin-finance-plans"] }),
        client.invalidateQueries({ queryKey: ["billing-plans"] }),
      ]);
      setForm(null);
      if (response && typeof response === "object")
        setResult(JSON.stringify(response, null, 2));
      toast.success("Financial operation recorded");
    } catch (error) {
      setError(operationError(error));
      toast.error(operationError(error));
    } finally {
      setBusy(false);
    }
  }
  function open(kind: FormKind, initial: Record<string, string> = {}) {
    setForm(kind);
    setValues(initial);
    setError("");
  }
  async function submit() {
    if (!form) return;
    const data: Record<string, unknown> = { ...values };
    for (const field of forms[form].fields) {
      if (field.type === "number")
        data[field.key] = values[field.key] ? Number(values[field.key]) : null;
      if (field.type === "datetime-local" && values[field.key])
        data[field.key] = new Date(values[field.key]).toISOString();
    }
    if (form === "presentation") {
      const labels = Object.fromEntries(
        (values.feature_labels || "")
          .split("\n")
          .filter((line) => line.trim())
          .map((line) => {
            const colon = line.indexOf(":");
            if (colon < 1)
              throw new Error(
                "Use feature_key: description for each benefit label",
              );
            return [line.slice(0, colon).trim(), line.slice(colon + 1).trim()];
          }),
      );
      return updatePlanPresentation(Number(data.id), {
        subtitle: values.subtitle || "",
        badge: values.badge || "",
        tone: values.tone as "free" | "soft" | "featured",
        position: Number(values.position || 0),
        feature_labels: labels,
      });
    }
    if (form === "plan") {
      data.features = (values.features || "")
        .split(",")
        .map((value) => value.trim())
        .filter(Boolean);
      data.published = false;
      return financeAction("plans", { plan: data });
    }
    if (form === "price")
      return financeAction(`plans/${data.id}/prices`, { price: data });
    if (form === "commission")
      return financeAction("commissions", { rule: data });
    if (form === "offering") {
      data.published = true;
      return financeAction("offerings", { offering: data });
    }
    if (form === "relationship")
      return financeAction("authorizations", { authorization: data });
    if (form === "settlement")
      return financeAction(`orders/${data.id}/settlement`, data);
    if (form === "complete-payout")
      return financeAction(`requests/${data.id}/complete-payout`, data);
    return financeAction(`payout-methods/${data.id}/verify`, data);
  }
  if (!isLoading && !permitted) return <Navigate to='/' replace />;
  const data = query.data;
  return (
    <AdminWorkspace
        active='dashboard'
        search={search}
        onSearch={setSearch}
        searchPlaceholder='Search users, mentors, sessions, events or resources…'
    >
        <div className='dash-mobile-search'>
        <Search size={18} />
        <input
          aria-label='Search dashboard records'
          placeholder='Search users, sessions, events or resources…'
          value={search}
          onChange={(event) => setSearch(event.target.value)}
        />
      </div>
      <div className='mx-auto max-w-[1400px] space-y-5 p-6 py-8 text-[#19115f]'>
        <header className='flex flex-wrap items-center justify-between gap-3'>
          <div>
            <h1 className='flex items-center gap-3 text-3xl font-extrabold'>
              <Landmark className='text-violet-700' />
              Finance & Revenue
            </h1>
            <p className='mt-2 text-sm'>
              Verified collections, financial liabilities, billing and
              reconciliation.
            </p>
          </div>
          <div className='flex gap-2'>
            <button
              className={button}
              disabled={busy}
              onClick={() =>
                run(async () =>
                  saveDownload(await financeExport(), "nishiohub-finance.csv"),
                )
              }
            >
              <Download size={17} />
              Export CSV
            </button>
            <Link className={button} to='/admin/finance/payments'>
              Payments
            </Link>
            <Link className={button} to='/admin/finance/plans'>
              Pricing & Plans
            </Link>
            <Link className={button} to='/admin/integrations'>
              Integrations
            </Link>
          </div>
        </header>
        {query.isPending ? (
          <DashboardSkeleton />
        ) : query.isError ? (
          <p role='alert'>
            {operationError(query.error)}{" "}
            <button className='underline' onClick={() => query.refetch()}>
              Retry
            </button>
          </p>
        ) : (
          data && (
            <>
              <div className='rounded-xl border border-violet-100 bg-violet-50 p-4 text-sm'>
                <ShieldCheck className='mr-2 inline text-violet-700' />
                {data.gateway.provider} · {data.gateway.mode} ·{" "}
                {data.gateway.configured ? "Configured" : "Not configured"} ·
                IPN{" "}
                {data.gateway.ipn_configured ? "configured" : "not configured"}.
                Automatic debits and marketplace payouts are disabled.
              </div>
              <div className='grid gap-3 sm:grid-cols-3 xl:grid-cols-4'>
                {data.balances.map((balance) => (
                  <section
                    className='rounded-2xl border bg-white p-4 shadow-sm'
                    key={balance.currency + balance.account}
                  >
                    <p className='text-xs capitalize'>
                      {balance.account.replace(/_/g, " ")}
                    </p>
                    <strong className='mt-2 block text-xl'>
                      {money(
                        balance.account.endsWith("revenue") ||
                          balance.account.endsWith("payable")
                          ? -balance.amount
                          : balance.amount,
                        balance.currency,
                      )}
                    </strong>
                  </section>
                ))}
                {!data.balances.length && (
                  <p className='rounded-xl border p-5 text-sm'>
                    No financial postings yet. No revenue is estimated.
                  </p>
                )}
              </div>
              <nav className='flex gap-4 overflow-auto border-b'>
                {[
                  "orders",
                  "plans",
                  "commissions",
                  "offerings",
                  "requests",
                  "reconciliation",
                  "settings",
                  "audit",
                ].map((value) => (
                  <button
                    key={value}
                    className={`border-b-2 px-3 py-3 text-sm font-bold capitalize ${value === tab ? "border-violet-700 text-violet-700" : "border-transparent"}`}
                    onClick={() => setTab(value)}
                  >
                    {value}
                  </button>
                ))}
              </nav>
              {tab === "orders" && (
                <section className='overflow-hidden rounded-xl border'>
                  <div className='flex flex-wrap gap-2 p-4'>
                    <input
                      aria-label='Search orders'
                      className='rounded-lg border p-2 text-sm'
                      placeholder='Reference or purchase…'
                      value={q}
                      onChange={(event) => {
                        setQ(event.target.value);
                        setPage(1);
                      }}
                    />
                    <select
                      aria-label='Order status'
                      className='rounded-lg border p-2 text-sm'
                      value={status}
                      onChange={(event) => {
                        setStatus(event.target.value);
                        setPage(1);
                      }}
                    >
                      <option value=''>All Statuses</option>
                      {["pending", "paid", "reversed", "expired", "review"].map(
                        (value) => (
                          <option key={value}>{value}</option>
                        ),
                      )}
                    </select>
                    <select
                      aria-label='Currency'
                      className='rounded-lg border p-2 text-sm'
                      value={currency}
                      onChange={(event) => {
                        setCurrency(event.target.value);
                        setPage(1);
                      }}
                    >
                      <option value=''>All Currencies</option>
                      {["UGX", "USD", "EUR", "GBP", "KES", "TZS"].map(
                        (value) => (
                          <option key={value}>{value}</option>
                        ),
                      )}
                    </select>
                    <input
                      aria-label='From date'
                      type='date'
                      className='rounded-lg border p-2 text-sm'
                      value={from}
                      onChange={(event) => {
                        setFrom(event.target.value);
                        setPage(1);
                      }}
                    />
                    <input
                      aria-label='To date'
                      type='date'
                      className='rounded-lg border p-2 text-sm'
                      value={to}
                      onChange={(event) => {
                        setTo(event.target.value);
                        setPage(1);
                      }}
                    />
                  </div>
                  <div className='overflow-x-auto'>
                    <table className='w-full min-w-[750px] text-left text-sm'>
                      <thead className='bg-violet-50'>
                        <tr>
                          {[
                            "Order",
                            "Payer",
                            "Beneficiary",
                            "Category",
                            "Amount",
                            "Status",
                            "Actions",
                          ].map((value) => (
                            <th className='p-3' key={value}>
                              {value}
                            </th>
                          ))}
                        </tr>
                      </thead>
                      <tbody>
                        {data.orders.map((order) => (
                          <tr className='border-t' key={order.id}>
                            <td className='p-3'>
                              <Link
                                className='block text-xs font-bold text-violet-700'
                                to={`/admin/finance/orders/${order.id}`}
                              >
                                {order.reference}
                              </Link>
                              {order.title}
                            </td>
                            <td className='p-3'>
                              {(order as unknown as { payer: string }).payer}
                            </td>
                            <td className='p-3'>
                              {
                                (order as unknown as { beneficiary: string })
                                  .beneficiary
                              }
                            </td>
                            <td className='p-3'>{order.category}</td>
                            <td className='p-3 font-bold'>
                              {money(order.total, order.currency)}
                            </td>
                            <td className='p-3 capitalize'>{order.status}</td>
                            <td className='p-3'>
                              {data.capabilities.approve &&
                                order.status === "paid" && (
                                  <button
                                    className='text-xs font-bold text-violet-700'
                                    onClick={() =>
                                      open("settlement", {
                                        id: String(order.id),
                                        fee: "0",
                                      })
                                    }
                                  >
                                    Record Settlement
                                  </button>
                                )}
                            </td>
                          </tr>
                        ))}
                      </tbody>
                    </table>
                  </div>
                  <footer className='flex items-center justify-between p-4 text-sm'>
                    <p>{data.total} orders</p>
                    <div className='flex gap-3'>
                      <button
                        disabled={page <= 1}
                        onClick={() => setPage(page - 1)}
                      >
                        ← Previous
                      </button>
                      <span>{page}</span>
                      <button
                        disabled={page * 20 >= data.total}
                        onClick={() => setPage(page + 1)}
                      >
                        Next →
                      </button>
                    </div>
                  </footer>
                </section>
              )}
              {tab === "plans" && (
                <section className='space-y-4'>
                  {data.capabilities.configure && (
                    <div className='flex gap-3'>
                      <button className={button} onClick={() => open("plan")}>
                        <Plus size={17} />
                        New Plan
                      </button>
                      <button className={button} onClick={() => open("price")}>
                        Add Price Version
                      </button>
                      <button
                        className={button}
                        onClick={() => open("presentation")}
                      >
                        Plan Display Settings
                      </button>
                    </div>
                  )}
                  {catalog.data?.plans.map((plan) => (
                    <article className='rounded-xl border p-5' key={plan.id}>
                      <div className='flex justify-between gap-3'>
                        <h2 className='text-lg font-bold'>
                          #{plan.id} {plan.name}
                        </h2>
                        {data.capabilities.configure && (
                          <button
                            className='text-sm font-bold text-violet-700'
                            disabled={busy}
                            onClick={() =>
                              run(() => publishPlan(plan.id, !plan.published))
                            }
                          >
                            {plan.published ? "Archive" : "Publish"}
                          </button>
                        )}
                      </div>
                      <p className='my-2 text-sm'>
                        {plan.audience} · {plan.features.join(", ")}
                      </p>
                      {plan.prices.map((price) => (
                        <div
                          key={price.id}
                          className='mt-2 flex justify-between rounded-lg bg-violet-50 p-3 text-sm'
                        >
                          <span>
                            #{price.id} {money(price.amount, price.currency)} /{" "}
                            {price.months} months · {price.eligibility}{" "}
                            {price.active ? "" : "(archived)"}
                          </span>
                          {price.active && data.capabilities.configure && (
                            <button
                              className='text-violet-700'
                              disabled={busy}
                              onClick={() =>
                                run(() =>
                                  financeAction(`prices/${price.id}/archive`),
                                )
                              }
                            >
                              Archive price
                            </button>
                          )}
                        </div>
                      ))}
                    </article>
                  ))}
                </section>
              )}
              {tab === "commissions" && (
                <section className='space-y-3'>
                  {data.capabilities.configure && (
                    <button
                      className={button}
                      onClick={() => open("commission")}
                    >
                      New Commission Rule
                    </button>
                  )}
                  <p className='text-sm'>
                    Historical orders retain their original commission. Default:{" "}
                    {data.settings.commission_bps / 100}%.
                  </p>
                  {catalog.data?.commissions.map((rule) => (
                    <p className='rounded-lg border p-4 text-sm' key={rule.id}>
                      {rule.scope_type} {rule.scope_id || ""} ·{" "}
                      {rule.basis_points / 100}% · Effective{" "}
                      {new Date(rule.effective_at).toLocaleString()}
                    </p>
                  ))}
                </section>
              )}
              {tab === "offerings" && (
                <section className='space-y-3'>
                  {data.capabilities.configure && (
                    <button className={button} onClick={() => open("offering")}>
                      Configure Existing Product
                    </button>
                  )}
                  <p className='text-xs text-slate-500'>
                    Payment does not override program admission, event capacity
                    or safeguarding rules.
                  </p>
                  {catalog.data?.offerings.map((row) => (
                    <p className='rounded-lg border p-4 text-sm' key={row.id}>
                      #{row.id} {row.title} · {money(row.amount, row.currency)}{" "}
                      · {row.published ? "Published" : "Draft"}
                    </p>
                  ))}
                </section>
              )}
              {tab === "requests" && (
                <section className='space-y-3'>
                  {data.requests.map((row) => (
                    <article className='rounded-xl border p-4' key={row.id}>
                      <h2 className='font-bold capitalize'>
                        #{row.id} {row.kind} · {money(row.amount, row.currency)}{" "}
                        · {row.status}
                      </h2>
                      <p className='my-2 text-sm'>{row.reason}</p>
                      {data.capabilities.approve && (
                        <div className='flex flex-wrap gap-2'>
                          {row.status === "requested" && (
                            <>
                              <button
                                className={button}
                                disabled={busy}
                                onClick={() =>
                                  run(() =>
                                    financeAction(`requests/${row.id}/approve`),
                                  )
                                }
                              >
                                Approve
                              </button>
                              <button
                                className={button}
                                disabled={busy}
                                onClick={() =>
                                  run(() =>
                                    financeAction(
                                      `requests/${row.id}/approve`,
                                      { reject: true },
                                    ),
                                  )
                                }
                              >
                                Reject
                              </button>
                            </>
                          )}
                          {row.status === "approved" &&
                            row.kind === "refund" && (
                              <button
                                className={button}
                                disabled={busy}
                                onClick={() =>
                                  run(() =>
                                    financeAction(`requests/${row.id}/refund`),
                                  )
                                }
                              >
                                Submit Approved Refund
                              </button>
                            )}
                          {row.status === "approved" &&
                            row.kind === "payout" && (
                              <button
                                className={button}
                                onClick={() =>
                                  open("complete-payout", {
                                    id: String(row.id),
                                  })
                                }
                              >
                                Record External Transfer
                              </button>
                            )}
                        </div>
                      )}
                    </article>
                  ))}
                  {!data.requests.length && <p>No requests.</p>}
                </section>
              )}
              {tab === "reconciliation" && (
                <section className='space-y-4'>
                  <h2 className='text-xl font-bold'>
                    Controlled Financial Reconciliation
                  </h2>
                  <p className='text-sm'>
                    Record evidence only after checking the provider settlement
                    or lawful external transfer. Approval is separate from
                    completion.
                  </p>
                  {data.capabilities.approve && (
                    <div className='flex flex-wrap gap-3'>
                      <button
                        className={button}
                        onClick={() => open("settlement")}
                      >
                        Record Settlement
                      </button>
                      <button
                        className={button}
                        onClick={() => open("relationship")}
                      >
                        Verify Responsible Payer
                      </button>
                      <button
                        className={button}
                        onClick={() => open("payout-method")}
                      >
                        Verify Payout Destination
                      </button>
                    </div>
                  )}
                  {data.capabilities.gateway && (
                    <div className='flex gap-3'>
                      <button
                        className={button}
                        disabled={busy}
                        onClick={() =>
                          run(() =>
                            financeAction("gateway", {
                              operation: "list_ipns",
                            }),
                          )
                        }
                      >
                        Registered IPNs
                      </button>
                      <button
                        className={button}
                        disabled={busy}
                        onClick={() =>
                          run(() =>
                            financeAction("gateway", {
                              operation: "register_ipn",
                            }),
                          )
                        }
                      >
                        Register Configured IPN
                      </button>
                    </div>
                  )}
                </section>
              )}
              {tab === "settings" && (
                <section className='rounded-xl border p-5'>
                  <h2 className='mb-4 text-xl font-bold'>Financial Policy</h2>
                  <form
                    className='grid gap-4 sm:grid-cols-2'
                    onSubmit={(event) => {
                      event.preventDefault();
                      const values = Object.fromEntries(
                        new FormData(event.currentTarget),
                      );
                      run(() =>
                        saveFinanceSettings(
                          Object.fromEntries(
                            Object.entries(values).map(([key, value]) => [
                              key,
                              Number(value),
                            ]),
                          ),
                        ),
                      );
                    }}
                  >
                    {Object.entries(data.settings).map(([key, value]) => (
                      <label className='text-sm font-bold capitalize' key={key}>
                        {key.replace(/_/g, " ")}
                        <input
                          name={key}
                          type='number'
                          min={0}
                          required
                          className='mt-2 block w-full rounded-lg border p-3 font-normal'
                          defaultValue={value}
                          disabled={!data.capabilities.configure}
                        />
                      </label>
                    ))}
                    {data.capabilities.configure && (
                      <button
                        className={`${button} sm:col-span-2`}
                        disabled={busy}
                      >
                        Save Policy
                      </button>
                    )}
                  </form>
                </section>
              )}
              {tab === "audit" && (
                <section className='space-y-3'>
                  <p className='text-xs text-slate-500'>
                    Latest 50 immutable financial audit entries.
                  </p>
                  {data.audits.map((row) => (
                    <p className='rounded-lg border p-3 text-sm' key={row.id}>
                      {row.action} · {row.target_type} #{row.target_id} · Actor{" "}
                      {row.actor_id || "System"}
                      <time className='ml-3 text-xs text-slate-500'>
                        {new Date(row.created_at).toLocaleString()}
                      </time>
                    </p>
                  ))}
                </section>
              )}
            </>
          )
        )}
        {error && !form && (
          <p role='alert' className='text-sm text-red-700'>
            {error}
          </p>
        )}
        {result && (
          <section className='rounded-xl border p-4'>
            <button
              className='float-right text-xs'
              onClick={() => setResult("")}
            >
              Dismiss
            </button>
            <pre className='overflow-auto whitespace-pre-wrap text-xs'>
              {result}
            </pre>
          </section>
        )}
      </div>
      <Dialog
        open={!!form}
        onOpenChange={(open) => {
          if (!busy && !open) setForm(null);
        }}
      >
        <DialogContent className='max-h-[90vh] overflow-y-auto'>
          <DialogHeader>
            <DialogTitle>{form && forms[form].title}</DialogTitle>
            <DialogDescription>
              Changes are permission checked and recorded in the financial audit
              log. Prices use integer minor units.
            </DialogDescription>
          </DialogHeader>
          <form
            className='space-y-3'
            onSubmit={(event) => {
              event.preventDefault();
              run(submit);
            }}
          >
            {form &&
              forms[form].fields.map((field) => (
                <label key={field.key} className='block text-sm font-bold'>
                  {field.label}
                  {field.options ? (
                    <select
                      className='mt-1 w-full rounded-lg border p-2 font-normal'
                      value={values[field.key] || ""}
                      required
                      onChange={(event) =>
                        setValues({
                          ...values,
                          [field.key]: event.target.value,
                        })
                      }
                    >
                      <option value=''>Select…</option>
                      {field.options.map((value) => (
                        <option key={value}>{value}</option>
                      ))}
                    </select>
                  ) : field.type === "textarea" ? (
                    <textarea
                      className='mt-1 h-28 w-full rounded-lg border p-2 text-xs font-normal'
                      value={values[field.key] || ""}
                      onChange={(event) =>
                        setValues({
                          ...values,
                          [field.key]: event.target.value,
                        })
                      }
                    />
                  ) : (
                    <input
                      type={field.type || "text"}
                      className='mt-1 w-full rounded-lg border p-2 font-normal'
                      value={values[field.key] || ""}
                      required={
                        ![
                          "seat_limit",
                          "scope_id",
                          "subtitle",
                          "badge",
                          "feature_labels",
                        ].includes(field.key)
                      }
                      maxLength={field.type ? undefined : 4000}
                      onChange={(event) =>
                        setValues({
                          ...values,
                          [field.key]: event.target.value,
                        })
                      }
                    />
                  )}
                </label>
              ))}
            {error && (
              <p role='alert' className='text-sm text-red-700'>
                {error}
              </p>
            )}
            <button
              className='w-full rounded-lg bg-violet-700 p-3 font-bold text-white disabled:opacity-40'
              disabled={busy}
            >
              {busy ? "Saving…" : "Save"}
            </button>
          </form>
        </DialogContent>
      </Dialog>
    </AdminWorkspace>
  );
}
