import { useMemo, useState } from 'react';
import { Dialog, DialogContent, DialogHeader, DialogTitle, DialogTrigger } from '@/components/ui/dialog';
import { Button } from '@/components/ui/button';
import { Label } from '@/components/ui/label';
import { Input } from '@/components/ui/input';
import { Badge } from '@/components/ui/badge';
import { Card, CardContent } from '@/components/ui/card';
import { Table, TableBody, TableCell, TableHead, TableHeader, TableRow } from '@/components/ui/table';
import { Skeleton } from '@/components/ui/skeleton';
import { History, Download } from 'lucide-react';
import { useOrdensAuditoria, AuditoriaFilters, AcaoAuditoria, AlteracaoCampo, RegistroAuditoria } from '@/hooks/useOrdensAuditoria';
import { Veiculo } from '@/types/fleet';
import { SUBCATEGORIAS, STATUS_CONFIG, formatDateSafe } from './constants';
import { downloadCsv, todayStamp } from '@/lib/dataExports';

const CAMPO_LABELS: Record<string, string> = {
  veiculo_id: 'Equipamento',
  tipo_manutencao: 'Tipo de manutenção',
  subcategoria_corretiva: 'Subcategoria',
  detalhamento: 'Detalhamento',
  tipo_revisao_id: 'Tipo de revisão',
  data_entrada: 'Data de entrada',
  km_entrada: 'KM de entrada',
  horimetro_entrada: 'Horímetro de entrada',
  tem_avarias: 'Tem avarias',
  descricao_avarias: 'Descrição das avarias',
  previsao_saida: 'Previsão de saída',
  data_saida: 'Data de saída',
  km_saida: 'KM de saída',
  horimetro_saida: 'Horímetro de saída',
  avarias_resolvidas: 'Avarias resolvidas',
  observacoes_saida: 'Observações de saída',
  status: 'Status',
};

const ACAO_CONFIG: Record<AcaoAuditoria, { label: string; variant: 'default' | 'secondary' | 'destructive' }> = {
  criada: { label: 'Criada', variant: 'secondary' },
  editada: { label: 'Editada', variant: 'default' },
  excluida: { label: 'Excluída', variant: 'destructive' },
};

const DATE_FIELDS = ['data_entrada', 'data_saida', 'previsao_saida'];

function formatValor(campo: string, valor: unknown): string {
  if (valor === null || valor === undefined || valor === '') return '—';
  if (typeof valor === 'boolean') return valor ? 'Sim' : 'Não';
  const s = String(valor);
  if (DATE_FIELDS.includes(campo)) return formatDateSafe(s);
  if (campo === 'status') return STATUS_CONFIG[s as keyof typeof STATUS_CONFIG]?.label ?? s;
  if (campo === 'subcategoria_corretiva') return SUBCATEGORIAS.find((x) => x.value === s)?.label ?? s;
  if (campo === 'tipo_manutencao') return s === 'corretiva' ? 'Corretiva' : 'Preventiva';
  if (s.length > 60) return `${s.slice(0, 60)}…`;
  return s;
}

function labelCampo(campo: string) {
  return CAMPO_LABELS[campo] ?? campo;
}

function extractAlteracoes(r: RegistroAuditoria): AlteracaoCampo[] {
  if (Array.isArray(r.alteracoes)) return r.alteracoes as AlteracaoCampo[];
  return [];
}

function resumoTexto(r: RegistroAuditoria): string {
  if (r.acao === 'editada') {
    return extractAlteracoes(r)
      .map((a) => `${labelCampo(a.campo)}: ${formatValor(a.campo, a.de)} → ${formatValor(a.campo, a.para)}`)
      .join(' | ');
  }
  const snap = (r.alteracoes ?? {}) as Record<string, unknown>;
  const partes = ['tipo_manutencao', 'status', 'data_entrada', 'data_saida']
    .filter((k) => snap[k] !== undefined && snap[k] !== null)
    .map((k) => `${labelCampo(k)}: ${formatValor(k, snap[k])}`);
  return partes.join(' | ');
}

const formatDateTime = (iso: string) => {
  const d = new Date(iso);
  if (Number.isNaN(d.getTime())) return '-';
  return d.toLocaleString('pt-BR', { day: '2-digit', month: '2-digit', year: 'numeric', hour: '2-digit', minute: '2-digit' });
};

interface Props {
  veiculos?: Veiculo[];
}

