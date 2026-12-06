import { useEffect, useRef, useState } from "react";
import { Link, useNavigate, useSearchParams } from "react-router-dom";
import { useQuery, useQueryClient } from "@tanstack/react-query";
import {
  ArrowRight,
  BadgeCheck,
  CalendarDays,
  ChevronLeft,
  ChevronRight,
  Filter,
  GraduationCap,
  Grid2X2,
  Heart,
  List,
  Monitor,
  Search,
  Target,
  Users,
} from "lucide-react";
import { toast } from "sonner";
import { MainLayout } from "@/components/layout/main-layout";
import { MentorCardSkeletonGrid } from "@/components/loaders/MentorCardSkeleton";
import { assetUrl } from "@/lib/platform-context";
import { useAuth } from "@/lib/auth-context";
import {
  getMentorDiscovery,
  getSavedMentors,
  saveMentor,
  type MentorDiscoveryFilters,
} from "@/lib/mentor-discovery-api";
const field =
  "h-10 w-full rounded-lg border border-[#ccc7e7] bg-white px-3 text-sm outline-none focus:border-violet-600 focus:ring-2 focus:ring-violet-100";
const primary =
  "inline-flex items-center justify-center gap-2 rounded-lg bg-gradient-to-b from-violet-600 to-violet-800 px-5 py-3 font-bold text-white disabled:opacity-50";
