import { useQuery } from '@tanstack/react-query';
import { getProgramCatalog } from './public-programs-api';
export function useProgramCatalog() {
  const query = useQuery({ queryKey: ['program-catalog'], queryFn: getProgramCatalog, staleTime: 60000 });
  return { ...query,
    stages: Object.fromEntries((query.data?.stages || []).map(item => [item.key, item.name])) as Record<string, string>,
    themes: Object.fromEntries((query.data?.themes || []).map(item => [item.key, item.name])) as Record<string, string>,
  };
}
