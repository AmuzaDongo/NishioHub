import { Link } from 'react-router-dom';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { toast } from 'sonner';
import { MainLayout } from '@/components/layout/main-layout';
import { Switch } from '@/components/ui/switch';
import { Skeleton } from '@/components/ui/skeleton';
import { useAuth } from '@/lib/auth-context';
import { getEmailPreferences, saveEmailPreferences } from '@/lib/communications-api';
import { operationError } from '@/components/admin/dashboard-operations';
const labels:Record<string,string>={mentorship:'Mentorship updates',programs:'Program updates',events:'Event reminders',learning:'Learning resource announcements',achievements:'Achievement notifications',messages:'Generic message notifications',newsletters:'Newsletters',promotional:'Promotional emails'};
export default function EmailPreferences(){
 const {user}=useAuth();const client=useQueryClient();
 const query=useQuery({queryKey:['email-preferences',user?.id],queryFn:getEmailPreferences,enabled:!!user});
 const mutation=useMutation({mutationFn:saveEmailPreferences,onSuccess:data=>{client.setQueryData(['email-preferences',user?.id],data);toast.success('Email preferences saved')},onError:error=>toast.error(operationError(error))});
 return <MainLayout><div className="mx-auto max-w-2xl space-y-5 px-4 py-10 text-[#19115F]"><Link to="/settings" className="text-violet-700">← Settings</Link><h1 className="text-3xl font-bold">Email Preferences</h1>{!user?<p><Link className="text-violet-700 underline" to="/login">Sign in</Link> to manage your email preferences.</p>:query.isPending?<div role="status" aria-label="Loading email preferences" className="space-y-4">{Array.from({length:8},(_,i)=><Skeleton key={i} className="h-12 w-full"/>)}</div>:query.isError?<div role="alert">{operationError(query.error)} <button onClick={()=>query.refetch()}>Retry</button></div>:<><p className="rounded-xl border border-violet-100 bg-violet-50 p-4 text-sm">{query.data.notice}</p><div className="rounded-xl border bg-white p-5"><div className="flex justify-between border-b pb-4"><strong>Essential account and security emails</strong><span className="text-sm text-green-700">Always enabled</span></div>{Object.entries(query.data.topics).map(([key,checked])=><label key={key} className="flex items-center justify-between gap-4 border-b py-4 last:border-0"><span>{labels[key]??key}</span><Switch aria-label={labels[key]??key} checked={checked} disabled={mutation.isPending||!query.data.optional_eligible||['newsletters','promotional'].includes(key)} onCheckedChange={value=>mutation.mutate({[key]:value})}/></label>)}</div><p className="text-sm text-slate-600">You can turn optional emails off here at any time. In-app notification settings are managed separately.</p></>}</div></MainLayout>;
}
