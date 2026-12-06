import { pricingReturn } from './pricing-display';
import {resourcePageReturn} from './resource-page-api';
import { libraryReturn } from './public-learning-api';
import { publicEventReturn } from './public-events-api';
// Fixed internal destinations only; never accept arbitrary URLs from the query string.
export function safeAuthReturn(value: string | null) {
 const pricing=pricingReturn(value);if(pricing)return pricing;
 if(value && (['/pricing','/billing','/mentor/earnings'].includes(value)||/^\/checkout\/[1-9]\d*$/.test(value)))return value;
 if(value && /^\/mentors\/[1-9]\d*(?:\?action=(?:book|message))?$/.test(value))return value;
 if(value && /^\/(services|mentors)(?:\?[^#]*)?$/.test(value)) {
  const [path,query]=value.split('?');const params=new URLSearchParams(query);const safe=new URLSearchParams();
  for(const key of ['q','skill','industry','experience','formats','availability','sort','page']) {const text=params.get(key);if(text)safe.set(key,text.slice(0,150))}
  return path+(safe.size?'?'+safe.toString():'');
 }
 return value === '/mentor/application' || value === '/host-an-event' ? value : resourcePageReturn(value) || libraryReturn(value) || publicEventReturn(value);
}
