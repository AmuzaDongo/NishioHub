import api from './axios';
import type {BillingPlan,BillingPrice} from './billing-api';
export type PlanGroup='membership'|'school'|'organization'|'program'|'event';
export type PlanStatus='active'|'draft'|'inactive';
export interface ManagedPrice extends BillingPrice {effective_at:string;created_at:string}
export interface ManagedPlan extends Omit<BillingPlan,'prices'> {status:PlanStatus;lock_version:number;updated_at:string;subscribers:number;prices:ManagedPrice[];amount?:number;currency?:string;source_id?:number;source_title?:string;policy?:string}
export interface CatalogFilters {group:PlanGroup;q:string;status:string;months:string;page:number;per_page:number}
export interface PlanCatalog {items:ManagedPlan[];highlights:ManagedPlan[];meta:{page:number;per_page:number;total:number;total_pages:number};stats:{total:number;active:number;draft:number;inactive:number};capabilities:{manage:boolean};products:{id:number;title:string;status:string}[]}
export interface PriceVersion {amount:number;currency:string;months:number;eligibility:string;effective_at?:string}
export interface PlanChanges {name?:string;title?:string;audience?:string;seat_limit?:number|null;status:PlanStatus;features?:string[];presentation?:BillingPlan['presentation'];prices?:PriceVersion[];source_id?:number;amount?:number;currency?:string;policy?:string}
export const getPlanCatalog=async(params:CatalogFilters)=>(await api.get<PlanCatalog>('/billing/admin/plan-catalog',{params})).data;
export const saveManagedPlan=async(group:PlanGroup,plan:PlanChanges,current?:ManagedPlan)=>(await api.request<ManagedPlan>({method:current?'patch':'post',url:`/billing/admin/plan-catalog${current?'/'+current.id:''}`,data:{group,plan,lock_version:current?.lock_version}})).data;
export const duplicatePlan=async(group:PlanGroup,plan:ManagedPlan)=>(await api.post<ManagedPlan>(`/billing/admin/plan-catalog/${plan.id}/duplicate`,{group,lock_version:plan.lock_version})).data;
export const changePlanStatus=async(group:PlanGroup,items:ManagedPlan[],status:PlanStatus)=>api.post('/billing/admin/plan-catalog/status',{group,items:items.map(({id,lock_version})=>({id,lock_version})),status});
export function currentPrices(plan:ManagedPlan,now=Date.now()){return plan.prices.filter(price=>price.active&&Date.parse(price.effective_at)<=now).sort((a,b)=>Date.parse(b.effective_at)-Date.parse(a.effective_at)||b.id-a.id).filter((price,index,array)=>array.findIndex(other=>other.months===price.months&&other.currency===price.currency&&other.eligibility===price.eligibility)===index)}
export function parsePrice(value:string,currency:string){const scale=currency==='UGX'?0:2;const pattern=scale===0?/^\d+$/:/^\d+(?:\.\d{1,2})?$/;if(!pattern.test(value))throw new Error(`Enter a valid ${currency} price${scale===0?' in whole shillings':''}.`);const [whole,fraction='']=value.split('.');const amount=Number(whole+(scale?fraction.padEnd(2,'0'):''));if(!Number.isSafeInteger(amount)||amount>1000000000000)throw new Error('The price is too large.');return amount}
export function inputPrice(amount:number,currency:string){const scale=currency==='UGX'?1:100;return (amount/scale).toFixed(currency==='UGX'?0:2)}

export function parsePlanBenefits(text:string,existingLabels:Record<string,string>={}){
 const lines=text.split('\n').map(line=>line.trim()).filter(Boolean);
 if(lines.length>100)throw new Error('Add no more than 100 benefits.');
 const features:string[]=[];
 const labels:Record<string,string>={};
 const validKey=/^[a-z][a-z0-9_.]{1,79}$/;
 const normalize=(value:string,index:number)=>{
  let key=value.normalize('NFKD').replace(/[\u0300-\u036f]/g,'').toLowerCase().replace(/[^a-z0-9_.]+/g,'_').replace(/^[_.]+|[_.]+$/g,'');
  if(!/^[a-z]/.test(key))key=`benefit_${key||index+1}`;
  if(key.length<2)key=`benefit_${key}`;
  return key.slice(0,80);
 };
 for(const [index,line] of lines.entries()){
  const separator=line.indexOf('|');
  const input=separator<0?line:line.slice(0,separator).trim();
  const label=separator<0?line:line.slice(separator+1).trim();
  if(!input||!label)throw new Error(`Benefit ${index+1}: enter a description, or a key followed by | and a description.`);
  if(label.length>200)throw new Error(`Benefit ${index+1}: use 200 characters or fewer.`);
  const existing=separator<0?Object.keys(existingLabels).find(key=>existingLabels[key]===label):undefined;
  const key=existing||(validKey.test(input)?input:normalize(input,index));
  if(features.includes(key))throw new Error(`Benefit ${index+1} repeats another benefit. Remove the duplicate or use a different description.`);
  features.push(key);labels[key]=label;
 }
 return {features,labels};
}
