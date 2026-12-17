import { PaidOffering } from "@/components/paid-offering";
import { PlatformVideo, VideoDialog } from "@/components/media/platform-video";
import { useRef, useState } from "react";
import {
  Link,
  useNavigate,
  useParams,
  useSearchParams,
} from "react-router-dom";
import { useQuery } from "@tanstack/react-query";
import { Helmet } from "react-helmet-async";
import {
  ArrowRight,
  Award,
  BookOpen,
  CalendarDays,
  CheckCircle2,
  ChevronLeft,
  ChevronRight,
  CircleHelp,
  Clock3,
  GraduationCap,
  Heart,
  Home,
  Leaf,
  Lightbulb,
  Monitor,
  PlayCircle,
  School,
  ShieldCheck,
  Tag,
  Target,
  Users,
} from "lucide-react";
import { MainLayout } from "@/components/layout/main-layout";
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogHeader,
  DialogTitle,
} from "@/components/ui/dialog";
import { Avatar, AvatarFallback, AvatarImage } from "@/components/ui/avatar";
import { Skeleton } from "@/components/ui/skeleton";
import { ProgramInquiryForm } from "@/components/program-inquiry-form";
import { operationError } from "@/components/admin/dashboard-operations";
import {
  getPublicProgram,
  type PublicProgramDetail,
} from "@/lib/public-programs-api";
import { assetUrl, platformDate, usePlatform } from "@/lib/platform-context";
import { useAuth } from "@/lib/auth-context";
import { isPlatformAdmin } from "@/lib/utils";

const outline =
  "inline-flex items-center justify-center gap-2 rounded-lg border border-violet-600 bg-white px-4 py-2 text-sm font-bold text-violet-700 hover:bg-violet-50 focus-visible:outline focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-violet-600 disabled:opacity-40";
