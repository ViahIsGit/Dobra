---
name: dobra-m3-ios
description: Criar ou revisar telas, componentes, temas e animações SwiftUI do Dobra com Material 3 Expressive, navegação nativa e acessibilidade. Usar em mudanças de interface. Dispensar em tarefas exclusivas de rede ou persistência.
---

# Design do Dobra

Antes de editar uma tela, identifique a informação mais importante, a ação principal e o estado que deve sobreviver ao voltar. Observe os componentes e previews existentes. Reutilize os tokens semânticos do projeto.

## Hierarquia e forma

- Reservar a expressão visual mais forte para a seleção ativa, a mudança de contexto ou a ação principal. No chat, deixar a conversa ocupar a maior área. Agrupar por autor e intervalo de tempo, sem um cartão por mensagem.
- Usar uma dobra no canto superior direito como assinatura. Desenhar uma Shape com um pequeno chanfro diagonal e uma face tonal interna, como uma ponta de papel dobrada. Usar a mesma geometria no símbolo do app, na seleção do servidor e no marcador de leitura. Manter texto, hit testing e foco acessível fora do recorte.
- Criar botões conectados para opções da mesma família. Usar extremidades arredondadas, cantos internos menores e uma mudança de forma e peso na seleção. Manter o alvo de toque estável. Usar uma barra de ferramentas contextual para ações de mensagem.
- Preferir fundos opacos, planos tonais e separação por espaço. Evitar Liquid Glass nos componentes próprios, blur decorativo, gradientes genéricos, neon, sombras pesadas, emojis como ícones de navegação e uma cápsula flutuante com cinco ícones. Preservar os controles de sistema quando fizerem parte de um fluxo nativo.

## Cor, tipo e composição

- Centralizar em um tema SwiftUI os pares primary/onPrimary, primaryContainer/onPrimaryContainer, secondary, tertiary, surface, surfaceContainer, onSurface, onSurfaceVariant, outline e error, com os respectivos conteúdos legíveis. Criar paletas independentes para claro, escuro e preto OLED. Partir de ameixa #6737B8, lilás #EADDFF e damasco #FFB68B. Ajustar cada par após medir contraste. Oferecer também sálvia e oceano.
- Usar grade de 4 pt, margens horizontais de 16 pt e variações de 4, 8, 12, 16, 24 e 32 pt de espaçamento. Usar raios diferentes conforme o agrupamento. Evitar aplicar o mesmo retângulo arredondado a tudo.
- Preferir Google Sans Flex nos títulos somente com arquivo disponível e licença de redistribuição conferida. Usar SF Pro Rounded via fonte do sistema como alternativa. No corpo, usar a fonte de leitura do iOS com Dynamic Type. Manter código monoespaçado e títulos de canal compactos. Usar SF Symbols ou formas vetoriais originais para controles.
- Desenhar um único elemento dominante por estado. Validar a hierarquia em escala de cinza e com nomes longos, texto ampliado, teclado e áreas seguras.

## Movimento e acessibilidade

- Para uma reação, mudar o preenchimento e animar a contagem uma vez. Para trocar de canal, manter o cabeçalho estável e atualizar o conteúdo. Para expandir o seletor, fazer a dobra acompanhar o item selecionado. Reservar molas para geometria, transições curtas de opacidade para conteúdo e feedback tátil discreto para ações confirmadas.
- Experimentar 120–180 ms para feedback local e 240–340 ms para transições maiores. Ajustar observando o gesto. Aceitar interrupções e vários toques rápidos. Evitar quicar toda a lista ou animar cada mensagem ao rolar.
- Com Reduzir Movimento, desativar deslocamento, morphing e escala. Usar mudança de estado imediata ou dissolução curta. Respeitar Aumentar Contraste e Diferenciar sem Cor. Usar texto, forma e acessibilidade além da cor para seleção e não lidos.
- Garantir controles com alvo mínimo de 44 × 44 pt. Verificar contraste de 4,5:1 para texto comum e 3:1 para texto grande e elementos gráficos essenciais. Criar rótulos, valores e ações VoiceOver. Fornecer alternativa por toque a todo gesto.
- Ao terminar, revisar previews claros e escuros, largura compacta, tamanho de texto de acessibilidade e falha de conteúdo. Se houver simulador, inspecionar capturas e corrigir recortes, saltos e sobreposições. Declarar verificações pendentes quando não houver ambiente para executá-las.
