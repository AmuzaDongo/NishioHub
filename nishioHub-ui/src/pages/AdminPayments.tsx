import { useEffect, useRef, useState } from "react";
import { Link, Navigate } from "react-router-dom";
import { useQuery, useQueryClient } from "@tanstack/react-query";
import {
  Area,
  AreaChart,
  CartesianGrid,
  Cell,
  Pie,
  PieChart,
  ResponsiveContainer,
  Tooltip,
  XAxis,
  YAxis,
} from "recharts";
import {
  ArrowLeftRight,
  CheckCircle2,
  ChevronLeft,
  ChevronRight,
  CreditCard,
  Download,
  Eye,
  Layers,
  Plus,
  RefreshCw,
  Search,
  Users,
  XCircle,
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
import { useAuth } from "@/lib/auth-context";
import { hasRole, isPlatformAdmin } from "@/lib/utils";
import {
  getPayments,
  exportPayments,
  paymentReceipt,
  type PaymentFilters,
  type PaymentRow,
} from "@/lib/admin-payments-api";
import { financeAction, money } from "@/lib/billing-api";
import { parsePrice } from "@/lib/admin-plans-api";
import { saveDownload } from "@/lib/achievements-api";
import { operationError } from "@/components/admin/dashboard-operations";
import "./admin-plans.css";
const panel = "rounded-xl border border-[#dce4f2] bg-white/85 shadow-sm";
const button =
  "inline-flex min-h-10 items-center justify-center gap-2 rounded-lg border border-[#c6d3e8] bg-white px-4 py-2 text-sm font-semibold text-[#152445] hover:bg-blue-50 disabled:opacity-40";
const field =
  "h-10 rounded-lg border border-[#c6d3e8] bg-white px-3 text-sm text-[#152445]";
const colors = ["#075bff", "#56a2ff", "#8b5cf6", "#54c989", "#bac5da"];
export default function AdminPayments() {
  const { user, isLoading } = useAuth();
  const client = useQueryClient();
  const allowed =
    hasRole(user, "super_admin") ||
    !!user?.management_permissions?.includes("finance.read");
  const [search, setSearch] = useState("");
  const [q, setQ] = useState("");
  const [category, setCategory] = useState("");
  const [method, setMethod] = useState("");
  const [status, setStatus] = useState("");
  const [currency, setCurrency] = useState("UGX");
  const [mode, setMode] = useState("production");
  const [from, setFrom] = useState("");
  const [to, setTo] = useState("");
  const [page, setPage] = useState(1);
  const [size, setSize] = useState(10);
  const [busy, setBusy] = useState(false);
  const guard = useRef(false);
  const [settlement, setSettlement] = useState(false);
  const [orderId, setOrderId] = useState("");
  const [fee, setFee] = useState("0");
  const [evidence, setEvidence] = useState("");
  const [error, setError] = useState("");
  useEffect(() => {
    const timer = setTimeout(() => {
      setQ(search.trim());
      setPage(1);
    }, 300);
    return () => clearTimeout(timer);
  }, [search]);
  const filters: PaymentFilters = {
    q,
    category,
    method,
    status,
    currency,
    mode,
    from,
    to,
    page,
    per_page: size,
  };
  const query = useQuery({
    queryKey: ["admin-payments", filters, user?.id],
    queryFn: () => getPayments(filters),
    enabled: allowed,
  });
  const data = query.data;
  function reset() {
    setSearch("");
    setQ("");
    setCategory("");
    setMethod("");
    setStatus("");
    setCurrency("UGX");
    setMode("production");
    setFrom("");
    setTo("");
    setPage(1);
  }
  function change(setter: (value: string) => void, value: string) {
    setter(value);
    setPage(1);
  }
  async function run(action: () => Promise<void>) {
    if (guard.current) return;
    guard.current = true;
    setBusy(true);
    setError("");
    try {
      await action();
    } catch (error) {
      setError(operationError(error));
      toast.error(operationError(error));
    } finally {
      guard.current = false;
      setBusy(false);
    }
  }
  async function download(row: PaymentRow) {
    await run(async () =>
      saveDownload(
        await paymentReceipt(row),
        `${row.order_reference}-receipt.pdf`,
      ),
    );
  }
  if (isLoading)
    return (
      <div className='p-6'>
        <DashboardSkeleton />
      </div>
    );
  if (!user) return <Navigate to='/login' replace />;
  if (!isPlatformAdmin(user)) return <Navigate to='/' replace />;
  return (
    <AdminWorkspace
      active='payments'
      search={search}
      onSearch={setSearch}
      searchPlaceholder='Search payments, customers or references…'
    >
      <div className='space-y-5 text-[#0c1936]'>
        <div className='flex items-center gap-2 text-sm'>
          <Link to='/admin/finance'>Finance &amp; Payments</Link>
          <span>›</span>
          <strong>Payments</strong>
        </div>
        <header className='flex flex-wrap items-center justify-between gap-4'>
          <div>
            <h1 className='text-3xl font-extrabold'>Payments</h1>
            <p className='mt-1 text-sm'>
              View, manage and track platform payments and transactions.
            </p>
          </div>
          {allowed && (
            <div className='flex flex-wrap gap-2'>
              <ButtonLoader
                className={button}
                loading={busy}
                disabled={!data}
                onClick={() =>
                  run(async () =>
                    saveDownload(
                      await exportPayments(filters),
                      "nishiohub-payments.csv",
                    ),
                  )
                }
              >
                <Download size={17} />
                Export CSV
              </ButtonLoader>
              <Link className={button} to='/admin/finance?tab=reconciliation'>
                <ArrowLeftRight size={17} />
                Reconcile
              </Link>
              {data?.capabilities.approve && (
                <button
                  className={`${button} !border-blue-600 !bg-blue-600 !text-white`}
                  onClick={() => {
                    setError("");
                    setSettlement(true);
                  }}
                >
                  <Plus size={17} />
                  Record Settlement
                </button>
              )}
            </div>
          )}
        </header>
        {!allowed ? (
          <section className={`${panel} p-6`}>
            Your account needs Finance Read permission. Ask a super admin to
            grant access in Users &amp; Roles.
          </section>
        ) : (
          <>
            <section className='flex flex-wrap items-center gap-3 text-sm'>
              <label>
                Currency{" "}
                <select
                  aria-label='Payment currency'
                  className={field}
                  value={currency}
                  onChange={(e) => change(setCurrency, e.target.value)}
                >
                  {["UGX", "USD", "EUR", "GBP", "KES", "TZS"].map((value) => (
                    <option key={value}>{value}</option>
                  ))}
                </select>
              </label>
              <label>
                Environment{" "}
                <select
                  aria-label='Payment environment'
                  className={field}
                  value={mode}
                  onChange={(e) => change(setMode, e.target.value)}
                >
                  <option value='production'>Production</option>
                  <option value='sandbox'>Sandbox</option>
                </select>
              </label>
              <span className='text-xs text-slate-500'>
                Totals use the selected filters and currency. Sandbox payments
                are test records.
              </span>
            </section>
            {query.isPending ? (
              <DashboardSkeleton />
            ) : query.isError ? (
              <section role='alert' className={`${panel} p-6`}>
                {operationError(query.error)}
                <button
                  className={`${button} ml-3`}
                  onClick={() => query.refetch()}
                >
                  Retry
                </button>
              </section>
            ) : (
              data && (
                <>
                  <div className='grid gap-3 sm:grid-cols-2 xl:grid-cols-5'>
                    {[
                      {
                        label: "Total Collections",
                        value: money(data.stats.collections, currency),
                        Icon: CreditCard,
                        color: "bg-blue-50 text-blue-600",
                      },
                      {
                        label: "Platform Revenue",
                        value: money(data.stats.revenue, currency),
                        Icon: Layers,
                        color: "bg-blue-50 text-blue-600",
                      },
                      {
                        label: "Mentor Earnings",
                        value: money(data.stats.mentor_earnings, currency),
                        Icon: Users,
                        color: "bg-blue-50 text-blue-600",
                      },
                      {
                        label: "Successful Payments",
                        value: data.stats.successful.toLocaleString(),
                        Icon: CheckCircle2,
                        color: "bg-green-50 text-green-600",
                      },
                      {
                        label: "Failed Payments",
                        value: data.stats.failed.toLocaleString(),
                        Icon: XCircle,
                        color: "bg-rose-50 text-rose-600",
                      },
                    ].map(({ label, value, Icon, color }) => (
                      <article
                        className={`${panel} flex items-start gap-3 p-4`}
                        key={label}
                      >
                        <span className={`rounded-full p-3 ${color}`}>
                          <Icon size={25} />
                        </span>
                        <div className='min-w-0'>
                          <p className='text-xs'>{label}</p>
                          <strong className='mt-2 block break-words text-lg font-extrabold'>
                            {value}
                          </strong>
                          <p className='mt-1 text-[11px] text-slate-500'>
                            {label === "Successful Payments" ||
                            label === "Failed Payments"
                              ? `${data.stats.total ? (((label === "Successful Payments" ? data.stats.successful : data.stats.failed) / data.stats.total) * 100).toFixed(1) : "0"}% of attempts`
                              : label === "Total Collections"
                                ? "Verified paid orders"
                                : "Posted ledger amounts"}
                          </p>
                        </div>
                      </article>
                    ))}
                  </div>
                  <div className='grid gap-4 xl:grid-cols-[1.45fr_1fr]'>
                    <section className={`${panel} min-w-0 p-5`}>
                      <h2 className='font-bold'>Payment Collections</h2>
                      <strong className='mt-1 block text-xl'>
                        {money(data.stats.collections, currency)}
                      </strong>
                      {data.trend.length ? (
                        <div
                          className='mt-4 h-52'
                          role='img'
                          aria-label='Verified payment collections by day'
                        >
                          <ResponsiveContainer width='100%' height='100%'>
                            <AreaChart data={data.trend}>
                              <defs>
                                <linearGradient
                                  id='payment-area'
                                  x1='0'
                                  y1='0'
                                  x2='0'
                                  y2='1'
                                >
                                  <stop
                                    offset='0%'
                                    stopColor='#1675ff'
                                    stopOpacity={0.5}
                                  />
                                  <stop
                                    offset='100%'
                                    stopColor='#1675ff'
                                    stopOpacity={0.04}
                                  />
                                </linearGradient>
                              </defs>
                              <CartesianGrid
                                vertical={false}
                                stroke='#e6ecf6'
                              />
                              <XAxis
                                dataKey='date'
                                tick={{ fontSize: 10 }}
                                tickFormatter={(value) =>
                                  new Date(
                                    `${value}T12:00:00`,
                                  ).toLocaleDateString("en-UG", {
                                    month: "short",
                                    day: "numeric",
                                  })
                                }
                              />
                              <YAxis
                                tick={{ fontSize: 10 }}
                                width={65}
                                tickFormatter={(value) =>
                                  new Intl.NumberFormat("en", {
                                    notation: "compact",
                                  }).format(
                                    value / (currency === "UGX" ? 1 : 100),
                                  )
                                }
                              />
                              <Tooltip
                                formatter={(value) =>
                                  money(Number(value), currency)
                                }
                              />
                              <Area
                                type='monotone'
                                dataKey='amount'
                                name='Collections'
                                stroke='#0863ff'
                                fill='url(#payment-area)'
                                strokeWidth={2}
                              />
                            </AreaChart>
                          </ResponsiveContainer>
                        </div>
                      ) : (
                        <p className='grid h-52 place-items-center text-sm text-slate-500'>
                          No verified collections for these filters.
                        </p>
                      )}
                    </section>
                    <section className={`${panel} min-w-0 p-5`}>
                      <h2 className='font-bold'>Payments by Method</h2>
                      {data.methods.length ? (
                        <div className='mt-3 flex flex-wrap items-center gap-3'>
                          <div
                            className='relative h-52 w-48 flex-shrink-0'
                            role='img'
                            aria-label='Payment attempts by method'
                          >
                            <ResponsiveContainer width='100%' height='100%'>
                              <PieChart>
                                <Pie
                                  data={data.methods}
                                  dataKey='count'
                                  nameKey='name'
                                  innerRadius={65}
                                  outerRadius={89}
                                  paddingAngle={1}
                                >
                                  {data.methods.map((row, index) => (
                                    <Cell
                                      key={row.name}
                                      fill={colors[index % colors.length]}
                                    />
                                  ))}
                                </Pie>
                                <Tooltip />
                              </PieChart>
                            </ResponsiveContainer>
                            <div className='pointer-events-none absolute inset-0 grid place-content-center text-center'>
                              <strong className='text-2xl'>
                                {data.stats.total.toLocaleString()}
                              </strong>
                              <span className='text-xs'>Transactions</span>
                            </div>
                          </div>
                          <ul className='min-w-36 flex-1 text-xs'>
                            {data.methods.map((row, index) => (
                              <li
                                key={row.name}
                                className='flex items-center gap-2 border-b border-slate-100 py-3'
                              >
                                <span
                                  className='size-3 rounded-full'
                                  style={{
                                    background: colors[index % colors.length],
                                  }}
                                />
                                <span className='flex-1'>{row.name}</span>
                                <strong>
                                  {(
                                    (row.count / data.stats.total) *
                                    100
                                  ).toFixed(1)}
                                  %
                                </strong>
                              </li>
                            ))}
                          </ul>
                        </div>
                      ) : (
                        <p className='grid h-52 place-items-center text-sm text-slate-500'>
                          No transactions yet.
                        </p>
                      )}
                    </section>
                  </div>
                </>
              )
            )}
            <section className={`${panel} overflow-hidden`}>
              <div className='flex flex-wrap gap-3 p-3'>
                <label
                  className={`${field} flex min-w-56 flex-1 items-center gap-2`}
                >
                  <Search size={17} />
                  <input
                    aria-label='Search payments'
                    className='w-full bg-transparent outline-none'
                    placeholder='Search by name, email, order or reference…'
                    value={search}
                    onChange={(e) => setSearch(e.target.value)}
                  />
                </label>
                {[
                  {
                    label: "Service",
                    value: category,
                    set: setCategory,
                    options: data?.filters.categories || [],
                  },
                  {
                    label: "Payment method",
                    value: method,
                    set: setMethod,
                    options: data?.filters.methods || [],
                  },
                  {
                    label: "Payment status",
                    value: status,
                    set: setStatus,
                    options: [
                      "created",
                      "submitting",
                      "pending",
                      "completed",
                      "failed",
                      "reversed",
                      "invalid",
                      "uncertain",
                    ],
                  },
                ].map((control) => (
                  <select
                    aria-label={control.label}
                    key={control.label}
                    className={field}
                    value={control.value}
                    onChange={(e) => change(control.set, e.target.value)}
                  >
                    <option value=''>All {control.label.toLowerCase()}s</option>
                    {control.options.map((value) => (
                      <option key={value}>{value}</option>
                    ))}
                  </select>
                ))}
                <label className='text-xs'>
                  From{" "}
                  <input
                    className={field}
                    aria-label='Payments from date'
                    type='date'
                    value={from}
                    onChange={(e) => change(setFrom, e.target.value)}
                  />
                </label>
                <label className='text-xs'>
                  To{" "}
                  <input
                    className={field}
                    aria-label='Payments to date'
                    type='date'
                    value={to}
                    onChange={(e) => change(setTo, e.target.value)}
                  />
                </label>
                <button className={button} onClick={reset}>
                  <RefreshCw size={15} />
                  Reset
                </button>
              </div>
              {data && !query.isError && (
                <>
                  <div className='overflow-x-auto'>
                    <table className='w-full min-w-[950px] text-left text-xs'>
                      <thead className='border-y bg-[#f2f5fc]'>
                        <tr>
                          {[
                            "Transaction #",
                            "Customer",
                            "Service / Description",
                            `Amount (${currency})`,
                            "Payment Method",
                            "Date & Time",
                            "Status",
                            "Actions",
                          ].map((title) => (
                            <th className='px-4 py-3' key={title}>
                              {title}
                            </th>
                          ))}
                        </tr>
                      </thead>
                      <tbody>
                        {data.items.map((row) => (
                          <tr
                            key={row.id}
                            className='border-b border-[#e1e7f2] hover:bg-blue-50/40'
                          >
                            <td className='px-4 py-4'>
                              <Link
                                className='font-semibold text-blue-600 underline'
                                to={`/admin/finance/orders/${row.order_id}`}
                              >
                                {row.reference}
                              </Link>
                              <small className='mt-1 block text-slate-500'>
                                {row.order_reference}
                              </small>
                            </td>
                            <td className='px-4 py-4'>
                              <strong className='block'>{row.customer}</strong>
                              <span className='text-slate-500'>
                                {row.email}
                              </span>
                            </td>
                            <td className='px-4 py-4'>
                              <strong className='block'>{row.title}</strong>
                              <span className='capitalize text-slate-500'>
                                {row.category}
                              </span>
                            </td>
                            <td className='px-4 py-4 font-bold'>
                              {money(row.amount, row.currency)}
                            </td>
                            <td className='px-4 py-4'>
                              {row.method || "Not provided"}
                            </td>
                            <td className='px-4 py-4'>
                              {new Date(row.created_at).toLocaleString()}
                            </td>
                            <td className='px-4 py-4'>
                              <span
                                className={`rounded-lg px-2 py-1 font-semibold capitalize ${row.status === "completed" ? "bg-green-100 text-green-800" : ["failed", "invalid"].includes(row.status) ? "bg-red-100 text-red-800" : "bg-blue-100 text-blue-800"}`}
                              >
                                {row.status}
                              </span>
                            </td>
                            <td className='px-4 py-4'>
                              <div className='flex gap-3'>
                                <Link
                                  title='View payment details'
                                  aria-label={`View ${row.reference}`}
                                  to={`/admin/finance/orders/${row.order_id}`}
                                >
                                  <Eye size={17} />
                                </Link>
                                {row.receipt && (
                                  <button
                                    disabled={busy}
                                    aria-label={`Download receipt for ${row.reference}`}
                                    onClick={() => download(row)}
                                  >
                                    <Download size={17} />
                                  </button>
                                )}
                              </div>
                            </td>
                          </tr>
                        ))}
                      </tbody>
                    </table>
                    {!data.items.length && (
                      <p className='p-10 text-center text-sm text-slate-500'>
                        No payments match these filters.
                      </p>
                    )}
                  </div>
                  <footer className='flex flex-wrap items-center justify-between gap-3 p-4 text-sm'>
                    <p>
                      Showing {data.meta.total ? (page - 1) * size + 1 : 0}–
                      {Math.min(page * size, data.meta.total)} of{" "}
                      {data.meta.total.toLocaleString()} payments
                    </p>
                    <div className='flex items-center gap-3'>
                      <label>
                        Rows per page{" "}
                        <select
                          className={field}
                          value={size}
                          onChange={(e) => {
                            setSize(Number(e.target.value));
                            setPage(1);
                          }}
                        >
                          {[5, 10, 20, 50].map((value) => (
                            <option key={value}>{value}</option>
                          ))}
                        </select>
                      </label>
                      <button
                        className={button}
                        aria-label='Previous page'
                        disabled={page <= 1}
                        onClick={() => setPage(page - 1)}
                      >
                        <ChevronLeft size={17} />
                      </button>
                      <span>
                        {page} /{" "}
                        {Math.max(1, Math.ceil(data.meta.total / size))}
                      </span>
                      <button
                        className={button}
                        aria-label='Next page'
                        disabled={page * size >= data.meta.total}
                        onClick={() => setPage(page + 1)}
                      >
                        <ChevronRight size={17} />
                      </button>
                    </div>
                  </footer>
                </>
              )}
            </section>
          </>
        )}
        {error && !settlement && (
          <p role='alert' className='text-sm text-red-700'>
            {error}
          </p>
        )}
      </div>
      <Dialog
        open={settlement}
        onOpenChange={(open) => {
          if (!busy) setSettlement(open);
        }}
      >
        <DialogContent>
          <DialogHeader>
            <DialogTitle>Record Verified Settlement</DialogTitle>
            <DialogDescription>
              Use an already paid order and the provider settlement evidence.
              This records reconciliation after funds have settled.
            </DialogDescription>
          </DialogHeader>
          <form
            className='space-y-4'
            onSubmit={(e) => {
              e.preventDefault();
              run(async () => {
                await financeAction(`orders/${orderId}/settlement`, {
                  fee: parsePrice(fee, currency),
                  currency,
                  evidence_reference: evidence,
                });
                await Promise.all([
                  client.invalidateQueries({ queryKey: ["admin-payments"] }),
                  client.invalidateQueries({ queryKey: ["admin-finance"] }),
                ]);
                setSettlement(false);
                setOrderId("");
                setEvidence("");
                setFee("0");
                toast.success("Settlement recorded");
              });
            }}
          >
            <label className='block text-sm'>
              Paid Order ID
              <input
                className={`${field} mt-1 w-full`}
                required
                type='number'
                min='1'
                step='1'
                value={orderId}
                onChange={(e) => setOrderId(e.target.value)}
              />
            </label>
            <label className='block text-sm'>
              Provider Fee ({currency}; must match the order currency)
              <input
                className={`${field} mt-1 w-full`}
                required
                inputMode='decimal'
                value={fee}
                onChange={(e) => setFee(e.target.value)}
              />
            </label>
            <label className='block text-sm'>
              Settlement Evidence Reference
              <input
                className={`${field} mt-1 w-full`}
                minLength={5}
                maxLength={200}
                required
                value={evidence}
                onChange={(e) => setEvidence(e.target.value)}
              />
            </label>
            {error && (
              <p role='alert' className='text-sm text-red-700'>
                {error}
              </p>
            )}
            <ButtonLoader
              className={`${button} w-full !bg-blue-600 !text-white`}
              loading={busy}
              loadingText='Recording…'
            >
              Record Settlement
            </ButtonLoader>
          </form>
        </DialogContent>
      </Dialog>
    </AdminWorkspace>
  );
}
