import { useRef, useState } from 'react';
import { Link, useSearchParams } from 'react-router-dom';
import { Helmet } from 'react-helmet-async';
import { useForm } from 'react-hook-form';
import { zodResolver } from '@hookform/resolvers/zod';
import { ArrowRight, CalendarDays, CheckCircle2, CircleHelp, GraduationCap, Handshake, Link2, Mail, MapPin, MessageCircleMore, PhoneCall, Send } from 'lucide-react';
import { MainLayout } from '@/components/layout/main-layout';
import { ContactEnvelope, ContactMap } from '@/components/contact-illustrations';
import { ButtonLoader } from '@/components/loaders/ButtonLoader';
import { PhoneInput } from '@/components/ui/phone-input';
import { Form, FormControl, FormField, FormItem, FormLabel, FormMessage } from '@/components/ui/form';
import { Input } from '@/components/ui/input';
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select';
import { Textarea } from '@/components/ui/textarea';
import { operationError } from '@/components/admin/dashboard-operations';
import { contactInquiryPayload, contactInquirySchema, contactInquiryTypes, type ContactInquiryValues } from '@/lib/contact-inquiry';
import { submitPublicInquiry } from '@/lib/public-home-api';
const input='h-12 rounded-xl border-[#c9cee8] bg-white px-4 text-[15px] text-[#151044] placeholder:text-[#646887] focus-visible:ring-violet-500/30';
const panel='rounded-2xl border border-[#e5dfff] bg-gradient-to-br from-white to-[#f8f5ff] shadow-[0_2px_3px_0_#25106412]';
const required=<span className="text-red-600" aria-hidden="true">*</span>;
export default function ContactPage(){
 const [params]=useSearchParams();
 const initialCategory=params.get('category')??'';
 const [website,setWebsite]=useState('');const [error,setError]=useState('');const [reference,setReference]=useState('');
 const submitting=useRef(false);const successRef=useRef<HTMLDivElement>(null);
 const form=useForm<ContactInquiryValues>({resolver:zodResolver(contactInquirySchema),defaultValues:{name:'',email:'',phone_number:'',category:contactInquiryTypes.some(type=>type.value===initialCategory)?initialCategory:'',message:''}});
 const category=form.watch('category');
 async function submit(values:ContactInquiryValues){
  if(submitting.current)return;submitting.current=true;setError('');
  try{const result=await submitPublicInquiry(contactInquiryPayload(values,params.get('subject')??'',website));setReference(result.reference);form.reset();setWebsite('');requestAnimationFrame(()=>successRef.current?.focus())}
  catch(cause){setError(operationError(cause))}finally{submitting.current=false}
 }
 return <MainLayout announcement={false}><Helmet><title>Contact Us | NishioHub</title><meta name="description" content="Get in touch with NishioHub for mentorship, program and partnership inquiries, account help and support."/></Helmet>
 <div className="bg-[#fdfcff] text-[#110b3c]">
 <section className="relative isolate min-h-[290px] overflow-hidden bg-[#24105c] lg:min-h-[274px]" aria-labelledby="contact-title">
  <img src="/images/contact/contact-hero.webp" alt="" fetchPriority="high" className="absolute inset-y-0 right-0 h-full w-full object-cover object-[center_38%] opacity-20 md:w-[59%] md:opacity-100"/>
  <svg aria-hidden="true" viewBox="0 0 1536 276" preserveAspectRatio="none" className="absolute inset-0 hidden h-full w-full md:block"><defs><linearGradient id="contact-hero-purple" x1="0" y1="200" x2="870" y2="0" gradientUnits="userSpaceOnUse"><stop stopColor="#21105B"/><stop offset="1" stopColor="#5011A4"/></linearGradient></defs><path d="M0 0H889C813 69 820 212 744 276H0Z" fill="url(#contact-hero-purple)"/><path d="M889 0H923C824 69 833 210 755 276H744C820 212 813 69 889 0Z" fill="#FFC516"/><path d="M705 0H830L535 276H395Z" fill="#6A16C3" opacity=".18"/></svg>
  <div className="relative mx-auto max-w-[1536px] px-6 py-8 sm:px-10 lg:px-[72px] lg:py-7"><div className="max-w-[690px] md:max-w-[51%]"><span className="mb-3 inline-flex items-center gap-3 rounded-full border border-white/15 bg-gradient-to-r from-[#9b36f2] to-[#982cf0] px-5 py-2 text-base font-bold text-white"><Mail size={29}/>Contact Us</span><h1 id="contact-title" className="text-[46px] font-extrabold leading-[1.12] tracking-tight text-white lg:text-[64px]">Get in <span className="text-[#ffd000]">Touch</span></h1><p className="mt-3 max-w-[680px] text-lg leading-relaxed text-white lg:text-[20px]">Have a question, need support or want to partner with NishioHub?<br className="hidden xl:block"/> We’re here to help.</p></div></div>
 </section>
 <div className="mx-auto grid max-w-[1536px] items-start gap-7 px-4 py-7 sm:px-7 lg:grid-cols-[1.18fr_1fr] lg:px-10">
 <section className={`${panel} overflow-hidden`} aria-labelledby="message-title">
  <header className="bg-gradient-to-r from-white to-[#f2edff] px-6 py-5 lg:px-7"><h2 id="message-title" className="flex items-center gap-4 text-[26px] font-extrabold tracking-tight lg:text-[30px]"><MessageCircleMore className="shrink-0 text-[#8000ed]" size={39}/>Send Us a Message</h2><p className="mt-2 text-base leading-relaxed lg:pl-5 lg:text-lg">Fill in the form below and we’ll get back to you as soon as possible.</p></header>
  {reference?<div ref={successRef} tabIndex={-1} role="status" className="flex min-h-[490px] flex-col items-center justify-center gap-5 px-6 py-12 text-center outline-none"><CheckCircle2 className="text-green-600" size={58}/><h3 className="text-2xl font-bold">Message Received</h3><p className="max-w-sm text-sm leading-relaxed">Your message has been saved and queued for our team’s inbox. Keep your reference number for any follow-up.</p><p className="max-w-full rounded-xl bg-violet-50 px-5 py-3 text-sm">Reference: <strong className="break-all">{reference}</strong></p><button type="button" className="rounded-xl bg-violet-700 px-6 py-3 font-semibold text-white hover:bg-violet-800" onClick={()=>{setReference('');requestAnimationFrame(()=>form.setFocus('name'))}}>Send Another Message</button></div>:<Form {...form}><form onSubmit={form.handleSubmit(submit)} noValidate className="p-6 lg:p-6">
   <div aria-hidden="true" className="absolute -left-[9999px]"><label>Website<input name="website" tabIndex={-1} autoComplete="off" value={website} onChange={event=>setWebsite(event.target.value)}/></label></div>
   <fieldset disabled={form.formState.isSubmitting} className="space-y-5 disabled:opacity-70">
    <div className="grid gap-5 sm:grid-cols-2 sm:gap-x-7">
     <FormField control={form.control} name="name" render={({field})=><FormItem><FormLabel className="text-base font-bold">Full Name {required}</FormLabel><FormControl><Input {...field} autoComplete="name" maxLength={150} aria-required="true" placeholder="Enter your full name" className={input}/></FormControl><FormMessage/></FormItem>}/>
     <FormField control={form.control} name="email" render={({field})=><FormItem><FormLabel className="text-base font-bold">Email Address {required}</FormLabel><FormControl><Input {...field} type="email" autoComplete="email" maxLength={254} aria-required="true" placeholder="e.g. yourname@email.com" className={input}/></FormControl><FormMessage/></FormItem>}/>
     <FormField control={form.control} name="phone_number" render={({field})=><FormItem><FormLabel className="text-base font-bold">Phone Number <span className="font-normal">(Optional)</span></FormLabel><FormControl><PhoneInput value={field.value} onChange={field.onChange} onBlur={field.onBlur} name={field.name} autoComplete="tel" defaultCountry="UG" placeholder="Enter phone number" className="h-12 rounded-xl border-[#c9cee8] text-[15px]"/></FormControl><FormMessage/></FormItem>}/>
     <FormField control={form.control} name="category" render={({field})=><FormItem><FormLabel className="text-base font-bold">Inquiry Type {required}</FormLabel><Select value={field.value} onValueChange={field.onChange}><FormControl><SelectTrigger onBlur={field.onBlur} aria-required="true" className={`${input} [&>svg]:text-violet-700`}><SelectValue placeholder="Select an inquiry type"/></SelectTrigger></FormControl><SelectContent>{contactInquiryTypes.map(type=><SelectItem key={type.value} value={type.value}>{type.label}</SelectItem>)}</SelectContent></Select><FormMessage/></FormItem>}/>
    </div>
    <FormField control={form.control} name="message" render={({field})=><FormItem><FormLabel className="text-base font-bold">Message {required}</FormLabel><FormControl><Textarea {...field} maxLength={1000} aria-required="true" placeholder="Tell us how we can help you..." className={`${input} min-h-[154px] resize-y py-3`}/></FormControl><div className="flex justify-between gap-2 text-xs text-[#646887]"><FormMessage/><span className="ml-auto">{field.value.length}/1000</span></div></FormItem>}/>
    {category==='events'&&<p className="text-sm">Want to host an event? <Link className="font-semibold text-violet-700 underline" to="/host-an-event">Submit an event hosting request.</Link></p>}
    {category==='safeguarding'&&<p className="rounded-lg bg-violet-50 p-3 text-sm">Safeguarding messages are handled by restricted staff. Please share only what is needed for our team to respond.</p>}
   </fieldset>
   {error&&<p role="alert" className="mt-5 rounded-lg border border-red-100 bg-red-50 p-3 text-sm text-red-700">{error}</p>}
   <ButtonLoader type="submit" loading={form.formState.isSubmitting} loadingText="Sending Message…" className="mt-5 inline-flex min-h-14 w-full items-center justify-center gap-4 rounded-xl bg-gradient-to-b from-[#9905fa] to-[#4c00bc] px-8 py-3 text-lg font-bold text-white shadow-sm transition hover:brightness-110 disabled:cursor-not-allowed disabled:opacity-60 sm:w-[48%]"><Send size={24} fill="currentColor"/>Send Message</ButtonLoader>
  </form></Form>}
 </section>
 <aside className="space-y-6">
  <section className={`${panel} relative min-h-[205px] overflow-hidden p-6`} aria-labelledby="contact-details-title"><h2 id="contact-details-title" className="mb-4 flex items-center gap-4 text-2xl font-extrabold"><PhoneCall className="shrink-0 text-[#8000ed]" size={34}/>Our Contact Details</h2><div className="relative z-10 space-y-4 sm:pr-28"><div className="flex items-start gap-4"><Mail className="mt-1 shrink-0 text-[#8000ed]" size={30}/><div><a href="mailto:info@nishiohub.com" className="break-all text-lg font-extrabold hover:text-violet-700">info@nishiohub.com</a><p className="text-sm leading-relaxed">General inquiries, partnerships, programs and events</p></div></div><div className="flex items-start gap-4"><Mail className="mt-1 shrink-0 text-[#8000ed]" size={30}/><div><a href="mailto:support@nishiohub.com" className="break-all text-lg font-extrabold hover:text-violet-700">support@nishiohub.com</a><p className="text-sm leading-relaxed">Account help, technical support and assistance</p></div></div></div><div className="pointer-events-none absolute -bottom-1 right-2 hidden h-36 w-40 opacity-95 sm:block"><ContactEnvelope/></div></section>
  <section className={`${panel} relative min-h-[150px] overflow-hidden p-6`} aria-labelledby="office-title"><h2 id="office-title" className="mb-4 flex items-center gap-4 text-2xl font-extrabold"><MapPin className="shrink-0 text-[#8000ed]" size={35} fill="currentColor" stroke="white"/>Office / Location</h2><div className="relative z-10 space-y-3 sm:pr-32"><p className="flex items-start gap-4 text-base font-semibold"><GraduationCap className="shrink-0 text-[#8000ed]" size={25}/>Kiwatule, Kampala, Uganda</p><p className="flex items-center gap-3 pl-12 text-sm"><CalendarDays className="text-[#8000ed]" size={21}/>By appointment only</p></div><div className="pointer-events-none absolute -bottom-1 right-2 hidden h-28 w-40 sm:block"><ContactMap/></div></section>
  <section className={`${panel} p-6`} aria-labelledby="quick-links-title"><h2 id="quick-links-title" className="mb-5 flex items-center gap-4 text-2xl font-extrabold"><Link2 className="text-[#8000ed]" size={34}/>Quick Links</h2><div className="grid grid-cols-1 gap-2 min-[400px]:grid-cols-3">{[{label:'Partnerships',to:'/partner-with-us',Icon:Handshake},{label:'For Schools',to:'/#schools',Icon:GraduationCap},{label:'Help & FAQs',to:'/faq',Icon:CircleHelp}].map(({label,to,Icon})=><Link key={to} to={to} className="group flex min-h-[112px] flex-col items-center justify-center gap-3 rounded-xl border border-[#d9caff] bg-white/70 p-3 text-center shadow-sm transition hover:border-violet-500 hover:bg-violet-50 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-violet-500"><Icon className="text-[#8000ed]" size={39}/><span className="flex w-full items-center justify-center flex-wrap gap-1 text-xs font-bold xl:text-sm">{label}<ArrowRight className="shrink-0 text-violet-700 transition group-hover:translate-x-1" size={22}/></span></Link>)}</div></section>
 </aside>
 </div></div></MainLayout>;
}
