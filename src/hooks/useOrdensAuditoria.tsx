import { useQuery } from '@tanstack/react-query';
import { supabase } from '@/integrations/supabase/client';

export type AcaoAuditoria = 'criada' | 'editada' | 'excluida';

export interface AlteracaoCampo {
  campo: string;
  de: unknown;
  para: unknown;
}

export interface RegistroAuditoria {
  id: string;
  ordem_servico_id: string | null;
  veiculo_id: string | null;
  placa_serie: string | null;
  tag_obra: string | null;
  acao: AcaoAuditoria;
  alteracoes: AlteracaoCampo[] | Record<string, unknown>;
  usuario_id: string | null;
  usuario_email: string | null;
  created_at: string;
}

export interface AuditoriaFilters {
  dias: number | 'custom';
  dataInicio?: string | null;
  dataFim?: string | null;
  veiculoId?: string | 'all';
  usuario?: string | 'all';
  acao?: AcaoAuditoria | 'all';
}

function resolvePeriodo(filters: AuditoriaFilters) {
  if (filters.dias === 'custom') {
    return {
      inicio: filters.dataInicio ? `${filters.dataInicio}T00:00:00` : null,
      fim: filters.dataFim ? `${filters.dataFim}T23:59:59` : null,
    };
  }
  const inicio = new Date();
  inicio.setDate(inicio.getDate() - filters.dias);
  inicio.setHours(0, 0, 0, 0);
  return { inicio: inicio.toISOString(), fim: null };
}

export function useOrdensAuditoria(filters: AuditoriaFilters, enabled = true) {
  return useQuery({
    queryKey: ['ordens_auditoria', filters],
    enabled,
    queryFn: async (): Promise<RegistroAuditoria[]> => {
      const { inicio, fim } = resolvePeriodo(filters);

      let q = supabase
        .from('ordens_servico_auditoria')
        .select('*')
        .order('created_at', { ascending: false })
        .limit(1000);

      if (inicio) q = q.gte('created_at', inicio);
      if (fim) q = q.lte('created_at', fim);
      if (filters.veiculoId && filters.veiculoId !== 'all') q = q.eq('veiculo_id', filters.veiculoId);
      if (filters.usuario && filters.usuario !== 'all') q = q.eq('usuario_email', filters.usuario);
      if (filters.acao && filters.acao !== 'all') q = q.eq('acao', filters.acao);

      const { data, error } = await q;
      if (error) throw error;
      return (data ?? []) as unknown as RegistroAuditoria[];
    },
  });
}