export function AuditoriaDialog({ veiculos }: Props) {
  const [open, setOpen] = useState(false);
  const [dias, setDias] = useState<string>('10');
  const [dataInicio, setDataInicio] = useState('');
  const [dataFim, setDataFim] = useState('');
  const [veiculoId, setVeiculoId] = useState('all');
  const [usuario, setUsuario] = useState('all');
  const [acao, setAcao] = useState<AcaoAuditoria | 'all'>('all');

  const filters: AuditoriaFilters = useMemo(
    () => ({
      dias: dias === 'custom' ? 'custom' : Number(dias),
      dataInicio: dataInicio || null,
      dataFim: dataFim || null,
      veiculoId,
      usuario,
      acao,
    }),
    [dias, dataInicio, dataFim, veiculoId, usuario, acao],
  );

  const { data: registros, isLoading } = useOrdensAuditoria(filters, open);
  const rows = registros ?? [];

  const usuariosDisponiveis = useMemo(() => {
    const set = new Set<string>();
    rows.forEach((r) => r.usuario_email && set.add(r.usuario_email));
    return Array.from(set).sort();
  }, [rows]);

  const handleExport = () => {
    downloadCsv(
      `auditoria-ordens-${todayStamp()}`,
      ['Data/Hora', 'Equipamento', 'TAG da Obra', 'Ação', 'Alterações', 'Usuário Responsável'],
      rows.map((r) => [
        formatDateTime(r.created_at),
        r.placa_serie ?? '-',
        r.tag_obra ?? '-',
        ACAO_CONFIG[r.acao]?.label ?? r.acao,
        resumoTexto(r),
        r.usuario_email ?? 'Sistema',
      ]),
    );
  };

  return (
    <Dialog open={open} onOpenChange={setOpen}>
      <DialogTrigger asChild>
        <Button variant="outline" size="sm" className="gap-2">
          <History className="h-4 w-4" aria-hidden="true" /> Auditoria
        </Button>
      </DialogTrigger>
      <DialogContent className="max-w-5xl max-h-[90vh] overflow-y-auto">
        <DialogHeader>
          <DialogTitle className="flex items-center gap-2">
            <History className="h-5 w-5" aria-hidden="true" /> Auditoria de Ordens de Serviço
          </DialogTitle>
        </DialogHeader>

        <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
          <div className="grid gap-1.5">
            <Label htmlFor="aud-periodo">Período</Label>
            <select
              id="aud-periodo"
              className="h-10 rounded-md border border-input bg-background px-3 text-sm"
              value={dias}
              onChange={(e) => setDias(e.target.value)}
            >
              <option value="10">Últimos 10 dias</option>
              <option value="30">Últimos 30 dias</option>
              <option value="60">Últimos 60 dias</option>
              <option value="custom">Personalizado</option>
            </select>
          </div>

          {dias === 'custom' ? (
            <>
              <div className="grid gap-1.5">
                <Label htmlFor="aud-inicio">De</Label>
                <Input id="aud-inicio" type="date" value={dataInicio} onChange={(e) => setDataInicio(e.target.value)} />
              </div>
              <div className="grid gap-1.5">
                <Label htmlFor="aud-fim">Até</Label>
                <Input id="aud-fim" type="date" value={dataFim} onChange={(e) => setDataFim(e.target.value)} />
              </div>
            </>
          ) : null}

          <div className="grid gap-1.5">
            <Label htmlFor="aud-veiculo">Equipamento</Label>
            <select
              id="aud-veiculo"
              className="h-10 rounded-md border border-input bg-background px-3 text-sm"
              value={veiculoId}
              onChange={(e) => setVeiculoId(e.target.value)}
            >
              <option value="all">Todos</option>
              {(veiculos ?? []).map((v) => (
                <option key={v.id} value={v.id}>{v.placa_serie}</option>
              ))}
            </select>
          </div>

          <div className="grid gap-1.5">
            <Label htmlFor="aud-acao">Ação</Label>
            <select
              id="aud-acao"
              className="h-10 rounded-md border border-input bg-background px-3 text-sm"
              value={acao}
              onChange={(e) => setAcao(e.target.value as AcaoAuditoria | 'all')}
            >
              <option value="all">Todas</option>
              <option value="criada">Criada</option>
              <option value="editada">Editada</option>
              <option value="excluida">Excluída</option>
            </select>
          </div>

          <div className="grid gap-1.5">
            <Label htmlFor="aud-usuario">Usuário</Label>
            <select
              id="aud-usuario"
              className="h-10 rounded-md border border-input bg-background px-3 text-sm"
              value={usuario}
              onChange={(e) => setUsuario(e.target.value)}
            >
              <option value="all">Todos</option>
              {usuariosDisponiveis.map((u) => (
                <option key={u} value={u}>{u}</option>
              ))}
            </select>
          </div>
        </div>

        <div className="flex items-center justify-between gap-2 flex-wrap pt-2">
          <p className="text-sm text-muted-foreground">
            {isLoading ? 'Carregando...' : `${rows.length} registro(s) no período`}
          </p>
          <Button variant="outline" size="sm" onClick={handleExport} disabled={rows.length === 0} className="gap-2">
            <Download className="h-4 w-4" aria-hidden="true" /> Exportar CSV
          </Button>
        </div>

        {isLoading ? (
          <div className="space-y-2">{[1, 2, 3].map((i) => <Skeleton key={i} className="h-12 w-full" />)}</div>
        ) : (
          <>
            {/* Desktop */}
            <div className="hidden md:block">
              <Table>
                <caption className="sr-only">
                  Registros de auditoria com equipamento, ação realizada, campos alterados, data/hora e usuário responsável.
                </caption>
                <TableHeader>
                  <TableRow>
                    <TableHead>Data/Hora</TableHead>
                    <TableHead>Equipamento</TableHead>
                    <TableHead>Ação</TableHead>
                    <TableHead>O que mudou</TableHead>
                    <TableHead>Responsável</TableHead>
                  </TableRow>
                </TableHeader>
                <TableBody>
                  {rows.length === 0 && (
                    <TableRow>
                      <TableCell colSpan={5} className="text-center py-8 text-muted-foreground">
                        Nenhuma alteração registrada no período
                      </TableCell>
                    </TableRow>
                  )}
                  {rows.map((r) => {
                    const cfg = ACAO_CONFIG[r.acao] ?? ACAO_CONFIG.editada;
                    return (
                      <TableRow key={r.id} className={r.acao === 'excluida' ? 'bg-destructive/5' : undefined}>
                        <TableCell className="text-sm whitespace-nowrap">{formatDateTime(r.created_at)}</TableCell>
                        <TableCell className="font-medium">
                          {r.placa_serie ?? '-'}
                          {r.tag_obra && <span className="text-xs text-muted-foreground ml-1">({r.tag_obra})</span>}
                        </TableCell>
                        <TableCell><Badge variant={cfg.variant}>{cfg.label}</Badge></TableCell>
                        <TableCell className="text-sm max-w-md">
                          {r.acao === 'editada' ? (
                            <ul className="space-y-0.5">
                              {extractAlteracoes(r).map((a, i) => (
                                <li key={i}>
                                  <span className="text-muted-foreground">{labelCampo(a.campo)}:</span>{' '}
                                  {formatValor(a.campo, a.de)} → <strong>{formatValor(a.campo, a.para)}</strong>
                                </li>
                              ))}
                            </ul>
                          ) : (
                            <span className="text-muted-foreground">{resumoTexto(r) || '-'}</span>
                          )}
                        </TableCell>
                        <TableCell className="text-sm">{r.usuario_email ?? 'Sistema'}</TableCell>
                      </TableRow>
                    );
                  })}
                </TableBody>
              </Table>
            </div>

            {/* Mobile */}
            <div className="md:hidden grid gap-3">
              {rows.length === 0 && (
                <p className="text-center py-8 text-sm text-muted-foreground">Nenhuma alteração registrada no período</p>
              )}
              {rows.map((r) => {
                const cfg = ACAO_CONFIG[r.acao] ?? ACAO_CONFIG.editada;
                return (
                  <Card key={r.id} className={r.acao === 'excluida' ? 'border-destructive/40' : undefined}>
                    <CardContent className="p-4 space-y-2">
                      <div className="flex items-start justify-between gap-2">
                        <div className="min-w-0">
                          <p className="font-medium truncate">{r.placa_serie ?? '-'}</p>
                          <p className="text-xs text-muted-foreground">{formatDateTime(r.created_at)}</p>
                        </div>
                        <Badge variant={cfg.variant} className="shrink-0">{cfg.label}</Badge>
                      </div>
                      <p className="text-sm">{resumoTexto(r) || '-'}</p>
                      <p className="text-xs text-muted-foreground">Responsável: {r.usuario_email ?? 'Sistema'}</p>
                    </CardContent>
                  </Card>
                );
              })}
            </div>
          </>
        )}
      </DialogContent>
    </Dialog>
  );
}
