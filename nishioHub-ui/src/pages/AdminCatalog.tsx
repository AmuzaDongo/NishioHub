import { useDeferredValue, useEffect, useRef, useState, type FormEvent } from 'react';
import { Link, Navigate } from 'react-router-dom';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { ArrowDown, ArrowUp, ArrowUpDown, BookOpen, CheckCircle2, ChevronLeft, ChevronRight, GraduationCap, ImagePlus, Pencil, Plus, RotateCcw, Search, Tags, Trash2, X } from 'lucide-react';
import { AdminWorkspace } from '@/components/layout/admin-workspace';
import { PageLoader } from '@/components/loaders/PageLoader';
import { TableSkeleton } from '@/components/loaders/TableSkeleton';
import { ButtonLoader } from '@/components/loaders/ButtonLoader';
import { Button } from '@/components/ui/button';
import { Input } from '@/components/ui/input';
import { Label } from '@/components/ui/label';
import { Textarea } from '@/components/ui/textarea';
import { Switch } from '@/components/ui/switch';
import { Dialog, DialogContent, DialogDescription, DialogHeader, DialogTitle } from '@/components/ui/dialog';
import { useAuth } from '@/lib/auth-context';
import { useServices } from '@/lib/services-context';
import { assetUrl, platformDate, usePlatform } from '@/lib/platform-context';
import { isPlatformAdmin } from '@/lib/utils';
import { createCategory, updateCategory, deleteCategory, getCategoryWorkspace, type CategoryPayload, type CategoryFilters } from '@/lib/category-api';
import type { Category } from '@/types';
import { toast } from 'sonner';

const defaults: CategoryFilters = { q: '', status: 'all', sort: 'position', direction: 'asc', page: 1, per_page: 10 };
const initialForm = { name: '', slug: '', description: '', topics: '', position: '0', is_active: true, image_alt: '' };
const panel = 'rounded-2xl border border-violet-100 bg-white shadow-sm';
const primary = 'inline-flex items-center justify-center gap-2 rounded-lg bg-gradient-to-b from-violet-600 to-violet-800 px-4 py-2.5 text-sm font-bold text-white hover:from-violet-500 disabled:opacity-50';
const control = 'rounded-lg border border-violet-200 bg-white px-3 py-2 text-sm focus-visible:outline-violet-600';
function errorMessage(error: unknown) {
  const detail = (error as { response?: { data?: { detail?: unknown } } })?.response?.data?.detail;
  return Array.isArray(detail) ? detail.join(', ') : typeof detail === 'string' ? detail : 'The request could not be completed. Please try again.';
}
function CategoryImage({ category }: { category: Category }) {
  const [failed, setFailed] = useState(false);
  const source = category.image_url || category.iconPath;
  return <span className="flex size-11 shrink-0 items-center justify-center overflow-hidden rounded-xl bg-violet-100 text-violet-700">{source && !failed ? <img src={assetUrl(source)} alt={category.image_metadata?.alt || category.name} className="size-full object-cover" loading="lazy" onError={() => setFailed(true)}/> : <Tags size={22}/>}</span>;
}

