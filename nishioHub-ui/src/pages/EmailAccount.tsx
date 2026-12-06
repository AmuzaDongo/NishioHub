import { useMemo, useState } from 'react';
import { useForm } from 'react-hook-form';
import { zodResolver } from '@hookform/resolvers/zod';
import { Helmet } from 'react-helmet-async';
import { Link, useSearchParams } from 'react-router-dom';
import { MainLayout } from '@/components/layout/main-layout';
import { Button } from '@/components/ui/button';
import { Input } from '@/components/ui/input';
import api from '@/lib/axios';
import { usePlatform } from '@/lib/platform-context';
import { emailAccountSchema, type EmailAccountMode, type EmailAccountValues } from '@/lib/email-account-schema';
import { operationError } from '@/components/admin/dashboard-operations';
export default function EmailAccount({mode}:{mode:EmailAccountMode}){
 const [params]=useSearchParams();const token=params.get('token')??'';const platform=usePlatform();
 const [message,setMessage]=useState('');const [error,setError]=useState('');
 const schema=useMemo(()=>emailAccountSchema(mode,platform.password_min_length),[mode,platform.password_min_length]);
 const form=useForm<EmailAccountValues>({resolver:zodResolver(schema),defaultValues:{email:'',password:'',password_confirmation:''}});
 const busy=form.formState.isSubmitting;
 const title=mode==='forgot'?'Reset Your Password':mode==='reset'?'Choose a New Password':'Verify Your Email';
 async function submit(values:EmailAccountValues){setError('');try{
  const endpoint=mode==='forgot'?'forgot-password':mode==='reset'?'reset-password':'verify-email';
  const payload=mode==='forgot'?{email:values.email}:mode==='reset'?{token,password:values.password,password_confirmation:values.password_confirmation}:{token};
  const response=await api.post<{detail:string}>(`/auth/${endpoint}`,payload);setMessage(response.data.detail);form.reset();
  if(mode!=='forgot')window.history.replaceState({},'',window.location.pathname);
 }catch(cause){setError(operationError(cause))}}
 return <MainLayout><Helmet><title>{title} | NishioHub</title><meta name="referrer" content="no-referrer"/></Helmet><div className="mx-auto my-12 max-w-md rounded-2xl border border-violet-100 bg-white p-7 shadow-sm"><h1 className="mb-5 text-2xl font-bold text-[#19115F]">{title}</h1>{message?<p role="status" className="rounded-lg bg-green-50 p-4 text-green-800">{message}</p>:<form className="space-y-4" onSubmit={form.handleSubmit(submit)} noValidate>{mode==='forgot'?<><p className="text-sm">Enter your account email to request a secure reset link.</p><label className="block text-sm font-semibold">Email Address<Input className="mt-2" type="email" autoComplete="email" maxLength={100} aria-invalid={!!form.formState.errors.email} {...form.register('email')}/></label>{form.formState.errors.email&&<p role="alert" className="text-sm text-red-700">{form.formState.errors.email.message}</p>}</>:mode==='reset'?<><label className="block text-sm font-semibold">New Password<Input className="mt-2" type="password" autoComplete="new-password" aria-invalid={!!form.formState.errors.password} {...form.register('password')}/></label><p className="text-xs text-slate-600">At least {platform.password_min_length} characters; maximum 72 bytes.</p>{form.formState.errors.password&&<p role="alert" className="text-sm text-red-700">{form.formState.errors.password.message}</p>}<label className="block text-sm font-semibold">Confirm Password<Input className="mt-2" type="password" autoComplete="new-password" aria-invalid={!!form.formState.errors.password_confirmation} {...form.register('password_confirmation')}/></label>{form.formState.errors.password_confirmation&&<p role="alert" className="text-sm text-red-700">{form.formState.errors.password_confirmation.message}</p>}</>:<p className="text-sm">Confirm this email address to continue using your account.</p>}{mode!=='forgot'&&!token&&<p role="alert" className="text-red-700">The link is missing its token. Request a new email.</p>}{error&&<p role="alert" className="text-sm text-red-700">{error}</p>}<Button type="submit" className="w-full" disabled={busy||(mode!=='forgot'&&!token)}>{busy?'Processing…':mode==='forgot'?'Send Reset Instructions':mode==='reset'?'Update Password':'Confirm Email Address'}</Button></form>}<Link to="/login" className="mt-5 block text-sm text-violet-700 underline">Back to Sign In</Link></div></MainLayout>;
}
