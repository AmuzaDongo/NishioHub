import api from './axios';
export interface BillingOrder {id:number;reference:string;title:string;category:string;currency:string;subtotal:number;discount:number;funding:number;tax:number;total:number;commission_bps:number;commission_amount:number;status:string;paid_at:string|null;created_at:string;payer_id:number;beneficiary_id:number;payer_name:string;beneficiary_name:string;source_type:string;source_id:number;policy:string|null;documents:{id:number;kind:string;reference:string}[];payment:{id:number;reference:string;status:string;provider_status:string|null;payment_method:string|null;verified_at:string|null;mode:string}|null}
export interface BillingPrice {id:number;amount:number;currency:string;months:number;eligibility:string;active?:boolean}
export interface BillingPlan {id:number;name:string;audience:string;features:string[];seat_limit:number|null;published?:boolean;presentation?:{subtitle?:string;badge?:string;tone?:'free'|'soft'|'featured';position?:number;feature_labels?:Record<string,string>};prices:BillingPrice[]}
export interface GatewayStatus {configured:boolean;provider:string;mode:string;ipn_configured:boolean;automatic_renewal:boolean;automated_payouts:boolean}
export interface BillingRequest {id:number;kind:string;amount:number;currency:string;status:string;reason:string;order_id:number|null;requester_id?:number;approver_id?:number}
export const money=(amount:number,currency:string)=>new Intl.NumberFormat('en-UG',{style:'currency',currency}).format(amount/(currency==='UGX'?1:100));
export const plans=async()=>(await api.get<{plans:BillingPlan[];learner_pricing:{category:string;currency:string;amount:number}[];paid_services:{kind:string;currency:string;amount:number;path:string;title?:string;source_id?:number;unit?:string}[];gateway:GatewayStatus}>('/billing/plans')).data;
export const myBilling=async()=>(await api.get<{orders:BillingOrder[];total:number;adult_payer:boolean;gateway:GatewayStatus;requests:BillingRequest[];subscriptions:{id:number;name:string;features:string[];starts_at:string;ends_at:string;cancelled_at:string|null;order_id:number}[]}>('/billing/orders')).data;
export const billingOrder=async(id:number)=>(await api.get<BillingOrder>(`/billing/orders/${id}`)).data;
export const createOrder=async(kind:string,source_id:number,idempotency_key:string,beneficiary_id?:number)=>(await api.post<BillingOrder>('/billing/orders',{kind,source_id,idempotency_key,beneficiary_id})).data;
export const startCheckout=async(id:number,terms_accepted:boolean)=>(await api.post<{checkout_url:string}>(`/billing/orders/${id}/checkout`,{terms_accepted})).data;
export const verifyOrder=async(id:number)=>(await api.post<BillingOrder>(`/billing/orders/${id}/verify`)).data;
export const financialDocument=async(order:number,document:number)=>(await api.get<Blob>(`/billing/orders/${order}/documents/${document}`,{responseType:'blob'})).data;
export const requestReview=async(order:number,kind:string,reason:string)=>api.post(`/billing/orders/${order}/requests`,{kind,reason});
export const cancelMembership=async(id:number)=>api.post(`/billing/subscriptions/${id}/cancel`);
export const earnings=async()=>(await api.get<{earnings:{id:number;title:string;gross:number;commission:number;amount:number;currency:string;status:string;created_at:string}[];balances:{currency:string;status:string;amount:number}[];requests:BillingRequest[];methods:{id:number;label:string;verified_at:string|null}[];minimum:number;verified:boolean}>('/billing/earnings')).data;
export const addPayoutMethod=async(label:string,details:string)=>api.post('/billing/payout-methods',{label,details});
export const payoutRequest=async(method_id:number,currency:string)=>api.post('/billing/payouts',{method_id,currency});
export interface AdminFinance {orders:BillingOrder[];total:number;page:number;balances:{currency:string;account:string;amount:number}[];requests:BillingRequest[];gateway:GatewayStatus;settings:Record<string,number>;capabilities:{configure:boolean;approve:boolean;gateway:boolean};audits:{id:number;actor_id:number|null;action:string;target_type:string;target_id:number;created_at:string}[]}
export const adminFinance=async(params:Record<string,string|number>)=>(await api.get<AdminFinance>('/billing/admin',{params})).data;
export const adminBillingPlans=async()=>(await api.get<{plans:BillingPlan[];commissions:{id:number;scope_type:string;scope_id:number|null;basis_points:number;effective_at:string}[];offerings:{id:number;title:string;amount:number;currency:string;published:boolean}[]}>('/billing/admin/plans')).data;
export const financeAction=async(path:string,body:unknown={})=>(await api.post(`/billing/admin/${path}`,body)).data;
export const saveFinanceSettings=async(settings:Record<string,number>)=>api.patch('/billing/admin/settings',{settings});
export const financeExport=async()=>(await api.get<Blob>('/billing/admin/export',{responseType:'blob'})).data;

export const publishPlan=async(id:number,published:boolean)=>api.patch(`/billing/admin/plans/${id}`,{plan:{published}});

export const updatePlanPresentation=async(id:number,presentation:NonNullable<BillingPlan['presentation']>)=>api.patch(`/billing/admin/plans/${id}`,{plan:{presentation}});
