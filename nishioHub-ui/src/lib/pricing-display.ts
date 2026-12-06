import type {BillingPlan,BillingPrice} from './billing-api';
export function selectPlanPrice(plan:BillingPlan,months:number,currency?:string){return plan.prices.find(price=>price.months===months&&price.eligibility==='all'&&(!currency||price.currency===currency))}
export function annualSavings(monthly?:BillingPrice,annual?:BillingPrice){if(!monthly||!annual||monthly.currency!==annual.currency||monthly.amount<=0||annual.amount<0)return null;const saving=Math.round((1-annual.amount/(monthly.amount*12))*100);return saving>0?saving:null}
export function pricingMoney(amount:number,currency:string){return new Intl.NumberFormat('en-UG',{style:'currency',currency,currencyDisplay:'code',maximumFractionDigits:currency==='UGX'?0:2}).format(amount/(currency==='UGX'?1:100))}
export const learnerLabels:Record<string,string>={primary:'Primary School',secondary:'Secondary School',university:'University / College',career:'Early-Career Professional',professionals:'Working Professional'};
export const featureLabel=(plan:BillingPlan,key:string)=>plan.presentation?.feature_labels?.[key]||key.replace(/[_.]/g,' ').replace(/^\w/,letter=>letter.toUpperCase());

export function pricingReturn(value:string|null){
  if(!value||!/^\/pricing(?:\?[^#]*)?$/.test(value))return null;
  const query=new URLSearchParams(value.slice('/pricing'.length));
  const safe=new URLSearchParams();
  const audience=query.get('audience');
  if(audience&&['institutions','organizations'].includes(audience))safe.set('audience',audience);
  if(query.get('billing')==='annual')safe.set('billing','annual');
  const currency=query.get('currency');
  if(currency&&['UGX','USD','EUR','GBP','KES','TZS','CAD','AUD'].includes(currency))safe.set('currency',currency);
  return '/pricing'+(safe.size?'?'+safe.toString():'');
}
