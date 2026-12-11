import { useEffect, useRef, useState } from 'react';
import { Camera, Upload, X } from 'lucide-react';
import { Avatar, AvatarFallback, AvatarImage } from '@/components/ui/avatar';
import { assetUrl } from '@/lib/platform-context';
export function UserPhotoField({ name, current, file, onChange, onChecking }: { name: string; current: string | null; file: File | null; onChange: (file: File | null) => void; onChecking: (checking: boolean) => void }) {
  const [preview, setPreview] = useState<string>();
  const [error, setError] = useState('');
  const [checking, setChecking] = useState(false);
  const input = useRef<HTMLInputElement>(null);
  const generation = useRef(0);
  useEffect(() => {
    if (!file) { setPreview(undefined); return; }
    const url = URL.createObjectURL(file); setPreview(url);
    return () => URL.revokeObjectURL(url);
  }, [file]);
  useEffect(() => () => { generation.current += 1; }, []);
  async function choose(next?: File) {
    const currentGeneration = ++generation.current;
    setError('');
    if (!next) return;
    if (!['image/jpeg', 'image/png', 'image/webp'].includes(next.type) || !next.size || next.size > 5 * 1024 * 1024) { setError('Choose a JPEG, PNG or WebP image up to 5 MB.'); return; }
    setChecking(true); onChecking(true);
    const url = URL.createObjectURL(next);
    const readable = await new Promise<boolean>(resolve => { const image = new Image(); image.onload = () => resolve(image.naturalWidth > 0 && image.naturalHeight > 0); image.onerror = () => resolve(false); image.src = url; });
    URL.revokeObjectURL(url);
    if (generation.current !== currentGeneration) return;
    setChecking(false); onChecking(false);
    if (!readable) { setError('This image couldn’t be opened. Choose a different JPEG, PNG or WebP photo.'); return; }
    onChange(next);
  }
  return <section className="rounded-2xl border border-violet-100 bg-violet-50/50 p-4" aria-label="Profile picture"><div className="flex flex-wrap items-center gap-4"><Avatar className="size-24 shrink-0 rounded-2xl border-2 border-white shadow-sm"><AvatarImage src={preview || assetUrl(current)} alt={`${name} profile preview`} className="object-cover"/><AvatarFallback className="rounded-2xl bg-violet-100 text-2xl font-semibold text-violet-700">{name.split(' ').map(word => word[0]).slice(0, 2).join('')}</AvatarFallback></Avatar><div className="min-w-0 flex-1"><h3 className="flex items-center gap-2 text-sm font-semibold text-slate-900"><Camera size={18} className="text-violet-700"/>Profile picture</h3><p className="mt-1 text-xs leading-relaxed text-slate-500">Choose a clear photo. JPEG, PNG or WebP, up to 5 MB and within the platform upload limit.</p><div className="mt-3 flex flex-wrap gap-2"><button type="button" className="inline-flex items-center gap-2 rounded-lg border border-violet-200 bg-white px-3 py-2 text-xs font-medium text-violet-700 disabled:opacity-40" disabled={checking} onClick={() => input.current?.click()}><Upload size={15}/>{checking ? 'Checking image…' : 'Choose photo'}</button>{file && <button type="button" className="inline-flex items-center gap-1 rounded-lg px-3 py-2 text-xs text-slate-600 hover:bg-violet-100" onClick={() => { onChange(null); setError(''); }}><X size={14}/>Discard new photo</button>}</div><input ref={input} className="sr-only" aria-label="User profile picture" type="file" accept="image/jpeg,image/png,image/webp" onChange={event => { const next = event.target.files?.[0]; event.target.value = ''; void choose(next); }}/>{file && <p className="mt-2 break-all text-xs text-violet-800">{file.name} · Saved when you choose Save changes.</p>}</div></div>{error && <p role="alert" className="mt-3 text-sm text-red-700">{error}</p>}</section>;
}
