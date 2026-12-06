import { z } from 'zod';
export type EmailAccountMode='forgot'|'reset'|'verify';
export const emailAccountSchema=(mode:EmailAccountMode,minimum:number)=>z.object({email:z.string(),password:z.string(),password_confirmation:z.string()}).superRefine((values,context)=>{
 if(mode==='forgot'&&!z.string().email().max(100).safeParse(values.email).success)context.addIssue({code:z.ZodIssueCode.custom,path:['email'],message:'Enter a valid account email address.'});
 if(mode==='reset'){
  if(values.password.length<minimum||new TextEncoder().encode(values.password).length>72)context.addIssue({code:z.ZodIssueCode.custom,path:['password'],message:`Use at least ${minimum} characters and no more than 72 bytes.`});
  if(values.password!==values.password_confirmation)context.addIssue({code:z.ZodIssueCode.custom,path:['password_confirmation'],message:'Passwords must match.'});
 }
});
export type EmailAccountValues=z.infer<ReturnType<typeof emailAccountSchema>>;
