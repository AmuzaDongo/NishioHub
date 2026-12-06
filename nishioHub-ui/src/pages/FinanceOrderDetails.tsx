import { useState } from "react";
import { Link, useParams } from "react-router-dom";
import { useQuery } from "@tanstack/react-query";
import { MainLayout } from "@/components/layout/main-layout";
import { DashboardSkeleton } from "@/components/loaders/DashboardSkeleton";
import api from "@/lib/axios";
import { financeAction, money, type BillingOrder } from "@/lib/billing-api";
import { operationError } from "@/components/admin/dashboard-operations";
import { saveDownload } from "@/lib/achievements-api";
interface Details {
  order: BillingOrder;
  attempts: {
    id: number;
    reference: string;
    status: string;
    mode: string;
    tracking_id: string | null;
    provider_status: string | null;
    verified_at: string | null;
  }[];
  documents: { id: number; kind: string; reference: string }[];
  ledger: {
    id: number;
    reference: string;
    currency: string;
    kind: string;
    entries: {
      id: number;
      account: string;
      amount: number;
      owner_id: number | null;
    }[];
  }[];
  audits: { id: number; action: string; created_at: string }[];
}
export default function FinanceOrderDetails() {
  const { id } = useParams();
  const query = useQuery({
    queryKey: ["finance-order", id],
    queryFn: async () =>
      (await api.get<Details>(`/billing/admin/orders/${id}`)).data,
  });
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");
  const [tracking, setTracking] = useState<Record<number, string>>({});
  async function run(fn: () => Promise<unknown>) {
    if (busy) return;
    setBusy(true);
    try {
      await fn();
      await query.refetch();
    } catch (error) {
      setError(operationError(error));
    } finally {
      setBusy(false);
    }
  }
  const data = query.data;
  return (
    <MainLayout announcement={false}>
      <div className='mx-auto max-w-6xl space-y-5 p-6 py-10 text-[#19115f]'>
        <Link className='font-bold text-violet-700' to='/admin/finance'>
          ← Finance & Revenue
        </Link>
        <h1 className='text-3xl font-extrabold'>
          Financial Transaction Details
        </h1>
        {query.isPending ? (
          <DashboardSkeleton />
        ) : query.isError ? (
          <p role='alert'>{operationError(query.error)}</p>
        ) : (
          data && (
            <>
              <section className='rounded-xl border p-5'>
                <h2 className='text-xl font-bold'>{data.order.title}</h2>
                <p className='mt-2 text-sm'>
                  {data.order.reference} · {data.order.status} ·{" "}
                  {money(data.order.total, data.order.currency)}
                </p>
                <p className='mt-2 text-xs'>
                  Payer #{data.order.payer_id} · Beneficiary #
                  {data.order.beneficiary_id} · {data.order.source_type} #
                  {data.order.source_id}
                </p>
                <p className='mt-2 text-xs'>
                  Commission snapshot: {data.order.commission_bps / 100}% ·{" "}
                  {money(data.order.commission_amount, data.order.currency)}
                </p>
              </section>
              <section className='space-y-3 rounded-xl border p-5'>
                <h2 className='text-xl font-bold'>Payment Verification</h2>
                {data.attempts.map((attempt) => (
                  <article
                    className='rounded-lg bg-violet-50 p-4'
                    key={attempt.id}
                  >
                    <h3 className='font-bold'>{attempt.reference}</h3>
                    <p className='my-2 text-sm'>
                      {attempt.mode} · {attempt.status} ·{" "}
                      {attempt.provider_status || "Not verified"}
                    </p>
                    <p className='break-all text-xs'>
                      Tracking:{" "}
                      {attempt.tracking_id ||
                        "Not returned; requires reconciliation"}
                    </p>
                    <input
                      aria-label={`Reconcile tracking ID for ${attempt.reference}`}
                      className='mt-3 w-full rounded-lg border p-2 text-xs'
                      placeholder='Provider tracking ID from reconciliation'
                      value={tracking[attempt.id] || ""}
                      onChange={(event) =>
                        setTracking({
                          ...tracking,
                          [attempt.id]: event.target.value,
                        })
                      }
                    />
                    <button
                      className='mt-3 rounded-lg border bg-white px-4 py-2 text-sm font-bold text-violet-700'
                      disabled={
                        busy || (!attempt.tracking_id && !tracking[attempt.id])
                      }
                      onClick={() =>
                        run(() =>
                          financeAction(`payments/${attempt.id}/verify`, {
                            tracking_id: tracking[attempt.id] || undefined,
                          }),
                        )
                      }
                    >
                      Verify with Provider
                    </button>
                  </article>
                ))}
              </section>
              <section className='rounded-xl border p-5'>
                <h2 className='mb-4 text-xl font-bold'>Invoices & Receipts</h2>
                {data.documents.map((document) => (
                  <span key={document.id} className="mr-4 inline-flex flex-wrap gap-3">
                  <Link className="text-sm font-bold text-violet-700 underline" to={`/billing/orders/${id}/invoices/${document.id}`}>View {document.kind.replace('_', ' ')}</Link>
                  <button
                    className='mr-4 text-sm font-bold text-violet-700'
                    disabled={busy}
                    key={document.id}
                    onClick={() =>
                      run(async () => {
                        const response = await api.get<Blob>(
                          `/billing/admin/orders/${id}/documents/${document.id}`,
                          { responseType: "blob" },
                        );
                        saveDownload(
                          response.data,
                          document.reference + ".pdf",
                        );
                      })
                    }
                  >
                    {document.kind} PDF
                  </button></span>
                ))}
              </section>
              <section className='space-y-4 rounded-xl border p-5'>
                <h2 className='text-xl font-bold'>
                  Immutable Financial Ledger
                </h2>
                {data.ledger.map((transaction) => (
                  <article
                    className='rounded-xl border p-4'
                    key={transaction.id}
                  >
                    <h3 className='font-bold'>
                      {transaction.reference} · {transaction.kind}
                    </h3>
                    <div className='mt-3 space-y-2'>
                      {transaction.entries.map((entry) => (
                        <div
                          className='flex justify-between text-sm'
                          key={entry.id}
                        >
                          <span>
                            {entry.account.replace(/_/g, " ")}
                            {entry.owner_id && ` · Owner #${entry.owner_id}`}
                          </span>
                          <strong>
                            {money(entry.amount, transaction.currency)}
                          </strong>
                        </div>
                      ))}
                    </div>
                  </article>
                ))}
              </section>
              <section className='space-y-2 rounded-xl border p-5'>
                <h2 className='mb-4 text-xl font-bold'>Financial Audit</h2>
                {data.audits.map((audit) => (
                  <p key={audit.id} className='text-sm'>
                    {audit.action} ·{" "}
                    {new Date(audit.created_at).toLocaleString()}
                  </p>
                ))}
              </section>
            </>
          )
        )}
        {error && (
          <p className='text-red-700' role='alert'>
            {error}
          </p>
        )}
      </div>
    </MainLayout>
  );
}
