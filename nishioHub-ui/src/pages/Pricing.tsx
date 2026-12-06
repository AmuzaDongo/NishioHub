import { useRef, useState } from "react";
import { Link, useNavigate, useSearchParams } from "react-router-dom";
import { useQuery } from "@tanstack/react-query";
import {
  ArrowRight,
  BookOpen,
  BriefcaseBusiness,
  CalendarDays,
  ChartNoAxesCombined,
  Check,
  CheckCircle2,
  ChevronRight,
  CircleDollarSign,
  Crown,
  GraduationCap,
  Layers,
  Medal,
  ShieldCheck,
  Sprout,
  Tag,
  Users,
  Zap,
} from "lucide-react";
import { toast } from "sonner";
import { MainLayout } from "@/components/layout/main-layout";
import { Skeleton } from "@/components/ui/skeleton";
import { useAuth } from "@/lib/auth-context";
import {
  plans,
  createOrder,
  type BillingPlan,
  type BillingPrice,
} from "@/lib/billing-api";
import {
  annualSavings,
  featureLabel,
  learnerLabels,
  pricingMoney,
  selectPlanPrice,
} from "@/lib/pricing-display";
import { hasRole } from "@/lib/utils";
import { operationError } from "@/components/admin/dashboard-operations";
const audiences = [
  { key: "individual", label: "Individual Plans" },
  { key: "institutions", label: "Schools & Institutions" },
  { key: "organizations", label: "Organizations" },
] as const;
type Audience = (typeof audiences)[number]["key"];
const outline =
  "inline-flex items-center justify-center gap-2 rounded-lg border border-violet-600 px-5 py-2.5 text-sm font-bold text-violet-700 transition hover:bg-violet-50 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-violet-500 focus-visible:ring-offset-2 disabled:opacity-50";
