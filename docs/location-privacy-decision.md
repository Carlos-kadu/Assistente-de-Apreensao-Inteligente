# Decisao de geolocalizacao do agente

## Decisao

A localizacao atual do agente e exibida apenas localmente no aplicativo mobile. O app nao envia a posicao do agente ao backend e nao persiste essa informacao automaticamente.

## Justificativa

Esta abordagem atende ao uso operacional imediato do mapa com menor impacto de privacidade. Qualquer rastreamento periodico exigiria base legal explicita, novo endpoint, modelo de dados, politica de retencao e controles de auditoria/LGPD.

## Comportamento implementado

- O app solicita consentimento antes de pedir permissao de localizacao ao sistema.
- O dialogo informa que a localizacao nao sera enviada ao backend nem salva automaticamente.
- A posicao atual usa marcador distinto dos pins de operacao/alvo.
- A atualizacao da posicao e manual pelo botao de GPS no mapa.
- Se a posicao atual falhar, o app tenta exibir a ultima localizacao conhecida com marcador/tooltip distinto.
- Permissao negada, permissao bloqueada e GPS indisponivel exibem aviso no mapa.

## Documentacao

Foi adicionada a dependencia `geolocator` ao app Flutter para obter a localizacao do dispositivo mediante permissao do usuario.

No Android, foram declaradas as permissoes `ACCESS_COARSE_LOCATION` e `ACCESS_FINE_LOCATION` no `AndroidManifest.xml`.

Foi criado o servico `AgentLocationService`, responsavel por:

- verificar se o GPS/servico de localizacao esta ativo;
- verificar e solicitar permissao de localizacao;
- obter a posicao atual do agente;
- buscar a ultima posicao conhecida quando a posicao atual nao estiver disponivel;
- retornar erros tratados para permissao negada, permissao bloqueada, GPS indisponivel e localizacao indisponivel.

Foi criado o widget/mixin `AgentLocationMapMixin`, responsavel por:

- exibir dialogo explicativo antes de acionar a permissao nativa do sistema;
- deixar claro que a localizacao e usada apenas no dispositivo;
- exibir aviso visual quando o recurso estiver desativado, bloqueado ou indisponivel;
- exibir botao manual para atualizar a localizacao;
- montar o marcador de localizacao do agente para uso nos mapas;
- diferenciar visualmente a posicao atual e a ultima posicao conhecida.

O marcador do agente foi integrado aos seguintes mapas:

- mapa de detalhes da operacao;
- mapa em tela cheia da operacao;
- mapa de detalhes do suspeito/alvo;
- mapa em tela cheia do suspeito/alvo;
- tela de selecao de localizacao.

A posicao atual do agente e exibida com marcador circular verde. A ultima posicao conhecida e exibida com marcador circular laranja e tooltip diferente.

A atualizacao da localizacao e manual pelo botao de GPS no mapa. Ao abrir a tela pela primeira vez, o app solicita consentimento; apos autorizado, busca a localizacao localmente.

Nao foi criada nenhuma alteracao no backend. Nao foi criado endpoint novo. Nao foi adicionada chamada ao `ApiClient` para enviar latitude/longitude do agente. Nenhuma localizacao do agente e transmitida silenciosamente ou persistida automaticamente.

## Issue

Implementada a exibicao local da localizacao atual do agente nos mapas do app mobile, mediante consentimento explicito. A feature adiciona permissao de geolocalizacao, marcador visual distinto, atualizacao manual, tratamento de permissao negada/GPS indisponivel e diferenciacao entre posicao atual e ultima posicao conhecida. A decisao arquitetural adotada foi manter a localizacao apenas no dispositivo, sem envio ou persistencia no backend.

## Commit

Versao em portugues:

feat(maps): exibir localizacao local do agente nos mapas

- add geolocator dependency and Android location permissions

- request explicit consent before enabling agent location on map screens

- add reusable local agent location service and map marker controls

- show distinct marker for current position and last known position

- add manual location refresh and visible warnings for denied permission or disabled GPS

- document local-only architecture with no backend persistence or silent transmission

Versao em ingles:

feat(maps): show local agent location on maps

- add geolocator dependency and Android location permissions

- request explicit consent before enabling agent location on map screens

- add reusable local agent location service and map marker controls

- show distinct marker for current position and last known position

- add manual location refresh and visible warnings for denied permission or disabled GPS

- document local-only architecture with no backend persistence or silent transmission