const primary = `${outline} !border-transparent !bg-gradient-to-b !from-violet-500 !to-violet-800 !text-white hover:brightness-110`;
const tabs = [
  { id: "overview", label: "Overview", Icon: Home },
  { id: "curriculum", label: "Curriculum", Icon: BookOpen },
  { id: "mentors", label: "Mentors", Icon: Users },
  { id: "schedule", label: "Schedule", Icon: CalendarDays },
  { id: "requirements", label: "Requirements", Icon: ShieldCheck },
  { id: "faqs", label: "FAQs", Icon: CircleHelp },
];
const benefitIcons = [BookOpen, Target, Users, Heart, Leaf, ShieldCheck];
const activityIcons = [BookOpen, Lightbulb, Leaf, Target];
function DetailsSkeleton() {
  return (
    <div
      role='status'
      aria-busy='true'
      className='mx-auto max-w-[1536px] space-y-5 p-5'
    >
      <span className='sr-only'>Loading program details</span>
      <Skeleton className='h-80 w-full rounded-2xl bg-violet-100' />
      <div className='grid gap-5 lg:grid-cols-[1fr_360px]'>
        <div className='space-y-5'>
          <Skeleton className='h-12 w-full' />
          <Skeleton className='h-32 w-full' />
          <div className='grid grid-cols-2 gap-4 sm:grid-cols-4'>
            {[0, 1, 2, 3].map((i) => (
              <Skeleton key={i} className='h-48 rounded-xl' />
            ))}
          </div>
        </div>
        <Skeleton className='h-96 rounded-xl' />
      </div>
    </div>
  );
}
function ActivityImage({
  url,
  index,
  primaryStage,
}: {
  url?: string;
  index: number;
  primaryStage: boolean;
}) {
  const [failed, setFailed] = useState(false);
  return url && !failed ? (
    <img
      src={url}
      alt='Learning module illustration'
      loading='lazy'
      onError={() => setFailed(true)}
      className='h-40 w-full sm:h-28 object-cover'
    />
  ) : primaryStage ? (
    <div
      role='img'
      aria-label='Illustrative learning activity'
      className='h-40 w-full sm:h-28 bg-cover'
      style={{
        backgroundImage: "url(/images/programs/learning-activities-strip.webp)",
        backgroundSize: "400% auto",
        backgroundPosition: `${((index % 4) * 100) / 3}% ${index % 4 === 2 ? 45 : 30}%`,
      }}
    />
  ) : (
    <img
      src='/images/programs/programs-stages-hero.webp'
      alt='Illustrative learners at different stages'
      loading='lazy'
      className='h-40 w-full sm:h-28 object-cover'
    />
  );
}
function Duration({ program }: { program: PublicProgramDetail }) {
  if (program.public_details.duration_label)
    return <>{program.public_details.duration_label}</>;
  if (program.starts_on && program.ends_on) {
    const days =
      Math.round(
        (Date.parse(program.ends_on) - Date.parse(program.starts_on)) /
          86400000,
      ) + 1;
    return <>{days} days</>;
  }
  return <>Contact our team</>;
}
export default function PublicProgramDetails() {
  const { id } = useParams();
  return <ProgramPage key={id} rawId={id || ""} />;
}
function ProgramPage({ rawId }: { rawId: string }) {
  const navigate = useNavigate();
  const platform = usePlatform();
  const { user } = useAuth();
  const [params, setParams] = useSearchParams();
  const content = useRef<HTMLDivElement>(null);
  const [page, setPage] = useState(0);
  const [imageFailed, setImageFailed] = useState(false);
  const [videoFailed, setVideoFailed] = useState(false);
  const valid = /^[1-9]\d*$/.test(rawId) && Number.isSafeInteger(Number(rawId));
  const id = Number(rawId);
  const query = useQuery({
    queryKey: ["public-program", id],
    queryFn: () => getPublicProgram(id),
    enabled: valid,
    staleTime: 30000,
    refetchInterval: 60000,
  });
  const tab = tabs.some((t) => t.id === params.get("tab"))
    ? params.get("tab")!
    : "overview";
  const interest = params.get("join") === "school" ? "school" : "individual";
  const joining = ["school", "individual"].includes(params.get("join") || "");
  const intro = params.get("intro") === "true";
  function update(changes: Record<string, string>) {
    const next = new URLSearchParams(params);
    Object.entries(changes).forEach(([key, value]) =>
      value ? next.set(key, value) : next.delete(key),
    );
    setParams(next, { replace: true, preventScrollReset: true });
  }
  function changeTab(value: string) {
    update({ tab: value === "overview" ? "" : value });
    requestAnimationFrame(() =>
      content.current?.scrollIntoView({ behavior: "auto", block: "start" }),
    );
  }
  function join(type: "individual" | "school" = "individual") {
    update({ join: type });
  }
  const canViewAdmin =
    !!user &&
    isPlatformAdmin(user) &&
    !!user.management_permissions?.includes("dashboard.read");
  const program = query.data;
  if (!valid || query.isError)
    return (
      <MainLayout
        announcement={false}
        onSearch={() => navigate("/programs")}
        searchLabel='Search programs'
      >
        <Helmet>
          <title>Program unavailable | {platform.platform_name}</title>
        </Helmet>
        <section className='mx-auto min-h-[55vh] max-w-3xl px-5 py-16 text-center'>
          <h1 className='text-3xl font-extrabold'>Program unavailable</h1>
          <p role='alert' className='mt-4 text-sm'>
            {!valid ? "Choose a valid program." : operationError(query.error)}
          </p>
          <div className='mt-6 flex flex-wrap justify-center gap-3'>
            <Link to='/programs' className={outline}>
              Back to Programs
            </Link>
            {valid && (
              <button
                type='button'
                className={outline}
                onClick={() => query.refetch()}
              >
                Retry
              </button>
            )}
          </div>
        </section>
      </MainLayout>
    );
  if (query.isPending || !program)
    return (
      <MainLayout
        announcement={false}
        onSearch={() => navigate("/programs")}
        searchLabel='Search programs'
      >
        <DetailsSkeleton />
      </MainLayout>
    );
  const details = program.public_details;
  const isPrimary = program.audience_stages.includes("primary");
  const stage = program.audience_stages[0];
  const stageLabel = program.stage_labels?.[stage];
  const hero =
    program.image && !imageFailed
      ? assetUrl(program.image)
      : isPrimary
        ? "/images/programs/young-learners-hero.webp"
        : "/images/programs/programs-stages-hero.webp";
  const titleParts = program.title.trim().split(/\s+/);
  const titleStart =
    titleParts.length > 2 ? titleParts.slice(0, -2).join(" ") : program.title;
  const titleEnd = titleParts.length > 2 ? titleParts.slice(-2).join(" ") : "";
  const benefits = details.benefits.length
    ? details.benefits
    : program.objectives.slice(0, 6);
  const modules = details.curriculum.length
    ? details.curriculum
    : program.objectives.map((title) => ({
        title,
        description: "",
        image_url: "",
      }));
  const pages = Math.ceil(modules.length / 4);
  const currentPage = Math.min(page, Math.max(0, pages - 1));
  const date = (value: string) => platformDate(`${value}T12:00:00Z`, platform);
  const dates = [
    { label: "Registration Opens", value: program.registration_starts_on },
    { label: "Registration Closes", value: program.registration_ends_on },
    { label: "Program Starts", value: program.starts_on },
    { label: "Program Ends", value: program.ends_on },
  ].filter((d) => d.value);
  const free = /^free$/i.test(details.cost_label.trim());
  return (
    <MainLayout>
      <Helmet>
        <title>
          {program.title} | {platform.platform_name}
        </title>
        <meta
          name='description'
          content={
            program.description.slice(0, 160) ||
            `Explore ${program.title}, its curriculum, mentors and participation requirements.`
          }
        />
      </Helmet>
      <PaidOffering type='PlatformProgram' id={program.id} />
      <section className='overflow-hidden bg-[#26144e] text-white'>
        <div className='relative mx-auto max-w-[1536px] lg:min-h-[325px]'>
          <img
            src={hero}
            alt={
              program.image && !imageFailed
                ? `${program.title} banner`
                : "Illustrative learners growing through mentorship"
            }
            fetchPriority='high'
            onError={() => setImageFailed(true)}
            className='h-56 w-full object-cover object-top lg:absolute lg:inset-y-0 lg:right-0 lg:h-full lg:w-[62%]'
          />
          {details.intro_video_url && (
            <button
              type='button'
              aria-label='Play program introduction'
              onClick={() => update({ intro: "true" })}
              className='absolute right-1/2 top-28 z-10 grid size-20 -translate-y-1/2 translate-x-1/2 place-items-center rounded-full border-2 border-white bg-black/40 text-white hover:bg-violet-700/70 lg:right-[30%] lg:top-1/2'
            >
              <PlayCircle size={48} />
            </button>
          )}
          <div
            aria-hidden='true'
            className='absolute inset-y-0 left-0 hidden w-[46%] bg-yellow-400 lg:block'
            style={{ clipPath: "ellipse(100% 160% at 0% 0%)" }}
          />
          <div
            aria-hidden='true'
            className='absolute inset-y-0 left-0 hidden w-[43%] bg-gradient-to-r from-[#27144e] to-violet-900 lg:block'
            style={{ clipPath: "ellipse(100% 180% at 0% 0%)" }}
          />
          <div className='relative px-5 py-4 lg:w-[43%] lg:px-10 xl:px-16'>
            <nav
              aria-label='Breadcrumb'
              className='mb-4 flex flex-wrap items-center gap-2 text-[11px]'
            >
              <Link aria-label='Home' to='/'>
                <Home size={15} />
              </Link>
              <ChevronRight size={12} />
              <Link to='/programs' className='hover:underline'>
                Programs
              </Link>
              {stageLabel && (
                <>
                  <ChevronRight size={12} />
                  <Link
                    to={`/programs?stage=${stage}`}
                    className='hover:underline'
                  >
                    {stageLabel}
                  </Link>
                </>
              )}
              <ChevronRight size={12} />
              <span aria-current='page' className='line-clamp-1'>
                {program.title}
              </span>
            </nav>
            <p className='mb-2 inline-flex items-center gap-2 rounded-full bg-violet-300 px-3 py-1 text-sm font-bold text-violet-950'>
              <GraduationCap size={23} />
              {stageLabel || program.category || "Mentorship Program"}
              {stage === "primary"
                ? " (P.1 – P.7)"
                : stage === "secondary"
                  ? " (S.1 – S.6)"
                  : ""}
            </p>
            <h1 className='text-3xl font-extrabold leading-[1.04] tracking-tight xl:text-[42px]'>
              {titleStart}
              {titleEnd && (
                <>
                  <br />
                  <span className='text-yellow-300'>{titleEnd}</span>
                </>
              )}
            </h1>
            <p className='mt-3 line-clamp-4 max-w-xl text-sm leading-snug xl:text-base'>
              {program.description ||
                "Explore mentorship, practical learning and opportunities to grow with our community."}
            </p>
            <div className='mt-4 flex flex-wrap gap-3'>
              {canViewAdmin ? (
                <Link
                  to={`/admin/programs/${id}`}
                  className={`${primary} !border-violet-300`}
                >
                  Manage Program <ArrowRight size={18} />
                </Link>
              ) : (
                <button
                  type='button'
                  className={`${primary} !border-violet-300`}
                  onClick={() => join()}
                >
                  {program.availability.status === "open"
                    ? free
                      ? "Join Program — It’s Free"
                      : "Join Program"
                    : "Ask About This Program"}
                  <ArrowRight size={18} />
                </button>
              )}
            </div>
          </div>
        </div>
      </section>
      <div className='mx-auto grid max-w-[1536px] items-start gap-5 px-5 pb-8 pt-4 lg:grid-cols-[minmax(0,1fr)_340px] xl:grid-cols-[minmax(0,1fr)_390px] xl:gap-6 xl:px-10'>
        <div ref={content} className='min-w-0 scroll-mt-24'>
          <div
            role='tablist'
            aria-label='Program details'
            className='mb-5 flex overflow-x-auto border-b border-violet-200'
          >
            {tabs.map(({ id: key, label, Icon }) => (
              <button
                key={key}
                id={`program-tab-${key}`}
                type='button'
                role='tab'
                aria-selected={tab === key}
                aria-controls={`program-panel-${key}`}
                tabIndex={tab === key ? 0 : -1}
                onKeyDown={(e) => {
                  if (
                    ["ArrowLeft", "ArrowRight", "Home", "End"].includes(e.key)
                  ) {
                    e.preventDefault();
                    const i = tabs.findIndex((t) => t.id === key);
                    const next =
                      tabs[
                        e.key === "Home"
                          ? 0
                          : e.key === "End"
                            ? tabs.length - 1
                            : (i +
                                (e.key === "ArrowRight" ? 1 : -1) +
                                tabs.length) %
                              tabs.length
                      ].id;
                    update({ tab: next === "overview" ? "" : next });
                    requestAnimationFrame(() =>
                      document.getElementById(`program-tab-${next}`)?.focus(),
                    );
                  }
                }}
                onClick={() => changeTab(key)}
                className={`inline-flex min-w-max flex-1 items-center justify-center gap-2 border-b-[3px] px-4 py-3 text-sm font-bold ${tab === key ? "border-violet-700 text-violet-700" : "border-transparent hover:bg-violet-50"}`}
              >
                <Icon size={23} />
                {label}
              </button>
            ))}
          </div>
          <section
            role='tabpanel'
            id={`program-panel-${tab}`}
            aria-labelledby={`program-tab-${tab}`}
            tabIndex={0}
            className='min-w-0 outline-none'
          >
            {tab === "overview" && (
              <>
                <h2 className='text-2xl font-extrabold tracking-tight'>
                  About the Program
                </h2>
                <p className='mt-2 whitespace-pre-wrap text-sm leading-relaxed'>
                  {program.description ||
                    "Contact our team for a full program overview."}
                </p>
                {benefits.length > 0 && (
                  <section className='mt-4'>
                    <h2 className='mb-3 text-2xl font-extrabold tracking-tight'>
                      Program Benefits
                    </h2>
                    <div className='grid grid-cols-2 gap-3 sm:grid-cols-3 xl:grid-cols-6'>
                      {benefits.map((benefit, index) => {
                        const Icon = benefitIcons[index % benefitIcons.length];
                        return (
                          <article
                            key={index}
                            className='flex flex-col items-center rounded-xl border border-violet-100 bg-gradient-to-br from-white to-violet-50 p-3 text-center shadow-sm'
                          >
                            <Icon
                              size={36}
                              className={
                                index % 6 === 4
                                  ? "text-green-600"
                                  : "text-violet-700"
                              }
                            />
                            <p className='mt-2 text-xs font-bold leading-tight'>
                              {benefit}
                            </p>
                          </article>
                        );
                      })}
                    </div>
                  </section>
                )}
                <section className='mt-6'>
                  <h2 className='mb-3 text-2xl font-extrabold tracking-tight'>
                    {isPrimary
                      ? "What Your Child Will Learn"
                      : "What You Will Learn"}
                  </h2>
                  {modules.length ? (
                    <>
                      <div className='relative'>
                        <div className='grid gap-3 sm:grid-cols-2 xl:grid-cols-4'>
                          {modules
                            .slice(currentPage * 4, currentPage * 4 + 4)
                            .map((module, index) => {
                              const Icon =
                                activityIcons[(currentPage * 4 + index) % 4];
                              return (
                                <article
                                  key={`${currentPage}-${index}`}
                                  className='overflow-hidden rounded-xl border border-violet-100 bg-gradient-to-br from-white to-violet-50 shadow-sm'
                                >
                                  <div className='relative'>
                                    <ActivityImage
                                      key={module.image_url || index}
                                      url={module.image_url}
                                      index={currentPage * 4 + index}
                                      primaryStage={isPrimary}
                                    />
                                    <span className='absolute -bottom-4 left-3 grid size-10 place-items-center rounded-full border border-violet-100 bg-white text-violet-700'>
                                      <Icon size={26} />
                                    </span>
                                  </div>
                                  <div className='px-3 pb-4 pt-5'>
                                    <h3 className='font-extrabold leading-tight'>
                                      {module.title}
                                    </h3>
                                    {module.description && (
                                      <p className='mt-2 line-clamp-4 text-sm leading-snug'>
                                        {module.description}
                                      </p>
                                    )}
                                  </div>
                                </article>
                              );
                            })}
                        </div>
                        {pages > 1 && (
                          <>
                            <button
                              type='button'
                              aria-label='Previous learning topics'
                              disabled={currentPage === 0}
                              onClick={() => setPage(currentPage - 1)}
                              className='absolute -left-3 top-20 grid size-10 place-items-center rounded-full border border-violet-200 bg-white shadow disabled:opacity-40'
                            >
                              <ChevronLeft />
                            </button>
                            <button
                              type='button'
                              aria-label='Next learning topics'
                              disabled={currentPage >= pages - 1}
                              onClick={() => setPage(currentPage + 1)}
                              className='absolute -right-3 top-20 grid size-10 place-items-center rounded-full border border-violet-200 bg-white shadow disabled:opacity-40'
                            >
                              <ChevronRight />
                            </button>
                          </>
                        )}
                      </div>
                      {pages > 1 && (
                        <div
                          className='mt-4 flex justify-center gap-2'
                          role='group'
                          aria-label='Learning topic pages'
                        >
                          {Array.from({ length: pages }, (_, i) => (
                            <button
                              type='button'
                              key={i}
                              aria-label={`Learning topics page ${i + 1}`}
                              aria-pressed={i === currentPage}
                              onClick={() => setPage(i)}
                              className={`size-3 rounded-full ${currentPage === i ? "bg-violet-700" : "bg-violet-200"}`}
                            />
                          ))}
                        </div>
                      )}
                    </>
                  ) : (
                    <p className='rounded-xl border border-violet-100 bg-violet-50 p-5 text-sm'>
                      Learning topics will appear here when published. Ask our
                      team for the current curriculum.
                    </p>
                  )}
                </section>
              </>
            )}
            {tab === "curriculum" && (
              <>
                <h2 className='text-2xl font-extrabold'>Program Curriculum</h2>
                <p className='mt-2 text-sm text-slate-600'>
                  Explore the learning topics and outcomes for this program.
                </p>
                <ol className='mt-5 space-y-4'>
                  {modules.map((module, index) => (
                    <li
                      key={index}
                      className='flex gap-4 rounded-xl border border-violet-100 bg-violet-50/60 p-4'
                    >
                      <span className='grid size-9 shrink-0 place-items-center rounded-full bg-violet-700 font-bold text-white'>
                        {index + 1}
                      </span>
                      <div className='min-w-0'>
                        <h3 className='font-extrabold'>{module.title}</h3>
                        {module.description && (
                          <p className='mt-2 whitespace-pre-wrap text-sm leading-relaxed'>
                            {module.description}
                          </p>
                        )}
                      </div>
                    </li>
                  ))}
                </ol>
                {!modules.length && (
                  <p className='mt-5 text-sm'>
                    The curriculum has not been published yet. Contact our team
                    for details.
                  </p>
                )}
              </>
            )}
            {tab === "mentors" && (
              <>
                <h2 className='text-2xl font-extrabold'>Program Mentors</h2>
                <p className='mt-2 text-sm'>
                  Meet the verified mentors with published profiles assigned to
                  this program.
                </p>
                <div className='mt-5 grid gap-4 sm:grid-cols-2'>
                  {program.mentors.map((mentor) => (
                    <Link
                      key={mentor.id}
                      to={`/mentors/${mentor.id}`}
                      className='flex items-center gap-4 rounded-xl border border-violet-100 bg-violet-50 p-4 hover:border-violet-500'
                    >
                      <Avatar className='size-16 shrink-0'>
                        <AvatarImage
                          src={
                            mentor.avatar?.startsWith("/images/")
                              ? mentor.avatar
                              : assetUrl(mentor.avatar)
                          }
                          alt={mentor.name}
                        />
                        <AvatarFallback>
                          {mentor.name
                            .split(" ")
                            .map((s) => s[0])
                            .slice(0, 2)
                            .join("")}
                        </AvatarFallback>
                      </Avatar>
                      <div className='min-w-0'>
                        <h3 className='font-extrabold'>{mentor.name}</h3>
                        <p className='mt-1 text-xs'>{mentor.title}</p>
                        <span className='mt-2 inline-flex items-center gap-1 text-xs font-bold text-green-700'>
                          <CheckCircle2 size={14} />
                          Verified Mentor
                        </span>
                      </div>
                    </Link>
                  ))}
                </div>
                {!program.mentors.length && (
                  <p className='mt-5 rounded-xl border border-violet-100 bg-violet-50 p-5 text-sm'>
                    Public mentor profiles will appear here as assignments are
                    confirmed.
                  </p>
                )}
              </>
            )}
            {tab === "schedule" && (
              <>
                <h2 className='text-2xl font-extrabold'>Program Schedule</h2>
                <p className='mt-2 text-sm'>
                  Dates use {platform.timezone}. Our team will confirm session
                  arrangements before enrollment.
                </p>
                <dl className='mt-5 grid gap-3 sm:grid-cols-2'>
                  {dates.map((item) => (
                    <div
                      key={item.label}
                      className='rounded-xl border border-violet-100 bg-violet-50 p-4'
                    >
                      <dt className='flex items-center gap-2 text-sm font-bold'>
                        <CalendarDays size={19} className='text-violet-700' />
                        {item.label}
                      </dt>
                      <dd className='mt-2 text-sm'>{date(item.value!)}</dd>
                    </div>
                  ))}
                </dl>
                {details.schedule.map((entry, index) => (
                  <article
                    key={index}
                    className='mt-4 rounded-xl border border-violet-100 bg-white p-4'
                  >
                    <h3 className='font-bold'>{entry.title}</h3>
                    <p className='mt-2 whitespace-pre-wrap text-sm leading-relaxed'>
                      {entry.description}
                    </p>
                  </article>
                ))}
                {!dates.length && !details.schedule.length && (
                  <p className='mt-5 rounded-xl bg-violet-50 p-5 text-sm'>
                    The schedule is being confirmed. Please contact our team for
                    current dates.
                  </p>
                )}
              </>
            )}
            {tab === "requirements" && (
              <>
                <h2 className='text-2xl font-extrabold'>
                  Participation Requirements
                </h2>
                <p className='mt-2 text-sm'>
                  {program.target_audience ||
                    "Contact our team to confirm eligibility for this program."}
                </p>
                <ul className='mt-5 space-y-3'>
                  {details.requirements.map((requirement, index) => (
                    <li
                      key={index}
                      className='flex items-start gap-3 rounded-xl border border-violet-100 bg-violet-50 p-4 text-sm'
                    >
                      <CheckCircle2
                        size={20}
                        className='shrink-0 text-violet-700'
                      />
                      {requirement}
                    </li>
                  ))}
                </ul>
                {!details.requirements.length && (
                  <p className='mt-4 text-sm'>
                    Ask our team about eligibility, accessibility needs, and any
                    school or guardian involvement.
                  </p>
                )}
                <button
                  type='button'
                  className={`${outline} mt-5`}
                  onClick={() => join()}
                >
                  Ask About Eligibility <ArrowRight size={17} />
                </button>
              </>
            )}
            {tab === "faqs" && (
              <>
                <h2 className='text-2xl font-extrabold'>
                  Frequently Asked Questions
                </h2>
                <div className='mt-5 space-y-3'>
                  {details.faqs.map((faq, index) => (
                    <details
                      key={index}
                      className='rounded-xl border border-violet-100 bg-violet-50 p-4'
                    >
                      <summary className='cursor-pointer font-bold'>
                        {faq.question}
                      </summary>
                      <p className='mt-3 whitespace-pre-wrap text-sm leading-relaxed'>
                        {faq.answer}
                      </p>
                    </details>
                  ))}
                </div>
                {!details.faqs.length && (
                  <p className='mt-4 text-sm'>
                    FAQs have not been published yet. Our team can answer your
                    questions.
                  </p>
                )}
                <button
                  type='button'
                  className={`${outline} mt-5`}
                  onClick={() => join()}
                >
                  Ask Our Team <ArrowRight size={17} />
                </button>
              </>
            )}
          </section>
        </div>
        <aside className='space-y-5 lg:sticky lg:top-24'>
          <section className='rounded-2xl border border-violet-100 bg-gradient-to-br from-white to-violet-50 p-5 shadow-sm'>
            <header className='mb-5 flex items-start gap-4'>
              <Users size={42} className='shrink-0 text-violet-700' />
              <div className='min-w-0'>
                <h2 className='text-xl font-extrabold leading-tight tracking-tight'>
                  {program.title}
                </h2>
                <p
                  className={`mt-3 inline-block rounded-full border px-3 py-1 text-xs font-bold ${program.availability.status === "open" ? "border-green-400 bg-green-50 text-green-800" : "border-amber-300 bg-amber-50 text-amber-900"}`}
                >
                  {program.availability.label}
                </p>
              </div>
            </header>
            <dl className='space-y-4'>
              {[
                {
                  label: "Target Group",
                  Icon: Target,
                  value:
                    program.target_audience || stageLabel || "Contact our team",
                },
                {
                  label: "Duration",
                  Icon: CalendarDays,
                  value: <Duration program={program} />,
                },
                {
                  label: "Mode",
                  Icon: Monitor,
                  value:
                    program.mode === "in_person"
                      ? "In Person"
                      : program.mode === "hybrid"
                        ? "Online & In Person"
                        : "Online",
                },
                {
                  label: "Cost",
                  Icon: Tag,
                  value: details.cost_label || "Contact for pricing",
                },
                {
                  label: "Certificate",
                  Icon: Award,
                  value: details.certificate_label || "Contact our team",
                },
              ].map(({ label, Icon, value }) => (
                <div
                  key={label}
                  className='grid grid-cols-[25px_105px_minmax(0,1fr)] items-start gap-2 text-sm'
                >
                  <Icon size={24} className='text-violet-700' />
                  <dt className='font-bold'>{label}:</dt>
                  <dd className='break-words'>{value}</dd>
                </div>
              ))}
            </dl>
            <div className='mt-5 space-y-3'>
              {canViewAdmin ? (
                <Link
                  to={`/admin/programs/${id}`}
                  className={`${primary} w-full`}
                >
                  Manage Program <ArrowRight size={18} />
                </Link>
              ) : (
                <button
                  type='button'
                  className={`${primary} w-full`}
                  onClick={() => join()}
                >
                  {program.availability.status === "open"
                    ? free
                      ? "Enroll Now — Free"
                      : "Ask About Joining"
                    : "Ask About Availability"}
                  <ArrowRight size={18} />
                </button>
              )}
              <button
                type='button'
                className={`${outline} w-full`}
                onClick={() => join("school")}
              >
                <School size={23} />
                Enroll Your School
              </button>
            </div>
            <p className='mt-3 text-[11px] leading-relaxed text-slate-500'>
              Enrollment is confirmed by our team after reviewing eligibility
              and availability.
            </p>
          </section>
          <section className='rounded-2xl border border-violet-100 bg-gradient-to-br from-white to-violet-50 p-5 shadow-sm'>
            <h2 className='flex items-center gap-3 text-lg font-extrabold'>
              <Users size={30} className='text-violet-700' />
              For Parents &amp; Schools
            </h2>
            <p className='mt-3 text-sm leading-relaxed'>
              Ask about participation for your child or bringing this program to
              your school.
            </p>
            <button
              type='button'
              className='mt-4 inline-flex items-center gap-2 text-sm font-bold text-violet-700 hover:underline'
              onClick={() => changeTab("requirements")}
            >
              Learn More <ArrowRight size={17} />
            </button>
          </section>
        </aside>
      </div>
      <Dialog
        open={joining}
        onOpenChange={(open) => {
          if (!open) update({ join: "" });
        }}
      >
        <DialogContent className='max-h-[90vh] max-w-xl overflow-y-auto'>
          <DialogHeader>
            <DialogTitle>
              {interest === "school"
                ? "Enroll Your School"
                : "Join Program — Inquiry"}
            </DialogTitle>
            <DialogDescription>
              {program.title} · Staff will confirm eligibility and enrollment
              arrangements.
            </DialogDescription>
          </DialogHeader>
          <ProgramInquiryForm
            key={`${id}-${interest}-${user?.id || "guest"}`}
            program={program}
            interestType={interest}
          />
        </DialogContent>
      </Dialog>
      <VideoDialog
        open={intro && !!details.intro_video_url}
        onOpenChange={(open) => {
          if (!open) update({ intro: "" });
        }}
        title={`${program.title} — Introduction`}
      >
        {details.intro_video_url && (
          <PlatformVideo
            src={details.intro_video_url}
            title={program.title}
            force
          />
        )}
      </VideoDialog>
      <Dialog
        open={intro && !details.intro_video_url}
        onOpenChange={(open) => {
          if (!open) update({ intro: "" });
        }}
      >
        <DialogContent className='max-h-[90vh] max-w-2xl overflow-y-auto'>
          <DialogHeader>
            <DialogTitle>{program.title} — Introduction</DialogTitle>
            <DialogDescription>
              Explore the program before asking about joining.
            </DialogDescription>
          </DialogHeader>
          {details.intro_video_url && !videoFailed ? (
            <>
              <PlatformVideo
                src={details.intro_video_url}
                title='Program introduction video'
                force
              />
              <button
                type='button'
                className='text-xs font-bold text-violet-700 underline'
                onClick={() => {
                  update({ intro: "", tab: "overview" });
                }}
              >
                Read the Program Overview
              </button>
            </>
          ) : (
            <>
              <img
                src={hero}
                alt='Program introduction illustration'
                className='aspect-[2/1] w-full rounded-xl object-cover'
              />
              {videoFailed && (
                <p role='status' className='text-xs text-slate-600'>
                  The video could not be played. Explore the program overview
                  below.
                </p>
              )}
              <p className='whitespace-pre-wrap text-sm leading-relaxed'>
                {program.description ||
                  "Ask our team for an introduction to this program."}
              </p>
              <button
                type='button'
                className={outline}
                onClick={() => {
                  update({ intro: "", tab: "curriculum" });
                }}
              >
                Explore the Curriculum <ArrowRight size={17} />
              </button>
            </>
          )}
        </DialogContent>
      </Dialog>
    </MainLayout>
  );
}
