export type MemberExportFormat = 'csv' | 'pdf';
export async function memberTransferError(error: unknown) {
  let data = (error as { response?: { data?: unknown } })?.response?.data;
  if (data instanceof Blob) { try { data = JSON.parse(await data.text()); } catch { data = null; } }
  const detail = (data as { detail?: string | string[] } | null)?.detail;
  return Array.isArray(detail) ? detail.join(', ') : typeof detail === 'string' ? detail : 'We couldn’t complete this request. Please try again.';
}