const defaults: MentorDiscoveryFilters = {
  q: "",
  skill: "",
  industry: "",
  experience: "",
  formats: "",
  availability: "",
  sort: "relevant",
  page: 1,
};
const formatLabels: Record<string, string> = {
  online: "Online",
  in_person: "In-person",
  hybrid: "Hybrid",
};
const experienceLabels: Record<string, string> = {
  "2_5": "2 – 5 years",
  "6_10": "6 – 10 years",
  "10_plus": "More than 10 years",
};
const availabilityLabels: Record<string, string> = {
  available: "Accepting mentees",
  this_week: "Available this week",
};
function readFilters(params: URLSearchParams): MentorDiscoveryFilters {
  return {
    ...defaults,
    ...Object.fromEntries(
      Object.keys(defaults)
        .filter((key) => key !== "page" && params.has(key))
        .map((key) => [key, params.get(key) || ""]),
    ),
    page: Math.max(1, Number(params.get("page")) || 1),
  };
}
export default function ServicesPage() {
  const [params, setParams] = useSearchParams();
  const filters = readFilters(params);
  const [draft, setDraft] = useState(filters);
  const [search, setSearch] = useState(filters.q);
  const [view, setView] = useState<"grid" | "list">("grid");
  const [mobileFilters, setMobileFilters] = useState(false);
  const [pending, setPending] = useState<number[]>([]);
  const saving = useRef(new Set<number>());
  const searchInput = useRef<HTMLInputElement>(null);
  const { user } = useAuth();
  const navigate = useNavigate();
  const client = useQueryClient();
  useEffect(() => {
    setDraft(readFilters(params));
    setSearch(params.get("q") || "");
  }, [params]);
  const query = useQuery({
    queryKey: ["mentor-discovery", filters],
    queryFn: () => getMentorDiscovery(filters),
  });
  const saved = useQuery({
    queryKey: ["saved-mentors", user?.id],
    queryFn: getSavedMentors,
    enabled: !!user?.access_token,
  });
  const update = (changes: Partial<MentorDiscoveryFilters>) => {
    const next = { ...filters, ...changes };
    const values = new URLSearchParams();
    Object.entries(next).forEach(([key, value]) => {
      if (
        value !== "" &&
        value !== defaults[key as keyof MentorDiscoveryFilters]
      )
        values.set(key, String(value));
    });
    setParams(values);
  };
  const reset = () => {
    setDraft({ ...defaults });
    setSearch("");
    setParams({});
    setMobileFilters(false);
  };
  const toggle = (
    key: "experience" | "formats" | "availability",
    value: string,
  ) => {
    const values = draft[key].split(",").filter(Boolean);
    setDraft({
      ...draft,
      [key]: values.includes(value)
        ? values.filter((item) => item !== value).join(",")
        : [...values, value].join(","),
    });
  };
  const favorite = async (id: number) => {
    if (!user?.access_token) {
      navigate(
        `/login?return_to=${encodeURIComponent("/services?" + params.toString())}`,
      );
      return;
    }
    if (saving.current.has(id)) return;
    saving.current.add(id);
    setPending((current) => [...current, id]);
    const wasSaved = saved.data?.mentor_ids.includes(id) ?? false;
    try {
      await saveMentor(id, !wasSaved);
      client.setQueryData<{ mentor_ids: number[] }>(
        ["saved-mentors", user.id],
        (old) => ({
          mentor_ids: wasSaved
            ? (old?.mentor_ids ?? []).filter((value) => value !== id)
            : [...new Set([...(old?.mentor_ids ?? []), id])],
        }),
      );
      toast.success(
        wasSaved ? "Mentor removed from saved mentors" : "Mentor saved",
      );
    } catch {
      toast.error("Could not update saved mentors. Please try again.");
    } finally {
      saving.current.delete(id);
      setPending((current) => current.filter((value) => value !== id));
    }
  };
  const data = query.data;
  const total = data?.meta.total ?? 0;
  const pages = data?.meta.total_pages ?? 0;
  return (
    <MainLayout>
      <div className='bg-[#fdfcff] text-[#100b3f]'>
        <section className='relative isolate overflow-hidden bg-gradient-to-r from-[#21104d] via-[#5c12af] to-violet-700 text-white'>
          <img
            src='/images/home/mentorship-hero.webp'
            alt='A mentor supporting learners'
            className='absolute inset-y-0 right-0 -z-10 h-full w-full object-cover object-center opacity-35 md:w-1/2 md:opacity-100'
          />
          <div className='absolute inset-y-0 left-0 -z-10 hidden w-[60.5%] bg-yellow-400 [clip-path:polygon(0_0,100%_0,85%_100%,0_100%)] md:block' />
          <div className='absolute inset-y-0 left-0 -z-10 hidden w-[59%] bg-gradient-to-r from-[#251052] to-[#650db7] [clip-path:polygon(0_0,100%_0,85%_100%,0_100%)] md:block' />
          <div className='mx-auto max-w-[1536px] px-5 py-7 sm:px-10 lg:px-16'>
            <div className='max-w-2xl md:max-w-[51%]'>
              <h1 className='text-4xl font-extrabold tracking-tight lg:text-5xl'>
                Find Your Perfect{" "}
                <span className='text-yellow-400'>Mentor</span>
              </h1>
              <p className='mt-3 max-w-xl text-base lg:text-lg'>
                Connect with experienced and passionate mentors who can guide
                you in learning, career, leadership and life skills.
              </p>
              <div className='my-5 flex flex-wrap gap-x-5 gap-y-2 text-xs sm:text-sm'>
                <span className='flex items-center gap-2'>
                  <GraduationCap className='text-yellow-400' />
                  Expert Guidance
                </span>
                <span className='flex items-center gap-2'>
                  <Users />
                  Real Experience
                </span>
                <span className='flex items-center gap-2'>
                  <Target />
                  Personal Growth
                </span>
              </div>
              <form
                onSubmit={(event) => {
                  event.preventDefault();
                  update({ q: search.trim(), page: 1 });
                }}
                className='flex items-center gap-2 rounded-2xl bg-white p-1.5 text-[#262050]'
              >
                <Search className='ml-3 shrink-0 text-violet-800' />
                <input
                  ref={searchInput}
                  aria-label='Search mentors'
                  type='search'
                  maxLength={150}
                  className='min-w-0 flex-1 bg-transparent px-1 py-2 text-sm outline-none'
                  placeholder='Search mentors by name, skill, industry or interest…'
                  value={search}
                  onChange={(event) => setSearch(event.target.value)}
                />
                <button className={`${primary} !py-2.5`} type='submit'>
                  Search
                </button>
              </form>
            </div>
          </div>
        </section>
        <div className='mx-auto flex max-w-[1536px] flex-col gap-6 px-4 py-5 lg:flex-row lg:px-6'>
          <button
            className='flex items-center gap-2 rounded-lg border border-violet-200 p-3 text-sm font-bold lg:hidden'
            onClick={() => setMobileFilters(!mobileFilters)}
            aria-expanded={mobileFilters}
          >
            <Filter size={18} />
            Filter Mentors
          </button>
          <aside
            className={`${mobileFilters ? "block" : "hidden"} h-fit shrink-0 rounded-xl border border-violet-100 bg-gradient-to-br from-violet-50/40 to-white shadow-sm lg:block lg:w-[266px]`}
            aria-label='Filter mentors'
          >
            <div className='space-y-5 p-4'>
              <div className='flex items-center justify-between'>
                <h2 className='flex items-center gap-2 text-lg font-extrabold'>
                  <Filter className='text-violet-700' />
                  Filter Mentors
                </h2>
                <button
                  className='text-sm font-semibold text-violet-700'
                  onClick={reset}
                >
                  Reset
                </button>
              </div>
              <label className='block text-sm font-bold'>
                Expertise / Interest
                <select
                  className={`${field} mt-2 font-normal`}
                  value={draft.skill}
                  onChange={(event) =>
                    setDraft({ ...draft, skill: event.target.value })
                  }
                >
                  <option value=''>Select an area</option>
                  {data?.filters.skills.map((skill) => (
                    <option key={skill}>{skill}</option>
                  ))}
                </select>
              </label>
              <label className='block text-sm font-bold'>
                Industry
                <select
                  className={`${field} mt-2 font-normal`}
                  value={draft.industry}
                  onChange={(event) =>
                    setDraft({ ...draft, industry: event.target.value })
                  }
                >
                  <option value=''>Select an industry</option>
                  {data?.filters.industries.map((industry) => (
                    <option key={industry}>{industry}</option>
                  ))}
                </select>
              </label>
              {(
                [
                  {
                    key: "experience",
                    heading: "Experience Level",
                    labels: experienceLabels,
                  },
                  {
                    key: "formats",
                    heading: "Mentorship Format",
                    labels: formatLabels,
                  },
                  {
                    key: "availability",
                    heading: "Availability",
                    labels: availabilityLabels,
                  },
                ] as const
              ).map((group) => (
                <fieldset key={group.key}>
                  <legend className='mb-2 text-sm font-extrabold'>
                    {group.heading}
                  </legend>
                  <div className='space-y-2'>
                    {Object.entries(group.labels).map(([value, text]) => (
                      <label
                        key={value}
                        className='flex items-center gap-2 text-sm'
                      >
                        <input
                          type='checkbox'
                          className='size-4 accent-violet-700'
                          checked={draft[group.key].split(",").includes(value)}
                          onChange={() => toggle(group.key, value)}
                        />
                        {text}
                        {data && (
                          <span>({data.filters[group.key][value] ?? 0})</span>
                        )}
                      </label>
                    ))}
                  </div>
                </fieldset>
              ))}
            </div>
            <div className='border-t border-violet-100 p-4'>
              <button
                className={`${primary} w-full`}
                onClick={() => {
                  update({
                    ...draft,
                    q: filters.q,
                    sort: filters.sort,
                    page: 1,
                  });
                  setMobileFilters(false);
                }}
              >
                <Filter size={19} />
                Apply Filters
              </button>
            </div>
          </aside>
          <section
            className='min-w-0 flex-1'
            aria-label='Mentor results'
            aria-busy={query.isFetching}
          >
            <div className='mb-5 flex flex-wrap items-center justify-between gap-3'>
              <h2 className='text-xl font-extrabold' aria-live='polite'>
                {query.isPending
                  ? "Finding mentors…"
                  : `${total.toLocaleString()} Mentors`}
              </h2>
              <div className='flex items-center gap-3'>
                <label className='flex items-center gap-3 text-sm'>
                  Sort by:
                  <select
                    className={`${field} !w-40 sm:!w-48`}
                    value={filters.sort}
                    onChange={(event) =>
                      update({ sort: event.target.value, page: 1 })
                    }
                  >
                    <option value='relevant'>Most Relevant</option>
                    <option value='rating'>Highest Rated</option>
                    <option value='experience'>Most Experienced</option>
                    <option value='newest'>Newest Mentors</option>
                    <option value='name'>Name: A – Z</option>
                  </select>
                </label>
                <div className='flex rounded-lg border border-violet-200'>
                  {(
                    [
                      { key: "grid", Icon: Grid2X2 },
                      { key: "list", Icon: List },
                    ] as const
                  ).map(({ key, Icon }) => (
                    <button
                      key={key}
                      aria-label={`${key} view`}
                      aria-pressed={view === key}
                      className={`rounded-md p-2 ${view === key ? "bg-violet-700 text-white" : "text-violet-900"}`}
                      onClick={() => setView(key)}
                    >
                      <Icon size={20} />
                    </button>
                  ))}
                </div>
              </div>
            </div>
            {query.isPending ? (
              <MentorCardSkeletonGrid />
            ) : query.isError ? (
              <div className='rounded-xl border p-8' role='alert'>
                <p>Mentors could not be loaded.</p>
                <button
                  className='mt-4 font-bold text-violet-700'
                  onClick={() => query.refetch()}
                >
                  Try Again
                </button>
              </div>
            ) : !data.mentors.length ? (
              <div className='rounded-xl border border-violet-100 bg-violet-50/40 py-16 text-center'>
                <Search className='mx-auto mb-3 text-violet-600' />
                <h3 className='text-lg font-bold'>
                  No mentors match your search
                </h3>
                <p className='mt-2 text-sm'>
                  Try another interest or adjust your filters.
                </p>
                <button className={`${primary} mt-5`} onClick={reset}>
                  Clear All Filters
                </button>
              </div>
            ) : (
              <div
                className={
                  view === "grid"
                    ? "grid grid-cols-1 gap-4 sm:grid-cols-2 xl:grid-cols-3 2xl:grid-cols-4"
                    : "space-y-4"
                }
              >
                {data.mentors.map((mentor) => {
                  const marked =
                    !!user && !!saved.data?.mentor_ids.includes(mentor.id);
                  return (
                    <article
                      key={mentor.id}
                      className={`overflow-hidden rounded-2xl border border-violet-100 bg-white shadow-sm ${view === "list" ? "sm:flex" : ""}`}
                    >
                      <div
                        className={`relative bg-gradient-to-br from-violet-100 to-violet-200 ${view === "list" ? "h-44 sm:h-auto sm:w-52 sm:shrink-0" : "h-36"}`}
                      >
                        {mentor.avatar ? (
                          <img
                            src={assetUrl(mentor.avatar)}
                            alt={mentor.name}
                            className='h-full w-full object-cover object-[center_30%]'
                            loading='lazy'
                            onError={(event) => {
                              event.currentTarget.style.display = "none";
                            }}
                          />
                        ) : (
                          <div className='grid h-full min-h-36 place-items-center text-4xl font-bold text-violet-500'>
                            {mentor.name
                              .split(" ")
                              .map((part) => part[0])
                              .slice(0, 2)
                              .join("")}
                          </div>
                        )}
                        <span
                          className={`absolute left-3 top-2 rounded-full px-3 py-1 text-[11px] font-bold ${mentor.available_this_week ? "bg-yellow-400 text-[#161042]" : mentor.acceptingBookings ? "bg-green-600 text-white" : "bg-white text-slate-700"}`}
                        >
                          {mentor.available_this_week
                            ? "This Week"
                            : mentor.acceptingBookings
                              ? "Available"
                              : "Not Accepting"}
                        </span>
                        <button
                          className='absolute right-2 top-2 rounded-full bg-black/25 p-1.5 text-white hover:bg-violet-700 disabled:opacity-40'
                          aria-label={`${marked ? "Unsave" : "Save"} ${mentor.name}`}
                          aria-pressed={marked}
                          disabled={
                            pending.includes(mentor.id) ||
                            (!!user && (saved.isPending || saved.isError))
                          }
                          onClick={() => favorite(mentor.id)}
                        >
                          <Heart
                            size={22}
                            fill={marked ? "currentColor" : "none"}
                          />
                        </button>
                      </div>
                      <div className='flex min-w-0 flex-1 flex-col p-3'>
                        <h3 className='flex items-center gap-1 text-base font-extrabold'>
                          <Link
                            className='hover:text-violet-700'
                            to={`/mentors/${mentor.id}`}
                          >
                            {mentor.name}
                          </Link>
                          {mentor.isVerified && (
                            <BadgeCheck
                              size={17}
                              className='shrink-0 fill-violet-700 text-white'
                              aria-label='Verified mentor'
                            />
                          )}
                        </h3>
                        <p className='mt-1 text-xs'>
                          {mentor.title || "Mentor"}
                          {mentor.industry && ` · ${mentor.industry}`}
                        </p>
                        <div className='my-2 flex flex-wrap gap-1'>
                          {mentor.skills.slice(0, 3).map((skill) => (
                            <span
                              key={skill}
                              className='rounded-md bg-violet-100 px-2 py-0.5 text-[10px]'
                            >
                              {skill}
                            </span>
                          ))}
                        </div>
                        <div className='mb-3 mt-auto flex flex-wrap justify-between gap-2 text-[11px]'>
                          <span className='flex items-center gap-1'>
                            <CalendarDays
                              size={15}
                              className='text-violet-800'
                            />
                            {mentor.yearsOfExperience}{" "}
                            {mentor.yearsOfExperience === 1 ? "year" : "years"}{" "}
                            experience
                          </span>
                          <span className='flex items-center gap-1'>
                            <Monitor size={15} className='text-violet-800' />
                            {mentor.mentorship_formats
                              .map((format) => formatLabels[format] || format)
                              .join(" / ")}
                          </span>
                        </div>
                        <Link
                          className='flex items-center justify-center gap-2 rounded-lg border border-violet-500 py-2 text-sm font-bold text-violet-700 hover:bg-violet-50'
                          to={`/mentors/${mentor.id}`}
                        >
                          View Profile
                          <ArrowRight size={17} />
                        </Link>
                      </div>
                    </article>
                  );
                })}
              </div>
            )}
            {!query.isPending && !query.isError && (
              <footer className='mt-6 flex flex-wrap items-center justify-between gap-4 text-sm'>
                <p>
                  Showing {total ? (filters.page - 1) * 8 + 1 : 0} –{" "}
                  {Math.min(filters.page * 8, total)} of{" "}
                  {total.toLocaleString()} mentors
                </p>
                <nav
                  className='flex items-center gap-2'
                  aria-label='Mentor pages'
                >
                  <button
                    aria-label='Previous page'
                    disabled={filters.page <= 1}
                    className='rounded-lg border p-2 disabled:opacity-40'
                    onClick={() => update({ page: filters.page - 1 })}
                  >
                    <ChevronLeft size={20} />
                  </button>
                  {Array.from(
                    new Set([
                      1,
                      filters.page - 1,
                      filters.page,
                      filters.page + 1,
                      pages,
                    ]),
                  )
                    .filter((page) => page > 0 && page <= pages)
                    .sort((a, b) => a - b)
                    .map((page, index, array) => (
                      <span key={page} className='flex items-center gap-2'>
                        {index > 0 && page - array[index - 1] > 1 && (
                          <span>…</span>
                        )}
                        <button
                          aria-current={
                            page === filters.page ? "page" : undefined
                          }
                          className={`size-9 rounded-lg border font-bold ${page === filters.page ? "bg-violet-700 text-white" : "bg-violet-50"}`}
                          onClick={() => update({ page })}
                        >
                          {page}
                        </button>
                      </span>
                    ))}
                  <button
                    aria-label='Next page'
                    disabled={filters.page >= pages}
                    className='rounded-lg border p-2 disabled:opacity-40'
                    onClick={() => update({ page: filters.page + 1 })}
                  >
                    <ChevronRight size={20} />
                  </button>
                </nav>
              </footer>
            )}
            {saved.isError && user && (
              <p className='mt-3 text-sm text-red-700' role='alert'>
                Saved mentors could not be loaded.{" "}
                <button className='underline' onClick={() => saved.refetch()}>
                  Retry
                </button>
              </p>
            )}
          </section>
        </div>
      </div>
    </MainLayout>
  );
}
