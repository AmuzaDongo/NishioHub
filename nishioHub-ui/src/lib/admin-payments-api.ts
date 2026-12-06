import api from './axios';
export interface PaymentRow {id:number;reference:string;status:string;method:string|null;mode:string;created_at:string;verified_at:string|null;order_id:number;order_reference:string;title:string;category:string;amount:number;currency:string;customer:string;email:string;receipt:number|null}
export interface PaymentsDashboard {items:PaymentRow[];meta:{total:number;page:number;per_page:number};stats:{collections:number;revenue:number;mentor_earnings:number;successful:number;failed:number;total:number};trend:{date:string;amount:number}[];methods:{name:string;count:number}[];filters:{categories:string[];methods:string[]};currency:string;capabilities:{approve:boolean}}
export type PaymentFilters=Record<string,string|number>;
export const getPayments=async(params:PaymentFilters)=>(await api.get<PaymentsDashboard>('/billing/admin/payments',{params})).data;
export const exportPayments=async(params:PaymentFilters)=>(await api.get<Blob>('/billing/admin/payments/export',{params,responseType:'blob'})).data;
export const paymentReceipt=async(row:PaymentRow)=>(await api.get<Blob>(`/billing/admin/orders/${row.order_id}/documents/${row.receipt}`,{responseType:'blob'})).data;
