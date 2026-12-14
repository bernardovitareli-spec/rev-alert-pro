# Lote 1 — Acesso da equipe interna e baixa automática de revisão

## Correção 1 — Equipe interna enxerga e trabalha em toda a frota

### O que muda para as pessoas
- **Admin**: nada muda (acesso total).
- **Usuário (equipe MC)**: passa a ver os 161 veículos, todas as ordens, revisões, históricos, contratos, empresas, fotos de avarias e documentos. Pode criar e editar ordens, fotos de avarias, revisões e históricos. **Não** exclui nada e **não** altera cadastro de veículos, empresas, contratos, tipos de revisão ou mecânicos.
- **Apontador**: vê os 161 veículos; só altera Km, Horímetro, Última atualização e Retorno ao Pátio. Não cria nem edita ordens.
- **Perfis de outras empresas** (se existirem no futuro): continuam vendo só a própria empresa.
- Ninguém, exceto admin, consegue trocar a própria empresa no perfil.

### Banco (uma migração)
1. Nova função `is_mc_staff()` (SECURITY DEFINER, `search_path = public`): verdadeiro se `profiles.empresa_id` do usuário logado for a empresa "MC Terraplenagem". Execução liberada só para `authenticated`.
2. **Leitura (SELECT)** — trocar a regra para `empresa atual OR is_admin() OR is_mc_staff()` em: `veiculos`, `ordens_servico`, `revisoes`, `historico_revisoes`, `contratos`, `empresas`, `avarias_fotos`, e nos arquivos dos buckets `documentos-veiculos`, `notas-fiscais`, `avarias-fotos`.
3. **Escrita**:
   - `ordens_servico`, `avarias_fotos`, `revisoes`, `historico_revisoes`: INSERT/UPDATE permitido para admin, ou (empresa própria / equipe MC) **desde que não seja apontador**. DELETE: somente admin.
   - Uploads nos buckets de notas fiscais e avarias: mesma regra de INSERT acima; exclusão só admin.
   - `veiculos`, `empresas`, `contratos`: INSERT/UPDATE/DELETE só admin (mantendo a política do apontador em `veiculos` e o trigger `veiculos_apontador_guard`, que já limita as 4 colunas).
   - `tipos_revisao` e `oficinas`: já são só admin — sem mudança.
4. **Travar empresa no perfil**: política de UPDATE de `profiles` ganha `WITH CHECK (user_id = auth.uid())` + trigger `profiles_protect_empresa` que bloqueia mudança de `empresa_id` (e `user_id`) quando quem altera não é admin. O usuário continua podendo mudar o `nome`.
5. **`get_fleet_kpis`**: no início da função — se não estiver logado, erro; se for admin ou equipe MC, usa o filtro pedido (ou toda a frota); caso contrário, força `p_empresa_id = user_empresa_id()`.

### Telas (mínimo necessário)
- `OrdensTable` / `ControleEntradaSaida`: botão excluir já aparece só para admin — manter. Esconder "Nova Entrada", "Editar" e "Registrar Saída" para apontador (ele já é redirecionado pelo `ApontadorGate`; apenas conferir).
- `Veiculos` / `VeiculoDetalhe`: ocultar botões de excluir veículo e edição de cadastro (empresa, contrato, tag, placa, documentos) para quem não é admin; manter edição de revisões para "user".
- `Empresas`, `Contratos` (`useContratos`): ações de criar/editar/excluir só para admin.
- Sidebar e `ApontadorGate`: conferir; nenhuma mudança prevista.

## Correção 2 — Ordem preventiva concluída baixa a revisão

### O que muda para as pessoas
Ao registrar a saída de uma ordem **preventiva** com tipo de revisão, o sistema automaticamente marca a revisão como realizada (data, Km/Hr) e grava o histórico — venha a ordem da tela, importação ou outro caminho.