const headings: Record<Audience, { title: string; description: string }> = {
  individual: {
    title: "Individual Membership Plans",
    description: "Choose a plan that fits your learning and career journey.",
  },
  institutions: {
    title: "School & Institutional Plans",
    description:
      "Bring structured mentorship and learning opportunities to your learners.",
  },
  organizations: {
    title: "Organization & Corporate Plans",
    description:
      "Support your team and expand your impact through learning and mentorship.",
  },
};
function PlanSkeleton() {
  return (
    <div
      className='rounded-2xl border border-violet-100 bg-violet-50/40 p-5'
      aria-hidden='true'
    >
      <div className='mb-6 flex gap-3'>
        <Skeleton className='size-14 rounded-xl' />
        <div className='flex-1 space-y-3'>
          <Skeleton className='h-6 w-1/2' />
          <Skeleton className='h-3 w-4/5' />
        </div>
      </div>
      <Skeleton className='mb-7 h-10 w-3/4' />
      <div className='space-y-4 border-t border-violet-100 pt-5'>
        {[1, 2, 3, 4, 5].map((value) => (
          <Skeleton className='h-4 w-full' key={value} />
        ))}
      </div>
      <Skeleton className='mt-8 h-11 w-full rounded-lg' />
    </div>
  );
}
function periodLabel(months: number) {
  return months === 1 ? "month" : months === 12 ? "year" : `${months} months`;
}
function PlanCard({
  plan,
  price,
  monthly,
  annual,
  featured,
  busy,
  preparing,
  onChoose,
}: {
  plan: BillingPlan;
  price?: BillingPrice;
  monthly?: BillingPrice;
  annual?: BillingPrice;
  featured: boolean;
  busy: boolean;
  preparing: boolean;
  onChoose: () => void;
}) {
  const free = price?.amount === 0 || plan.presentation?.tone === "free";
  const Icon = free ? Sprout : featured ? Crown : Zap;
  const savings = annualSavings(monthly, annual);
  const personal = plan.audience === "individual";
  return (
    <article
      className={`relative flex h-full flex-col rounded-2xl border p-5 shadow-sm sm:p-6 ${featured ? "border-violet-600 bg-gradient-to-br from-violet-600 via-[#650acf] to-[#39009c] text-white" : "border-violet-100 bg-gradient-to-br from-white to-[#f5f0ff] text-[#141044]"}`}
    >
      {plan.presentation?.badge && (
        <span
          className={`absolute right-4 top-3 rounded-full px-3 py-1 text-[10px] font-bold ${featured ? "bg-amber-300 text-[#141044]" : "bg-violet-100 text-violet-800"}`}
        >
          {plan.presentation.badge}
        </span>
      )}
      <div className='flex items-center gap-3'>
        <span
          className={`grid size-14 shrink-0 place-items-center rounded-xl ${free ? "bg-green-50 text-green-700" : featured ? "bg-gradient-to-br from-yellow-100 to-amber-300 text-[#19115f]" : "bg-violet-100 text-violet-600"}`}
        >
          <Icon size={30} strokeWidth={1.7} />
        </span>
        <div>
          <h3 className='text-2xl font-extrabold tracking-tight'>
            {plan.name.replace(/^NishioHub\s+/i, "")}
          </h3>
          {plan.presentation?.subtitle && (
            <p className='mt-1 text-xs leading-relaxed'>
              {plan.presentation.subtitle}
            </p>
          )}
        </div>
      </div>
      <div className='mb-5 mt-6 min-h-[64px]'>
        {price ? (
          <>
            <p className='flex flex-wrap items-baseline gap-x-1.5'>
              <strong className='text-2xl font-extrabold lg:text-[28px] tracking-tight'>
                {pricingMoney(price.amount, price.currency)}
              </strong>
              <span className='text-xs font-semibold'>
                /{periodLabel(price.months)}
              </span>
            </p>
            {price.months === 1 && annual && annual.amount > 0 && (
              <p className='mt-2 flex flex-wrap items-center gap-3 text-xs'>
                {pricingMoney(annual.amount, annual.currency)} / year
                {savings && (
                  <span className='rounded-full bg-green-100 px-2 py-0.5 text-[10px] font-bold text-green-800'>
                    Save {savings}%
                  </span>
                )}
              </p>
            )}
            {price.months === 12 && savings && (
              <p className='mt-2 text-xs'>
                Save {savings}% compared with monthly billing
              </p>
            )}
          </>
        ) : (
          <>
            <strong className='text-2xl font-extrabold'>Let’s talk</strong>
            <p className='mt-2 text-xs'>
              Ask about a suitable billing arrangement
            </p>
          </>
        )}
        {plan.seat_limit && (
          <p className='mt-2 text-xs'>
            Up to {plan.seat_limit.toLocaleString()} learners
          </p>
        )}
      </div>
      <ul
        className={`mb-6 flex-1 space-y-3 border-t pt-5 ${featured ? "border-white/25" : "border-violet-100"}`}
      >
        {plan.features.map((feature) => (
          <li
            key={feature}
            className='flex items-start gap-2.5 text-xs leading-relaxed'
          >
            <Check
              className={`mt-0.5 shrink-0 ${featured ? "text-white" : "text-green-600"}`}
              size={17}
            />
            <span>{featureLabel(plan, feature)}</span>
          </li>
        ))}
        {!plan.features.length && (
          <li className='text-sm opacity-75'>Contact us for plan details.</li>
        )}
      </ul>
      {personal && price ? (
        <button
          type='button'
          className={`inline-flex min-h-11 w-full items-center justify-center gap-2 rounded-lg px-3 py-2.5 text-sm font-extrabold transition focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-amber-400 focus-visible:ring-offset-2 disabled:opacity-50 ${featured ? "border border-amber-300 bg-gradient-to-r from-amber-300 to-yellow-400 text-[#100a31] hover:brightness-105" : "border border-violet-600 bg-white text-violet-700 hover:bg-violet-50"}`}
          disabled={busy}
          onClick={onChoose}
        >
          {preparing
            ? "Preparing…"
            : price.amount === 0
              ? "Get Started Free"
              : `Choose ${plan.name.replace(/^NishioHub\s+/i, "")}`}
          {featured && !preparing && <ArrowRight size={18} />}
        </button>
      ) : (
        <Link
          className={`${outline} ${featured ? "!border-white !text-white hover:!bg-white/10" : "bg-white"}`}
          to='/partner-with-us'
        >
          {personal ? "Contact Us" : "Discuss This Plan"}
          <ArrowRight size={17} />
        </Link>
      )}
    </article>
  );
}
export default function Pricing() {
  const query = useQuery({
    queryKey: ["billing-plans"],
    queryFn: plans,
    staleTime: 30000,
    refetchInterval: 30000,
  });
  const [params, setParams] = useSearchParams();
  const raw = params.get("audience");
  const audience: Audience =
    raw === "institutions" || raw === "organizations" ? raw : "individual";
  const months = params.get("billing") === "annual" ? 12 : 1;
  const currency = params.get("currency") || "UGX";
  const [preparing, setPreparing] = useState<number | null>(null);
  const pending = useRef(false);
  const requestKeys = useRef(new Map<number, string>());
  const { user } = useAuth();
  const canConfigure=hasRole(user,"super_admin")||!!user?.management_permissions?.includes("finance.configure");
  const navigate = useNavigate();
  const section = useRef<HTMLElement>(null);
  const catalog = query.data?.plans ?? [];
  const selectedPlans = catalog.filter((plan) =>
    audience === "individual"
      ? plan.audience === "individual"
      : audience === "institutions"
        ? ["school", "university"].includes(plan.audience)
        : plan.audience === "organization",
  );
  const currencies = [...new Set([
    ...selectedPlans.flatMap(plan=>plan.prices.map(price=>price.currency)),
    ...(query.data?.learner_pricing??[]).map(rate=>rate.currency),
    ...(query.data?.paid_services??[]).map(service=>service.currency),
  ])];
  const activeCurrency = currencies.includes(currency)
    ? currency
    : currencies[0] || "UGX";
  const visiblePlans = selectedPlans.filter(
    (plan) =>
      !plan.prices.some((price) => price.eligibility === "all") ||
      plan.prices.some(
        (price) =>
          price.eligibility === "all" && price.currency === activeCurrency,
      ),
  );
  const maxSavings = visiblePlans.reduce(
    (saving, plan) =>
      Math.max(
        saving,
        annualSavings(
          selectPlanPrice(plan, 1, activeCurrency),
          selectPlanPrice(plan, 12, activeCurrency),
        ) ?? 0,
      ),
    0,
  );
  function changeAudience(next: Audience) {
    setParams(
      (previous) => {
        const updated = new URLSearchParams(previous);
        if (next === "individual") updated.delete("audience");
        else updated.set("audience", next);
        return updated;
      },
      { replace: true },
    );
  }
  function switchBilling(value: number) {
    setParams(
      (previous) => {
        const updated = new URLSearchParams(previous);
        if (value === 12) updated.set("billing", "annual");
        else updated.delete("billing");
        return updated;
      },
      { replace: true },
    );
  }
  async function purchase(plan: BillingPlan, price: BillingPrice) {
    if (price.amount === 0) {
      navigate(user ? "/dashboard" : "/register");
      return;
    }
    if (!user) {
      const returnTo='/pricing'+(params.size?'?'+params.toString():'');
      navigate(`/login?return_to=${encodeURIComponent(returnTo)}`);
      return;
    }
    if (pending.current) return;
    pending.current = true;
    setPreparing(price.id);
    const key = requestKeys.current.get(price.id) || crypto.randomUUID();
    requestKeys.current.set(price.id, key);
    try {
      const order = await createOrder("membership", price.id, key);
      navigate(`/checkout/${order.id}`);
    } catch (error) {
      toast.error(operationError(error));
      query.refetch();
    } finally {
      pending.current = false;
      setPreparing(null);
    }
  }
  const rates = query.data?.learner_pricing ?? [];
  const paidServices = query.data?.paid_services ?? [];
  const highlights = [
    {
      Icon: Users,
      title: "Flexible & Affordable",
      description: "Plans for students, professionals and institutions.",
    },
    {
      Icon: ShieldCheck,
      title: "Verified Mentors",
      description: "Discover experienced mentors and trusted guidance.",
    },
    {
      Icon: ChartNoAxesCombined,
      title: "Real Growth",
      description: "Build practical skills for learning, work and life.",
    },
    {
      Icon: Medal,
      title: "Recognised Learning",
      description: "Celebrate your learning milestones and progress.",
    },
  ];
  return (
    <MainLayout
      announcement={false}
      onSearch={() =>
        section.current?.scrollIntoView({ behavior: "auto", block: "start" })
      }
      searchLabel='Explore membership plans'
    >
      <div className='bg-[#fefeff] text-[#120d3c]'>
        <section className='relative isolate overflow-hidden bg-[#281052] text-white'>
          <img
            src='/images/home/mentorship-hero.webp'
            alt='Learners and a mentor learning together'
            className='absolute inset-y-0 right-0 -z-10 h-full w-full object-cover object-center opacity-25 md:w-[52%] md:opacity-100'
          />
          <div className='absolute inset-y-0 left-0 -z-10 hidden w-[60%] bg-yellow-400 [clip-path:polygon(0_0,100%_0,87%_100%,0_100%)] md:block' />
          <div className='absolute inset-y-0 left-0 -z-10 w-full bg-gradient-to-br from-[#6020be]/80 via-[#6313c7]/85 to-[#24104b]/95 md:w-[58.6%] md:from-[#7b20dd] md:via-[#5710b6] md:to-[#291052] md:[clip-path:polygon(0_0,100%_0,88%_100%,0_100%)]' />
          <div className='mx-auto max-w-[1240px] px-5 py-7 sm:px-8 lg:py-8'>
            <div className='max-w-2xl md:max-w-[54%]'>
              <span className='inline-flex items-center gap-2 rounded-full border border-white/15 bg-white/15 px-3 py-1 text-xs font-semibold'>
                <CircleDollarSign size={15} />
                Pricing
              </span>
              <h1 className='mt-3 text-3xl font-extrabold leading-[1.08] tracking-tight sm:text-4xl'>
                Plans for <span className='text-yellow-400'>Every</span>{" "}
                Learner,
                <br className='hidden sm:block' /> Mentor and Institution
              </h1>
              <p className='mt-4 max-w-lg text-sm leading-relaxed'>
                Affordable, flexible and impactful plans to help you learn,
                mentor, rise and grow with NishioHub.
              </p>
              <div className='mt-5 flex flex-wrap gap-x-5 gap-y-3 text-[10px] font-medium'>
                {[
                  "Learn at your pace",
                  "Connect with mentors",
                  "Build real skills",
                  "Grow your future",
                ].map((text) => (
                  <span key={text} className='inline-flex items-center gap-1.5'>
                    <CheckCircle2 size={17} />
                    {text}
                  </span>
                ))}
              </div>
            </div>
          </div>
        </section>
        <div className='mx-auto max-w-[1240px] px-5 pb-8 pt-4 sm:px-8'>
          <div
            role='tablist'
            aria-label='Plan audience'
            className='mx-auto flex w-fit max-w-full rounded-full border border-violet-200 bg-violet-50/50 p-1'
          >
            {audiences.map((item, index) => (
              <button
                key={item.key}
                id={`pricing-tab-${item.key}`}
                role='tab'
                aria-selected={audience === item.key}
                aria-controls='pricing-plan-panel'
                tabIndex={audience === item.key ? 0 : -1}
                className={`rounded-full px-3 py-2.5 text-[11px] font-semibold transition sm:px-6 sm:text-xs ${audience === item.key ? "bg-gradient-to-b from-violet-600 to-violet-800 text-white shadow-md shadow-violet-200" : "text-[#19115f] hover:bg-violet-100"}`}
                onClick={() => changeAudience(item.key)}
                onKeyDown={(event) => {
                  let next = index;
                  if (event.key === "ArrowRight")
                    next = (index + 1) % audiences.length;
                  else if (event.key === "ArrowLeft")
                    next = (index + audiences.length - 1) % audiences.length;
                  else if (event.key === "Home") next = 0;
                  else if (event.key === "End") next = audiences.length - 1;
                  else return;
                  event.preventDefault();
                  changeAudience(audiences[next].key);
                  document
                    .getElementById(`pricing-tab-${audiences[next].key}`)
                    ?.focus();
                }}
              >
                {item.label}
              </button>
            ))}
          </div>
          <section
            ref={section}
            id='pricing-plan-panel'
            role='tabpanel'
            aria-labelledby={`pricing-tab-${audience}`}
            className='scroll-mt-6 pt-5'
          >
            <div className='mb-5 flex flex-wrap items-center justify-between gap-4'>
              <div>
                <h2 className='flex items-center gap-3 text-2xl font-extrabold tracking-tight'>
                  <span className='h-1 w-8 shrink-0 rounded-full bg-violet-700' />
                  {headings[audience].title}
                </h2>
                <p className='ml-11 mt-2 text-sm'>
                  {headings[audience].description}
                </p>
              </div>
              <div className='flex flex-wrap items-center gap-3'>
                {currencies.length > 1 && (
                  <label className='sr-only' htmlFor='pricing-currency'>
                    Currency
                  </label>
                )}
                {currencies.length > 1 && (
                  <select
                    id='pricing-currency'
                    value={activeCurrency}
                    onChange={(event) => {
                      const currency=event.target.value;
                      setParams(previous=>{const updated=new URLSearchParams(previous);updated.set('currency',currency);return updated},{replace:true});
                    }}
                    className='h-9 rounded-lg border border-violet-200 bg-white px-2 text-xs'
                  >
                    {currencies.map((value) => (
                      <option key={value}>{value}</option>
                    ))}
                  </select>
                )}
                <div
                  className='flex rounded-full border border-violet-200 bg-violet-50 p-1 shadow-sm'
                  role='group'
                  aria-label='Billing period'
                >
                  <button
                    className={`rounded-full px-4 py-1.5 text-xs font-semibold ${months === 1 ? "bg-violet-700 text-white shadow" : "text-[#19115f]"}`}
                    aria-pressed={months === 1}
                    onClick={() => switchBilling(1)}
                  >
                    Monthly
                  </button>
                  <button
                    className={`flex items-center gap-2 rounded-full px-4 py-1.5 text-xs font-semibold ${months === 12 ? "bg-violet-700 text-white shadow" : "text-[#19115f]"}`}
                    aria-pressed={months === 12}
                    onClick={() => switchBilling(12)}
                  >
                    Annual
                    {maxSavings > 0 && (
                      <span className='rounded-full bg-green-100 px-1.5 py-0.5 text-[9px] font-bold text-green-800'>
                        Save up to {maxSavings}%
                      </span>
                    )}
                  </button>
                </div>
              </div>
            </div>
            {query.isPending ? (
              <div
                role='status'
                aria-label='Loading membership plans'
                className='grid gap-5 md:grid-cols-2 lg:grid-cols-3'
              >
                {[1, 2, 3].map((value) => (
                  <PlanSkeleton key={value} />
                ))}
              </div>
            ) : query.isError ? (
              <div
                className='rounded-2xl border border-violet-100 bg-violet-50/40 p-10 text-center'
                role='alert'
              >
                <h3 className='text-lg font-bold'>Plans could not be loaded</h3>
                <p className='mt-2 text-sm'>
                  Please try again to see the current membership options.
                </p>
                <button
                  className={`${outline} mt-5 bg-white`}
                  onClick={() => query.refetch()}
                >
                  Try Again
                </button>
              </div>
            ) : visiblePlans.length ? (
              <div
                className={`grid gap-5 ${visiblePlans.length === 1 ? "max-w-xl" : visiblePlans.length === 2 ? "md:grid-cols-2" : "md:grid-cols-2 lg:grid-cols-3"}`}
              >
                {visiblePlans.map((plan, index) => {
                  const monthly = selectPlanPrice(plan, 1, activeCurrency);
                  const annual = selectPlanPrice(plan, 12, activeCurrency);
                  const price = selectPlanPrice(plan, months, activeCurrency);
                  const visible = plan.prices.some(
                    (price) =>
                      price.eligibility === "all" &&
                      price.currency === activeCurrency,
                  );
                  if (
                    !visible &&
                    plan.prices.some((price) => price.eligibility === "all")
                  )
                    return null;
                  const featured =
                    plan.presentation?.tone === "featured" ||
                    (!plan.presentation?.tone &&
                      visiblePlans.length >= 3 &&
                      index === visiblePlans.length - 1);
                  return (
                    <PlanCard
                      key={plan.id}
                      plan={plan}
                      price={price}
                      monthly={monthly}
                      annual={annual}
                      featured={featured}
                      busy={preparing !== null}
                      preparing={preparing === price?.id}
                      onChoose={() => price && purchase(plan, price)}
                    />
                  );
                })}
              </div>
            ) : (
              <div className='rounded-2xl border border-violet-100 bg-violet-50/40 p-10 text-center'>
                <GraduationCap size={35} className='mx-auto text-violet-700' />
                <h3 className='mt-3 text-xl font-bold'>
                  {audience === "individual"
                    ? "Membership options are being prepared"
                    : "Let’s find the right plan together"}
                </h3>
                <p className='mx-auto mt-3 max-w-xl text-sm'>
                  {audience === "individual"
                    ? "Published membership plans will appear here. Registration and free learning opportunities remain available."
                    : "Tell us about your learners, team and goals for a tailored institutional proposal."}
                </p>
                <Link
                  to={
                    audience === "individual"
                      ? user
                        ? "/dashboard"
                        : "/register"
                      : "/partner-with-us"
                  }
                  className={`${outline} mt-5 bg-white`}
                >
                  {audience === "individual"
                    ? "Get Started Free"
                    : "Discuss Your Needs"}
                  <ArrowRight size={17} />
                </Link>
              </div>
            )}
          </section>
          <section
            aria-label='Why choose NishioHub'
            className='grid gap-x-6 gap-y-5 py-7 sm:grid-cols-2 lg:grid-cols-4'
          >
            {highlights.map(({ Icon, title, description }) => (
              <div key={title} className='flex items-start gap-3'>
                <span className='grid size-12 shrink-0 place-items-center rounded-full bg-violet-50 text-violet-700'>
                  <Icon size={28} strokeWidth={1.8} />
                </span>
                <div>
                  <h3 className='text-sm font-extrabold'>{title}</h3>
                  <p className='mt-1 text-xs leading-relaxed'>{description}</p>
                </div>
              </div>
            ))}
          </section>
          <div className='grid gap-5 md:grid-cols-2'>
            <section className='rounded-2xl border border-violet-100 bg-gradient-to-br from-white to-violet-50/60 p-4 shadow-sm sm:p-5'>
              <div className='flex gap-3'>
                <Tag className='mt-1 shrink-0 text-violet-700' size={26} />
                <div>
                  <h2 className='text-lg font-extrabold tracking-tight'>
                    Special Pricing by Learner Category
                  </h2>
                  <p className='mt-1 text-xs'>
                    Affordable access for every stage of learning.
                  </p>
                </div>
              </div>
              <div className='mt-4 overflow-hidden rounded-xl border border-violet-100'>
                <table className='w-full text-left text-xs'>
                  <thead className='bg-violet-100/70'>
                    <tr>
                      <th className='px-4 py-3'>Learner Category</th>
                      <th className='px-4 py-3'>Monthly Access (From)</th>
                    </tr>
                  </thead>
                  <tbody>
                    {Object.entries(learnerLabels).map(
                      ([key, label], index) => {
                        const available = rates.filter(
                          (rate) => rate.category === key,
                        );
                        const rate =
                          available.find(
                            (rate) => rate.currency === activeCurrency,
                          );
                        const Icon = [
                          Users,
                          BookOpen,
                          GraduationCap,
                          BriefcaseBusiness,
                          Users,
                        ][index];
                        return (
                          <tr
                            className='border-t border-violet-100 bg-white/60'
                            key={key}
                          >
                            <th scope='row' className='px-4 py-2.5 font-medium'>
                              <span className='flex items-center gap-3'>
                                <Icon
                                  className='shrink-0 text-violet-700'
                                  size={17}
                                />
                                {label}
                              </span>
                            </th>
                            <td className='px-4 py-2.5 font-bold'>
                              {query.isPending ? (
                                <Skeleton className='h-4 w-20' />
                              ) : query.isError ? (
                                <span className="text-red-700">Unable to load rates</span>
                              ) : rate ? (
                                pricingMoney(rate.amount, rate.currency)
                              ) : (
                                <Link
                                  className='text-violet-700'
                                  to='/contact?category=general'
                                >
                                  No published rate in {activeCurrency}
                                </Link>
                              )}
                            </td>
                          </tr>
                        );
                      },
                    )}
                  </tbody>
                </table>
              </div>
              <p className='mt-3 text-[10px] leading-relaxed text-slate-500'>
                {canConfigure&&<Link className="mb-2 block text-xs font-semibold text-violet-700 underline" to="/admin/finance/plans">Manage learner-category rates in Pricing &amp; Plans →</Link>}
                Eligibility is reviewed separately. Payments for younger
                learners are handled by an authorized adult, school or sponsor.
              </p>
            </section>
            <section className='rounded-2xl border border-violet-100 bg-gradient-to-br from-white to-violet-50/60 p-4 shadow-sm sm:p-5'>
              <div className='flex gap-3'>
                <Layers className='mt-1 shrink-0 text-violet-700' size={27} />
                <div>
                  <h2 className='text-lg font-extrabold tracking-tight'>
                    Other Paid Services
                  </h2>
                  <p className='mt-1 text-xs'>
                    More ways to learn, connect and grow on NishioHub.
                  </p>
                </div>
              </div>
              <div className='mt-4 space-y-1.5'>
                {[
                  {
                    key: "mentorship",
                    title: "Individual Mentorship",
                    description: "1-on-1 guidance with an expert",
                    path: "/services",
                    unit: "session",
                    Icon: CircleDollarSign,
                  },
                  {
                    key: "programs",
                    title: "Learning Programs",
                    description: "Structured learning opportunities",
                    path: "/programs",
                    unit: "program",
                    Icon: BookOpen,
                  },
                  {
                    key: "events",
                    title: "Events & Workshops",
                    description: "Webinars, workshops and more",
                    path: "/community-events",
                    unit: "event",
                    Icon: CalendarDays,
                  },
                  {
                    key: "resources",
                    title: "Premium Learning Resources",
                    description: "Explore published learning materials",
                    path: "/learn",
                    unit: "resource",
                    Icon: Layers,
                  },
                ].map((item) => {
                  const entries = paidServices.filter(
                    (service) => service.kind === item.key,
                  );
                  const service =
                    entries.find(
                      (service) => service.currency === activeCurrency,
                    );
                  return (
                    <Link
                      key={item.key}
                      to={service?.path||item.path}
                      className='flex items-center gap-3 rounded-xl border border-violet-100 bg-white/80 p-3 transition hover:border-violet-400 hover:bg-white'
                    >
                      <span className='grid size-9 shrink-0 place-items-center rounded-xl bg-violet-50 text-violet-700'>
                        <item.Icon size={23} />
                      </span>
                      <div className='min-w-0 flex-1'>
                        <h3 className='text-xs font-extrabold'>{item.title}</h3>
                        <p className='mt-1 text-[10px]'>{service?.title||item.description}</p>
                      </div>
                      <span className='text-right text-[10px]'>
                        {query.isPending ? <Skeleton className="h-4 w-20"/> : query.isError ? <span className="text-red-700">Unable to load pricing</span> : service ? (
                          <>
                            From{" "}
                            <strong className='text-xs'>
                              {pricingMoney(service.amount, service.currency)}
                            </strong>
                            <span className='block'>/{item.unit}</span>
                          </>
                        ) : (
                          <span className='font-semibold text-violet-700'>
                            No published price in {activeCurrency}
                          </span>
                        )}
                      </span>
                      <ChevronRight
                        size={18}
                        className='shrink-0 text-violet-800'
                      />
                    </Link>
                  );
                })}
              </div>
              {canConfigure&&<div className="mt-3 flex flex-wrap gap-3 text-xs font-semibold text-violet-700"><Link className="underline" to="/admin/finance/plans?group=program">Manage program pricing</Link><Link className="underline" to="/admin/finance/plans?group=event">Manage event pricing</Link><Link className="underline" to="/admin/finance?tab=offerings">Manage resource pricing</Link></div>}
              {query.isError&&<button className="mt-3 text-xs font-semibold text-violet-700 underline" onClick={()=>query.refetch()}>Retry pricing</button>}
            </section>
          </div>
        </div>
        <section className='mx-auto mb-7 flex max-w-[1280px] flex-wrap items-center justify-between gap-5 rounded-2xl bg-gradient-to-r from-[#5810cb] via-[#6d13db] to-[#360489] px-6 py-7 text-white sm:px-10'>
          <div className='flex items-center gap-4'>
            <GraduationCap size={40} className='hidden shrink-0 sm:block' />
            <div>
              <h2 className='text-lg font-extrabold sm:text-xl'>
                Need a custom plan for your school or organization?
              </h2>
              <p className='mt-2 text-xs sm:text-sm'>
                Get tailored pricing, learner seats, sponsorship and dedicated
                support.
              </p>
            </div>
          </div>
          <div className='flex flex-wrap gap-3'>
            <Link
              to='/partner-with-us'
              className='rounded-lg bg-white px-5 py-3 text-xs font-extrabold text-violet-800'
            >
              Contact Sales
            </Link>
            <button
              className='inline-flex items-center justify-center gap-2 rounded-lg border border-white/80 px-5 py-3 text-xs font-bold hover:bg-white/10'
              onClick={() => {
                changeAudience("institutions");
                section.current?.scrollIntoView({
                  behavior: "auto",
                  block: "start",
                });
              }}
            >
              Explore Institutional Plans
              <ArrowRight size={17} />
            </button>
          </div>
        </section>
      </div>
    </MainLayout>
  );
}
