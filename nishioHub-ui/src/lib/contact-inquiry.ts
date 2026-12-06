import { z } from 'zod';
import { normalizeApplicationPhone, validApplicationPhone } from './application-phone';
export const contactInquiryTypes=[
 {value:'general',label:'General Inquiry'},
 {value:'support',label:'Technical Support'},
 {value:'account',label:'Account Assistance'},
 {value:'mentorship',label:'Mentorship Inquiry'},
 {value:'programs',label:'Programs & Learning'},
 {value:'events',label:'Events'},
 {value:'school',label:'School Partnership'},
 {value:'partnership',label:'Organization Partnership'},
 {value:'feedback',label:'Feedback & Suggestions'},
 {value:'billing',label:'Billing & Payments'},
 {value:'safeguarding',label:'Safeguarding Concern'},
 {value:'other',label:'Other'},
] as const;
export const contactInquirySchema=z.object({
 name:z.string().trim().min(2,'Enter your full name.').max(150,'Use no more than 150 characters.'),
 email:z.string().trim().email('Enter a valid email address.').max(254),
 phone_number:z.string().refine(value=>!value.trim()||validApplicationPhone(value),'Enter a valid phone number with its country code.'),
 category:z.string().refine(value=>contactInquiryTypes.some(type=>type.value===value),'Select an inquiry type.'),
 message:z.string().trim().min(10,'Please include at least 10 characters.').max(1000,'Use no more than 1,000 characters.'),
});
export type ContactInquiryValues=z.infer<typeof contactInquirySchema>;
export function contactInquiryPayload(values:ContactInquiryValues,subject='',website=''){
 const label=contactInquiryTypes.find(type=>type.value===values.category)?.label??'General Inquiry';
 return {...values,category:values.category??'',name:values.name.trim(),email:values.email.trim(),message:values.message.trim(),phone_number:normalizeApplicationPhone(values.phone_number),subject:subject.trim().slice(0,150)||`Contact Us: ${label}`,website};
}
