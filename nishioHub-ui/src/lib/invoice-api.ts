import api from './axios';
export interface InvoiceDetails {
 id:number;kind:'invoice'|'receipt'|'credit_note';reference:string;issued_at:string;due_at:string|null;paid_at:string|null;order_id:number;order_reference:string;status:string;currency:string;
 issuer:{name:string;platform_name:string;tagline:string;email:string;support_email:string;phone:string;address:string;website:string;logo_url:string|null};
 customer:{name:string;email:string|null;phone:string|null;beneficiary:string};title:string;description:string|null;features:string[];
 items:{description:string;quantity:number;unit_price:number;amount:number;months:number|null;period_start:string|null;period_end:string|null}[];
 qr:{url:string;modules:boolean[][];quiet_zone:number};
 subtotal:number;discount:number;funding:number;tax:number;total:number;can_pay:boolean;checkout_path:string;checkout_url:string;policy:string|null;certified_tax_invoice:boolean;
}
export const getInvoice=async(order:number,document:number)=>(await api.get<InvoiceDetails>(`/billing/orders/${order}/invoices/${document}`)).data;
export const downloadInvoice=async(order:number,document:number)=>(await api.get<Blob>(`/billing/orders/${order}/invoices/${document}/pdf`,{responseType:'blob'})).data;