### Banco (segunda migração)
1. Nova coluna `historico_revisoes.ordem_servico_id uuid` com FK para `ordens_servico(id) ON DELETE SET NULL` e índice único parcial (`WHERE ordem_servico_id IS NOT NULL`).
2. Trigger `trg_baixa_revisao_preventiva` (AFTER INSERT/UPDATE em `ordens_servico`, SECURITY DEFINER), dispara quando `tipo_manutencao = 'preventiva'`, `tipo_revisao_id` e `data_saida` preenchidos e `status = 'concluida'`:
   - Valor de realização: saída → senão entrada → senão o atual do veículo (Km ou Hr conforme a unidade da revisão).
   - Revisão existente (veículo + tipo): atualiza `data_revisao`, `km_revisao`/`hora_revisao`, `status_execucao = 'realizada'` **somente se** `data_saida >= data_revisao` atual (ou data vazia).
   - Sem revisão: cria com `intervalo_padrao`/`unidade_padrao` do tipo; se o tipo não tiver intervalo padrão, não cria e só grava o histórico.
   - Histórico: upsert por `ordem_servico_id` com `data_realizacao = data_saida`, Km/Hr, `tempo_servico_dias = data_saida - data_entrada`, `revisao_id`. Editar a mesma ordem atualiza a linha, não duplica.
3. **Ordem reaberta (saída apagada) ou excluída** — comportamento proposto, nada destrutivo:
   - Reaberta: histórico ligado à ordem e revisão **permanecem**; nada é apagado. Ao concluir de novo, o mesmo histórico é atualizado.
   - Excluída: o histórico permanece com `ordem_servico_id` vazio (ON DELETE SET NULL); a revisão não é revertida. A exclusão fica registrada na auditoria existente.
4. **Duplicidade com a baixa manual** (`useMarcarRevisaoRealizada`): antes de inserir, o hook verifica se já existe histórico da mesma revisão com a mesma data; se existir (criado pelo trigger), não insere de novo. O trigger, por sua vez, só faz upsert pela ordem — então a baixa manual sem ordem continua gerando um único histórico.

### Telas
- `useOrdensServico` (criar/editar/registrar saída): após salvar, invalidar `revisoes`, `historico_revisoes`, `veiculos`/`veiculo` e `fleet-kpis`/indicadores. Remover a sincronização manual de Km que o trigger já faz, se estiver duplicada.
- `useFleetData.tsx` (`useMarcarRevisaoRealizada`): checagem anti-duplicidade e atualização do teste existente.

## Prévia retroativa (somente leitura, não aplicar)
Consulta para contar, entre as preventivas concluídas com tipo de revisão e data de saída: quantas revisões seriam atualizadas (existe revisão e a saída é mais recente), quantas seriam criadas (tipo com intervalo padrão) e quantos históricos seriam criados (ordens sem histórico vinculado). Resultado mostrado a você antes de qualquer decisão.

## Riscos e como reverter
- Equipe MC passa a ver dados de todos os clientes — é o objetivo; reverter = recriar as políticas antigas (guardaremos o SQL original na migração como comentário).
- "User" perde a exclusão e a edição de cadastro de veículos — confirmar que ninguém além do admin precisa disso.
- Trigger com erro poderia impedir salvar uma ordem: ele será protegido para registrar aviso em vez de bloquear a ordem. Reverter = `DROP TRIGGER trg_baixa_revisao_preventiva`.
- Coluna nova no histórico é opcional; reverter = remover coluna e índice.

## Roteiro de teste
a) Login como apontador: lista os 161 veículos; edita só Km/Horímetro/Retorno; tentar outro campo é recusado.
b) Login como "user": vê todos os veículos e ordens; cria uma ordem; não vê botão excluir e o banco recusa exclusão direta.
c) Criar preventiva de teste com tipo de revisão, registrar saída: revisão fica "realizada" com a data/Km da saída e aparece 1 histórico; salvar de novo não duplica.
d) Usuário comum tenta trocar a própria empresa (direto no banco pela sessão dele): recusado; trocar o nome funciona.
e) Indicadores do painel: admin e equipe MC veem a frota toda.

## Detalhes técnicos
- Arquivos: 2 novas migrações; `src/hooks/useOrdensServico.tsx`, `src/hooks/useFleetData.tsx`, `src/hooks/__tests__/useMarcarRevisaoRealizada.test.tsx`, `src/pages/Veiculos.tsx`, `src/pages/VeiculoDetalhe.tsx`, `src/pages/Empresas.tsx`, telas de contratos, `src/components/controle-entrada-saida/*` (só visibilidade de botões).
- Políticas usarão `(select auth.uid())` e `(select public.is_mc_staff())` para desempenho; adicionar `public.is_apontador()` nas regras de escrita das ordens.
