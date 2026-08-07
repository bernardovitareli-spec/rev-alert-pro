# Relatório de Auditoria — Controle de Entrada/Saída

## Situação atual (verificada)

O banco não possui nenhuma tabela de auditoria (existem apenas `import_logs` para importações de Excel). A tabela `ordens_servico` guarda apenas `created_at` e `updated_at`, sem registro de quem alterou nem do que foi alterado, e exclusões apagam a linha definitivamente.

Consequência importante: **não é possível recuperar retroativamente quem editou ou apagou ordens nos últimos 10 dias** — esse histórico nunca foi gravado. A auditoria passa a valer a partir da implementação.

## O que será construído

### 1. Registro automático de alterações
Nova tabela de auditoria que grava, automaticamente, toda criação, edição e exclusão de ordens de serviço:
- Placa/TAG do equipamento e identificação da ordem
- Tipo da ação (criado, editado, excluído)
- Data e hora
- Usuário responsável (e-mail e nome)
- Campos alterados, com valor anterior e valor novo (ex.: Status: Aberta → Concluída; Data de Saída: — → 13/06)

O registro é feito por gatilho no banco, então funciona qualquer que seja a origem da alteração (tela, edição, registro de saída, exclusão), sem depender do frontend.

### 2. Tela de relatório de auditoria
Na página **Controle de Entrada/Saída**, um botão "Auditoria" abre o relatório com:
- Filtro de período com padrão nos **últimos 10 dias** (também 30/60 dias e personalizado)
- Filtros por equipamento, por usuário e por tipo de ação
- Lista com: equipamento, ação, campos alterados (antes → depois), data/hora e usuário responsável
- Destaque visual para exclusões
- Exportação em CSV/Excel, no mesmo padrão das outras exportações do sistema
- Layout responsivo (cards no mobile, tabela no desktop)

Acesso restrito a administradores.

## Detalhes técnicos

- Migração: tabela `ordens_servico_auditoria` (`ordem_servico_id`, `veiculo_id`, `placa_serie`, `acao`, `alteracoes jsonb`, `usuario_id`, `usuario_email`, `created_at`), com GRANTs e RLS — leitura para admin e para usuários da mesma empresa; escrita apenas pelo gatilho (`security definer`).
- Trigger `AFTER INSERT/UPDATE/DELETE` em `ordens_servico` que compara `to_jsonb(OLD)` vs `to_jsonb(NEW)` e grava apenas os campos que mudaram (ignorando `updated_at`), capturando `auth.uid()` e o e-mail via `profiles`.
- Índices em `created_at`, `ordem_servico_id` e `usuario_id`.
- Frontend: hook `useOrdensAuditoria` (filtros de período/veículo/usuário/ação), componente `AuditoriaDialog` em `src/components/controle-entrada-saida/`, botão no header de `ControleEntradaSaida.tsx`, exportação via `src/lib/dataExports.ts`.
- Rótulos dos campos em português, reaproveitando `constants.ts` (STATUS_CONFIG, SUBCATEGORIAS, `formatDateSafe`).
