# Dobra

Cliente independente em Swift 6 para iOS e iPadOS 18+. Interface em português do Brasil. Sem dependências externas para compilar o app.

## Rodar e experimentar

1. Abra **Dobra.xcodeproj** no Xcode 16.2 ou mais novo. Selecione o scheme **Dobra** e um iPhone 16 com iOS 18+. Use ⌘R. Para um aparelho físico, ajuste Team e Bundle Identifier.
2. Escolha **Explorar demonstração**. Em Oficina → #estúdio, toque numa capa para ampliá-la e em A ou B para votar. Deslize uma mensagem para a esquerda, toque no texto ou abra o menu de contexto para responder.
3. Role para cima, deixe um rascunho e toque no título para trocar para #mixagem. Volte ao #estúdio e reabra o app. Compare o trecho e o rascunho. Em **Opções do canal**, use **Ler trecho anterior**, **Simular 3 novas**, **3 novas** e **Voltar ao ponto**. Também é possível provocar uma falha no próximo envio.
4. Volte pela borda. Busque “baixo separado”, abra o resultado ou visite Salvos. No avatar ficam aparência, transmissão do iOS, reinício exclusivo da demo e saída.

O serviço local gera 2.000 mensagens no estúdio e entrega o histórico à tabela em páginas de 40 ao subir. O arquivo protegido guarda alterações, rascunhos, favoritos e posições. As imagens são reduzidas e decodificadas fora da interface, com cache de até 24 itens e limite de custo de 32 MiB. O sistema pode descartar imagens antes disso.

## Configurar o Discord