export default function AdminCatalog() {
  const { user, isLoading: authLoading } = useAuth();
  const platform = usePlatform();
  const client = useQueryClient();
  const { refresh } = useServices();
  const [filters, setFilters] = useState<CategoryFilters>(defaults);
  const deferredSearch = useDeferredValue(filters.q);
  const allowed = !!user && isPlatformAdmin(user);
  const query = useQuery({ queryKey: ['admin-categories', user?.id, { ...filters, q: deferredSearch }], queryFn: () => getCategoryWorkspace({ ...filters, q: deferredSearch }), enabled: allowed, placeholderData: previous => previous });
  const data = query.data;
  const [editor, setEditor] = useState<{ category: Category | null } | null>(null);
  const [form, setForm] = useState(initialForm);
  const [image, setImage] = useState<File | null>(null);
  const [removeImage, setRemoveImage] = useState(false);
  const [preview, setPreview] = useState('');
  const [error, setError] = useState('');
  const [deleting, setDeleting] = useState<Category | null>(null);
  const [deleteError, setDeleteError] = useState('');
  const fileInput = useRef<HTMLInputElement>(null);
  const submitting = useRef(false);
  useEffect(() => {
    if (!image) { setPreview(''); return; }
    const url = URL.createObjectURL(image); setPreview(url);
    return () => URL.revokeObjectURL(url);
  }, [image]);
  useEffect(() => {
    if (data && filters.page > Math.max(1, data.meta.total_pages)) setFilters(current => ({ ...current, page: Math.max(1, data.meta.total_pages) }));
  }, [data, filters.page]);
  const invalidate = async () => {
    await Promise.all(['admin-categories', 'program-catalog', 'program-options', 'admin-programs', 'admin-program', 'public-programs', 'public-program', 'public-catalog', 'admin-operation-options'].map(key => client.invalidateQueries({ queryKey: [key] })));
    void refresh();
  };
  const save = useMutation({
    mutationFn: (payload: CategoryPayload) => editor?.category ? updateCategory(editor.category.id, payload) : createCategory(payload),
    onSuccess: async () => { setEditor(null); await invalidate(); toast.success('Category saved'); },
    onError: e => setError(errorMessage(e)),
  });
  const remove = useMutation({
    mutationFn: () => deleteCategory(deleting!.id),
    onSuccess: async () => { setDeleting(null); await invalidate(); toast.success('Category deleted'); },
    onError: e => setDeleteError(errorMessage(e)),
  });
  function filter(changes: Partial<CategoryFilters>) { setFilters(current => ({ ...current, ...changes, page: 1 })); }
  function openEditor(category: Category | null) {
    setEditor({ category }); setError(''); setImage(null); setRemoveImage(false);
    setForm(category ? { name: category.name, slug: category.slug, description: category.description || '', topics: (category.topics || []).join(', '), position: String(category.position ?? 0), is_active: category.is_active !== false, image_alt: category.image_metadata?.alt || '' } : initialForm);
  }
  async function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (submitting.current) return;
    if (!form.name.trim()) { setError('Enter a category name.'); return; }
    const topics = [...new Set(form.topics.split(',').map(topic => topic.trim()).filter(Boolean))];
    if (topics.length > 50 || topics.some(topic => topic.length > 100)) { setError('Use up to 50 topics, each at most 100 characters.'); return; }
    submitting.current = true; setError('');
    try {
      await save.mutateAsync({ name: form.name.trim(), slug: form.slug.trim() || undefined, description: form.description.trim(), topics, position: Number(form.position), is_active: form.is_active, image_alt: form.image_alt.trim(), image: image || undefined, remove_image: removeImage });
    } catch { /* The mutation displays the API validation message. */ }
    finally { submitting.current = false; }
  }
  function chooseImage(file: File | undefined) {
    if (!file) return;
    if (!['image/png', 'image/jpeg', 'image/webp'].includes(file.type) || file.size > 5 * 1024 * 1024) {
      setError('Choose a PNG, JPEG or WebP image up to 5 MB.');
      if (fileInput.current) fileInput.current.value = '';
      return;
    }
    setError(''); setImage(file); setRemoveImage(false);
  }
  function sort(key: string) { filter({ sort: key, direction: filters.sort === key && filters.direction === 'asc' ? 'desc' : 'asc' }); }
  const sortHeading = (key: string, label: string) => <th scope="col" className="px-4 py-3 text-left" aria-sort={filters.sort === key ? filters.direction === 'asc' ? 'ascending' : 'descending' : 'none'}><button type="button" className="inline-flex items-center gap-1.5" onClick={() => sort(key)}>{label}{filters.sort === key ? filters.direction === 'asc' ? <ArrowUp size={14}/> : <ArrowDown size={14}/> : <ArrowUpDown size={14}/>}</button></th>;
  if (authLoading) return <PageLoader label="Loading categories…"/>;
  if (!user) return <Navigate to="/login" replace/>;
  if (!allowed) return <Navigate to="/" replace/>;
  const existingImage = editor?.category?.image_url || editor?.category?.iconPath;
  const imageSource = preview || (!removeImage ? assetUrl(existingImage) : '');
  const pageCount = Math.max(1, data?.meta.total_pages || 1);
  return <AdminWorkspace active="categories" search={filters.q} onSearch={q => filter({ q })} searchPlaceholder="Search learning categories…">
    <header className="mb-5 flex flex-wrap items-center justify-between gap-4"><div className="flex items-start gap-3"><span className="rounded-xl bg-violet-700 p-3 text-white"><Tags size={28}/></span><div><h1 className="text-2xl font-extrabold tracking-tight sm:text-3xl">Learning Categories</h1><p className="mt-1 text-sm text-slate-600">Organize learning programs and mentoring services.</p></div></div><button type="button" className={primary} onClick={() => openEditor(null)}><Plus size={18}/>Add Category</button></header>
    <div className="mb-5 grid grid-cols-2 gap-3 lg:grid-cols-4">{[{ label: 'Total Categories', value: data?.stats.total, Icon: Tags, tone: 'bg-violet-100 text-violet-700' }, { label: 'Active', value: data?.stats.active, Icon: CheckCircle2, tone: 'bg-green-100 text-green-700' }, { label: 'Inactive', value: data?.stats.inactive, Icon: BookOpen, tone: 'bg-amber-100 text-amber-700' }, { label: 'Used by Programs', value: data?.stats.assigned, Icon: GraduationCap, tone: 'bg-blue-100 text-blue-700' }].map(({ label, value, Icon, tone }) => <article key={label} className={`${panel} flex items-center gap-3 p-4`}><span className={`rounded-full p-3 ${tone}`}><Icon size={23}/></span><div><strong className="block text-2xl font-extrabold">{value === undefined ? <span className="inline-block h-7 w-14 animate-pulse rounded bg-violet-100"/> : value.toLocaleString()}</strong><span className="text-xs text-slate-600">{label}</span></div></article>)}</div>
    <section className={`${panel} overflow-hidden`} aria-label="Learning categories table">
      <div className="flex flex-wrap items-center gap-3 border-b border-violet-100 p-4"><h2 className="mr-auto font-bold">All Learning Categories</h2><label className="relative min-w-0 flex-1 sm:max-w-sm"><Search size={18} className="absolute left-3 top-2.5 text-violet-700"/><Input aria-label="Search categories" placeholder="Search name, slug or description…" value={filters.q} onChange={e => filter({ q: e.target.value })} className="pl-9"/></label><select aria-label="Filter categories by status" className={control} value={filters.status} onChange={e => filter({ status: e.target.value })}><option value="all">All Statuses</option><option value="active">Active</option><option value="inactive">Inactive</option></select><Button variant="outline" onClick={() => setFilters(defaults)}><RotateCcw size={16} className="mr-2"/>Reset</Button></div>
      {query.isPending ? <div className="p-4"><TableSkeleton rows={5} columns={7} label="Loading learning categories"/></div> : query.isError ? <div role="alert" className="space-y-3 p-8 text-center"><p className="text-sm text-red-700">{errorMessage(query.error)}</p><Button variant="outline" onClick={() => query.refetch()}>Retry</Button></div> : <>
        <div className="overflow-x-auto" aria-busy={query.isFetching}><table className="w-full min-w-[900px] text-sm"><caption className="sr-only">Learning categories with program and service usage</caption><thead className="bg-violet-50 text-xs text-violet-950"><tr>{sortHeading('name', 'Category')}<th scope="col" className="px-4 py-3 text-left">Topics</th><th scope="col" className="px-4 py-3 text-left">Usage</th><th scope="col" className="px-4 py-3 text-left">Status</th>{sortHeading('position', 'Order')}{sortHeading('updated_at', 'Updated')}<th scope="col" className="px-4 py-3 text-right">Actions</th></tr></thead><tbody className="divide-y divide-violet-100">{data?.items.map(category => <tr key={category.id} className="hover:bg-violet-50/50"><td className="max-w-[320px] px-4 py-3"><div className="flex items-center gap-3"><CategoryImage key={`${category.id}-${category.updated_at}`} category={category}/><div className="min-w-0"><button type="button" className="text-left font-bold text-slate-950 hover:text-violet-700" onClick={() => openEditor(category)}>{category.name}</button><p className="truncate text-xs text-violet-600">/{category.slug}</p><p className="mt-1 line-clamp-1 text-xs text-slate-500">{category.description || 'No description'}</p></div></div></td><td className="max-w-[220px] px-4 py-3"><div className="flex flex-wrap gap-1">{category.topics?.length ? <>{category.topics.slice(0, 2).map(topic => <span key={topic} className="rounded-full bg-violet-100 px-2 py-1 text-[10px] text-violet-800">{topic}</span>)}{category.topics.length > 2 && <span title={category.topics.slice(2).join(', ')} className="py-1 text-xs text-slate-500">+{category.topics.length - 2}</span>}</> : <span className="text-xs text-slate-400">No topics</span>}</div></td><td className="px-4 py-3"><span className="block text-xs">{category.service_count ?? 0} services</span><span className="text-xs text-slate-500">{category.program_count ?? 0} programs</span></td><td className="px-4 py-3"><span className={`rounded-full px-2.5 py-1 text-xs font-semibold ${category.is_active ? 'bg-green-100 text-green-700' : 'bg-slate-100 text-slate-600'}`}>{category.is_active ? 'Active' : 'Inactive'}</span></td><td className="px-4 py-3">{category.position ?? 0}</td><td className="whitespace-nowrap px-4 py-3 text-xs">{category.updated_at ? platformDate(category.updated_at, platform) : '—'}</td><td className="px-4 py-3"><div className="flex justify-end gap-2"><Button size="icon" variant="outline" className="size-8 text-violet-700" aria-label={`Edit ${category.name}`} onClick={() => openEditor(category)}><Pencil size={15}/></Button><Button size="icon" variant="outline" className="size-8 text-red-600" aria-label={`Delete ${category.name}`} disabled={(category.service_count || 0) + (category.program_count || 0) > 0} title={(category.service_count || 0) + (category.program_count || 0) > 0 ? 'This category is in use. Deactivate it in Edit Category instead.' : 'Delete unused category'} onClick={() => { setDeleteError(''); setDeleting(category); }}><Trash2 size={15}/></Button></div></td></tr>)}{!data?.items.length && <tr><td colSpan={7} className="p-12 text-center"><Tags className="mx-auto mb-3 text-violet-400" size={32}/><p className="font-bold">{filters.q || filters.status !== 'all' ? 'No matching categories' : 'No categories yet'}</p><p className="mt-1 text-sm text-slate-500">{filters.q || filters.status !== 'all' ? 'Try another search or reset your filters.' : 'Add a category to organize programs and mentoring services.'}</p></td></tr>}</tbody></table></div>
        <footer className="flex flex-wrap items-center justify-between gap-3 border-t border-violet-100 p-4 text-xs"><span role="status">Showing {data?.meta.total ? (filters.page - 1) * filters.per_page + 1 : 0}–{Math.min(filters.page * filters.per_page, data?.meta.total || 0)} of {data?.meta.total || 0} categories</span><div className="flex items-center gap-3"><label className="flex items-center gap-2">Rows per page<select aria-label="Categories per page" className={control} value={filters.per_page} onChange={e => filter({ per_page: Number(e.target.value) })}>{[10, 25, 50].map(count => <option key={count}>{count}</option>)}</select></label><Button size="icon" variant="outline" aria-label="Previous categories page" disabled={filters.page <= 1 || query.isFetching} onClick={() => setFilters(current => ({ ...current, page: current.page - 1 }))}><ChevronLeft size={18}/></Button><span>Page {filters.page} of {pageCount}</span><Button size="icon" variant="outline" aria-label="Next categories page" disabled={filters.page >= pageCount || query.isFetching} onClick={() => setFilters(current => ({ ...current, page: current.page + 1 }))}><ChevronRight size={18}/></Button></div></footer>
      </>}
    </section>
    <Dialog open={!!editor} onOpenChange={open => { if (!open && !save.isPending) setEditor(null); }}><DialogContent className="max-h-[90dvh] max-w-2xl overflow-y-auto rounded-2xl"><DialogHeader><DialogTitle>{editor?.category ? 'Edit Learning Category' : 'Add Learning Category'}</DialogTitle><DialogDescription>Categories are shared by learning programs and mentoring services.</DialogDescription></DialogHeader><form onSubmit={submit} className="space-y-5"><fieldset disabled={save.isPending} className="space-y-5 disabled:opacity-70">
      {error && <p role="alert" className="rounded-lg border border-red-200 bg-red-50 p-3 text-sm text-red-700">{error}</p>}
      <div className="grid gap-4 sm:grid-cols-2"><div className="space-y-2"><Label htmlFor="category-name">Category Name <span className="text-red-600">*</span></Label><Input autoFocus id="category-name" required maxLength={100} placeholder="e.g. Digital Skills" value={form.name} onChange={e => setForm({ ...form, name: e.target.value })}/></div><div className="space-y-2"><Label htmlFor="category-slug">URL Slug</Label><Input id="category-slug" maxLength={100} pattern="[a-z0-9]+(-[a-z0-9]+)*" title="Use lowercase letters, numbers and hyphens" placeholder="Auto-generated when blank" value={form.slug} onChange={e => setForm({ ...form, slug: e.target.value })}/><p className="text-xs text-slate-500">Keep existing slugs to preserve shared links.</p></div></div>
      <div className="space-y-2"><Label htmlFor="category-description">Description</Label><Textarea id="category-description" maxLength={1000} rows={3} placeholder="What will learners discover in this category?" value={form.description} onChange={e => setForm({ ...form, description: e.target.value })}/><p className="text-right text-xs text-slate-400">{form.description.length}/1,000</p></div>
      <div className="space-y-2"><Label htmlFor="category-topics">Topics & Focus Areas</Label><Input id="category-topics" value={form.topics} onChange={e => setForm({ ...form, topics: e.target.value })} placeholder="e.g. Excel, Data Analysis, Python"/><p className="text-xs text-slate-500">Separate topics with commas. Up to 50 topics.</p></div>
      <section className="space-y-3 rounded-xl border border-violet-100 bg-violet-50/40 p-4"><Label htmlFor="category-image">Category Image</Label><div className="flex flex-wrap items-center gap-4">{imageSource ? <img src={imageSource} alt="Category image preview" className="h-24 w-32 rounded-lg border border-violet-200 object-cover"/> : <span className="flex h-24 w-32 items-center justify-center rounded-lg border border-dashed border-violet-300 text-violet-500"><ImagePlus size={30}/></span>}<div className="min-w-0 flex-1"><Input ref={fileInput} id="category-image" type="file" accept="image/png,image/jpeg,image/webp" onChange={e => chooseImage(e.target.files?.[0])}/><p className="mt-2 text-xs text-slate-500">PNG, JPEG or WebP, up to 5 MB.</p>{(image || existingImage) && <button type="button" className="mt-2 inline-flex items-center gap-1 text-xs font-semibold text-violet-700" onClick={() => { setImage(null); setRemoveImage(!removeImage); if (fileInput.current) fileInput.current.value = ''; }}><X size={14}/>{removeImage ? 'Keep current image' : 'Remove image'}</button>}</div></div><div className="space-y-2"><Label htmlFor="category-image-alt">Image Description</Label><Input id="category-image-alt" maxLength={250} placeholder="Describe the image for screen readers" value={form.image_alt} onChange={e => setForm({ ...form, image_alt: e.target.value })}/></div></section>
      <div className="grid gap-4 sm:grid-cols-2"><div className="space-y-2"><Label htmlFor="category-position">Display Order</Label><Input id="category-position" type="number" min={0} max={1000000} step={1} required value={form.position} onChange={e => setForm({ ...form, position: e.target.value })}/><p className="text-xs text-slate-500">Lower numbers appear first.</p></div><div className="flex items-center justify-between gap-3 rounded-xl border border-violet-200 p-3"><div><Label htmlFor="category-active">Active Category</Label><p className="mt-1 text-xs text-slate-500">Available in public category lists and new assignments.</p></div><Switch id="category-active" checked={form.is_active} onCheckedChange={is_active => setForm({ ...form, is_active })}/></div></div>
      {editor?.category && ((editor.category.program_count || 0) + (editor.category.service_count || 0) > 0) && <p className="rounded-lg bg-amber-50 p-3 text-xs text-amber-900">This category is in use. Deactivating it preserves existing program and service assignments.</p>}
      </fieldset><div className="flex justify-end gap-3 border-t border-violet-100 pt-4"><Button type="button" variant="outline" disabled={save.isPending} onClick={() => setEditor(null)}>Cancel</Button><ButtonLoader type="submit" className={primary} loading={save.isPending} loadingText="Saving Category…">{editor?.category ? 'Save Changes' : 'Create Category'}</ButtonLoader></div></form></DialogContent></Dialog>
    <Dialog open={!!deleting} onOpenChange={open => { if (!open && !remove.isPending) setDeleting(null); }}><DialogContent className="rounded-2xl"><DialogHeader><DialogTitle>Delete Category</DialogTitle><DialogDescription>Delete “{deleting?.name}”? Only unused categories can be deleted.</DialogDescription></DialogHeader>{deleteError && <p role="alert" className="text-sm text-red-700">{deleteError}</p>}<div className="flex justify-end gap-3"><Button variant="outline" disabled={remove.isPending} onClick={() => setDeleting(null)}>Cancel</Button><ButtonLoader className={`${primary} !from-red-600 !to-red-700`} loading={remove.isPending} loadingText="Deleting…" onClick={() => remove.mutate()}>Delete Category</ButtonLoader></div>{deleteError && <Link className="text-sm text-violet-700 underline" to="/admin/programs">Review program assignments</Link>}</DialogContent></Dialog>
  </AdminWorkspace>;
}
