# Registro de Auditoria — Controle de Entrada/Saída

Confirmado no banco: hoje não existe nenhuma tabela de auditoria, e `ordens_servico` guarda só `created_at`/`updated_at` — sem autor e sem rastro de exclusões. Por isso a auditoria passa a valer **a partir da implementação** (o histórico anterior não é recuperável).

## 1. Registro automático (banco)

Nova tabela de auditoria que grava sozinha toda criação, edição e exclusão de ordem de serviço:
- Equipamento (placa/série e TAG) e identificação da ordem
- Ação: criada, editada ou excluída
- Data e hora
- Usuário responsável (e-mail)
- Campos alterados com valor anterior e novo (ex.: Status: Aberta → Concluída; Data de Saída: — → 13/06)

Feito por gatilho no banco, então captura qualquer origem: nova entrada, edição, registro de saída ou exclusão — inclusive alterações feitas fora da tela.

## 2. Consulta sob demanda (não vira relatório fixo)

Nada de novo item no menu. Na página **Controle de Entrada/Saída**, um botão discreto "Auditoria" (visível só para administradores) abre um painel de consulta:
- Período padrão: últimos 10 dias (com opção 30/60 dias ou datas personalizadas)
- Filtros por equipamento, usuário e tipo de ação
- Lista com equipamento, ação, o que mudou (antes → depois), data/hora e responsável
- Exclusões destacadas em vermelho
- Botão para baixar em CSV/Excel quando precisar guardar evidência
- Cards no celular, tabela no desktop

## Detalhes técnicos

- Migração: tabela `ordens_servico_auditoria` (`ordem_servico_id`, `veiculo_id`, `placa_serie`, `acao`, `alteracoes jsonb`, `usuario_id`, `usuario_email`, `created_at`), com GRANTs e RLS — leitura para admin; sem escrita direta pelo cliente (só o gatilho `security definer` grava).
- Trigger `AFTER INSERT/UPDATE/DELETE` em `ordens_servico`, comparando `to_jsonb(OLD)` vs `to_jsonb(NEW)` e gravando apenas os campos alterados (ignorando `updated_at`), com `auth.uid()` e e-mail vindo de `profiles`.
- Índices em `created_at`, `ordem_servico_id` e `usuario_id`.
- Frontend: hook `useOrdensAuditoria` (filtros de período/veículo/usuário/ação) e `AuditoriaDialog` em `src/components/controle-entrada-saida/`, acionado por botão no header de `ControleEntradaSaida.tsx`; exportação reaproveitando `src/lib/dataExports.ts` e rótulos de `constants.ts`.