No [Developer Portal](https://discord.com/developers/applications), crie uma aplicação, copie o Application ID e habilite **OAuth2 → Public Client** para renovar sem segredo. Registre exatamente `discord-APP_ID:/authorize/callback` substituindo APP_ID pelos dígitos, com uma única barra após os dois-pontos. Copie `Config/Local.example.xcconfig` para `Config/Local.xcconfig` e preencha apenas `DISCORD_CLIENT_ID`. O Info.plist registra o esquema automaticamente. Recompile e escolha **Conectar Discord**. A demo funciona sem configuração.

| Recurso | Escopo | Operação | Falta de autorização ou falha |
|---|---|---|---|
| Sessão | `identify guilds` | GET `https://discord.com/oauth2/authorize`, POST `https://discord.com/api/oauth2/token` | Erro visível, reconexão ou demo |
| Perfil | `identify` | GET `/users/@me` | 401 renova uma vez, 403 informa recusa |
| Servidores | `guilds` | GET `/users/@me/guilds?limit=200&after=…` | Mesma regra, sem preencher com canais simulados |
| Salvos | Local por conta | Abre `https://discord.com/channels/{servidor ou @me}/{canal}/{mensagem}` | Link inválido é rejeitado. O Discord controla a leitura |
| Autorizar aviso | `webhook.incoming` separado | Mesmo fluxo OAuth com consentimento específico | Sem webhook, só há opção de autorizar |
| Publicar aviso | Token do webhook | POST `/webhooks/{id}/{token}?wait=true` | Sem repetição automática. Confira o canal se a confirmação faltar |

Rotas relativas usam `https://discord.com/api/v10`. ASWebAuthenticationSession usa PKCE S256, state aleatório e verifica o destino e o emissor. Keychain guarda tokens no aparelho. Em 429, o cliente bloqueia novas chamadas pelo prazo indicado. Desconectar apaga credenciais e limpa a sessão em memória. Links e notas voluntários ficam em arquivo protegido separado por conta. Remova-os em Salvos antes de sair se quiser apagá-los. Revogue permissões no Discord e remova webhooks nas integrações do servidor quando necessário.

Para validar, compare o perfil e os servidores com o Discord. Cole um link em **Salvos**, pesquise pela nota e reabra o endereço. O megafone pede autorização separada. Confira nome da integração, ID do canal e prévia, depois cancele para testar sem publicar. A confirmação explícita envia como integração com `allowed_mentions.parse` vazio. Não há histórico, DMs, voz ou presença reais.

**Compartilhar tela** usa o [seletor do ReplayKit](https://developer.apple.com/documentation/replaykit/rpsystembroadcastpickerview) em aparelho físico. O Dobra não consulta nem falsifica a localização. Um provedor instalado precisa oferecer a transmissão. O seletor não concede acesso à transmissão do Discord nem altera restrições regionais do provedor.

## Referências e decisões

A [branch padrão v2](https://github.com/SwiftcordApp/Swiftcord/tree/d1d1ee14535e2ef20b9da25d67281b09267adaf3) continha README, imagem e página pública. A [lista de branches](https://api.github.com/repos/SwiftcordApp/Swiftcord/branches) só listou v2. A [árvore main](https://api.github.com/repos/SwiftcordApp/Swiftcord/git/trees/main?recursive=1) retornou 404. Não foi possível inspecionar a arquitetura interna. Do [README e da imagem de apresentação](https://github.com/SwiftcordApp/Swiftcord/blob/v2/README.md) adaptei três decisões observáveis.

- Faixa de servidores junto aos canais. `Home.swift` recolhe a faixa e usa a largura toda para o chat no iPhone.
- Mensagens em fluxo com autor, conteúdo rico e prévias. `MessageRow.swift` agrupa por intervalo, oferece reações de toque e amplia as artes.
- Troca rápida de conversas com compositor na base. `Chat.swift`, `Timeline.swift` e `Studio.swift` usam seletor no título, rascunhos e uma âncora por canal com ID, deslocamento e vizinhos.

Implementação e vetores próprios. Nenhum código, fonte ou arte do Swiftcord foi redistribuído. Fontes de sistema e SF Symbols via APIs nativas. `Artwork/export.py` só é necessário para regenerar os PNGs do SVG, com CairoSVG e Pillow.

Consultas de design e processo — [pesquisa M3 Expressive](https://design.google/library/expressive-material-design-google-research), [Material](https://m3.material.io/) (página dependente de JavaScript), [HIG para iOS](https://developer.apple.com/design/human-interface-guidelines/designing-for-ios), [Skills](https://developers.openai.com/codex/skills/). Integração — [OAuth2](https://docs.discord.com/developers/topics/oauth2), [retorno móvel](https://docs.discord.com/developers/discord-social-sdk/development-guides/account-linking-on-mobile), [usuários](https://docs.discord.com/developers/resources/user), [webhooks](https://docs.discord.com/developers/resources/webhook), [limites](https://docs.discord.com/developers/topics/rate-limits), [política](https://support-dev.discord.com/hc/en-us/articles/8563934450327-Discord-Developer-Policy).

## Builds do GitHub Actions

Em [Actions](https://github.com/ViahIsGit/Dobra/actions/workflows/ios.yml), abra a execução do commit e consulte **Artifacts**. O job `iphone` compila em Release e empacota `Dobra-sem-assinatura.ipa` para arm64. É preciso assinar o pacote com certificado e perfil válidos antes da instalação no aparelho. O job `simulator` gera um ZIP com o app de simulador e executa os testes. Ambos usam a configuração de demonstração.

## Testar

- `swift test` na raiz testa o núcleo com transporte e credenciais simulados. No Linux com Swift 6.2.3 passaram 14 testes, incluindo contraste, restauração, paginação, renovação e proteção contra duplicatas.
- ⌘U executa testes de núcleo e XCUITest. `.github/workflows/ios.yml` descobre simuladores no macOS, prefere iPhone 16 e usa `CODE_SIGNING_ALLOWED=NO`. Os testes de interface reiniciam dados da demo no simulador de teste.
- Pendentes em ambiente Apple — compilar o app, rodar XCUITest, rever previews, VoiceOver, teclado, Reduzir Movimento, contraste elevado, texto ampliado e escala de cinza em iPhone compacto, iPhone 16 e iPad, claro e escuro. Validar OAuth e ReplayKit no aparelho. Não houve transmissão nem publicação real.
