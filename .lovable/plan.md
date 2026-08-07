# Consulta pontual — Ordens alteradas nos últimos 10 dias

Entendido: nada de relatório fixo no sistema. Nenhum arquivo do app será criado ou alterado.

## O que será feito

Uma consulta única no banco, com o resultado entregue aqui no chat (e, se quiser, em CSV para download).

A lista trará, para as ordens de serviço modificadas nos últimos 10 dias:
- Equipamento (placa/série e TAG da obra)
- Status atual e tipo de manutenção
- Data de entrada, previsão de saída e data de saída
- Data/hora do primeiro registro e da última alteração

Já foi verificado no banco: 27 ordens tiveram movimentação nos últimos 10 dias, sendo 17 com alteração posterior ao registro inicial.

## Limites (confirmados no banco)

- **Usuário responsável não está disponível.** A tabela de ordens guarda apenas as datas de criação e de última alteração — não há campo de autor, e o sistema nunca registrou quem fez cada mudança.
- **Exclusões não são recuperáveis.** Ordens apagadas somem da tabela sem deixar rastro.

Para ter autor e histórico de exclusões seria necessário ativar o registro de auditoria — que é justamente o que você não quer agora. Fica registrado como opção futura.
