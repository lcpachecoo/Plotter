# Etapa 03 — Navegação, UX e Acessibilidade

**Disciplina:** Tecnologia e Construção de Software 2
**Autor:** Lucas Carvalho Pacheco
**Projeto:** Plotter — gestão de lavoura por talhões

## 1. Objetivo da Etapa

Evoluir o protótipo da Etapa 2 para um fluxo de navegação completo, aplicando ergonomia das ações (Lei de Fitts), princípios básicos de UX e recursos de acessibilidade — incluindo suporte a leitores de tela (TalkBack e VoiceOver).

Continua valendo a limitação das etapas anteriores: não há persistência local nem comunicação com servidor; os dados exibidos são fictícios (`lib/data/mock_data.dart`).

## 2. Estrutura de Navegação Implementada

A navegação passou a ser **centralizada em rotas nomeadas**, declaradas em `lib/routes/app_routes.dart`. Nenhuma tela instancia outra diretamente: todas navegam por nome, o que mantém o fluxo em um único arquivo, permite validar os argumentos recebidos e dá um título legível a cada tela.

```text
MaterialApp (lib/main.dart)
 └── initialRoute: '/'            → LoginScreen
      └── '/home'                 → HomeShell  (casca com as 4 seções principais)
           ├── aba Talhões        → DashboardScreen
           ├── aba Histórico      → HistoricoScreen   (2 abas internas)
           ├── aba Relatórios     → RelatoriosScreen
           └── aba Ajustes        → ConfiguracoesScreen
                │
                ├── '/talhao/detalhe'     → TalhaoDetailScreen   (argumento: Talhao)
                ├── '/talhao/formulario'  → CadastroTalhaoScreen  (argumento opcional: Talhao)
                ├── '/registro/novo'      → NovoRegistroScreen    (argumento opcional: Talhao)
                ├── '/notificacoes'       → NotificacoesScreen
                └── '/ajuda'              → AjudaScreen
```

A estrutura é coerente com o propósito da aplicação: as quatro seções que o produtor consulta o tempo todo (talhões, histórico, relatórios e ajustes) ficam sempre a um toque de distância, enquanto as telas de tarefa (detalhe, formulários, notificações, ajuda) são empilhadas sobre elas e fechadas ao terminar.

### Retorno às telas anteriores

| Situação | Comportamento |
|---|---|
| Tela empilhada (detalhe, formulários, notificações, ajuda) | Seta "Voltar" na barra superior + gesto/botão voltar do aparelho. |
| Dentro de uma seção que não é a primeira | O botão voltar do aparelho retorna à aba **Talhões** antes de sair do app (`PopScope` em `home_shell.dart`). |
| Na aba Talhões | O botão voltar pede confirmação ("Fechar o Plotter?") antes de fechar o aplicativo — evita saída acidental durante o trabalho em campo. |
| Formulário com dados digitados | O voltar abre a confirmação "Descartar alterações?", preservando o que foi digitado se o usuário escolher continuar. |
| Login concluído | `pushReplacementNamed`: o voltar não retorna para a tela de login. |
| Sair da conta | `pushNamedAndRemoveUntil`: toda a pilha é descartada, impossibilitando voltar para dentro de uma sessão encerrada. |
| Rota inexistente | `onUnknownRoute` exibe uma tela explicativa com o botão "Voltar ao início" em vez de uma tela em branco. |

## 3. Telas e Mecanismos de Acesso

| # | Tela | Arquivo | Como se chega até ela |
|---|---|---|---|
| 1 | Login | `lib/screens/login_screen.dart` | Tela inicial da aplicação. |
| 2 | Dashboard (Talhões) | `lib/screens/dashboard_screen.dart` | Botão "Entrar"; 1ª aba da barra inferior/menu lateral; atalho "Ver talhões" em Relatórios; menu "..." → nada mais empilhado. |
| 3 | Histórico e Agenda | `lib/screens/historico_screen.dart` | 2ª aba da navegação principal; atalho "Ver histórico" no cabeçalho da seção de talhões. |
| 4 | Relatórios | `lib/screens/relatorios_screen.dart` | 3ª aba da navegação principal. |
| 5 | Ajustes | `lib/screens/configuracoes_screen.dart` | 4ª aba da navegação principal; item "Ajustes" no menu "..." do Dashboard. |
| 6 | Detalhes do Talhão | `lib/screens/talhao_detail_screen.dart` | Toque em qualquer cartão de talhão (Dashboard), em uma linha de "Status por talhão" (Relatórios), em um item do Histórico/Agenda ou em uma notificação. |
| 7 | Cadastro/Edição de Talhão | `lib/screens/cadastro_talhao_screen.dart` | Botão flutuante "Novo talhão" (Dashboard); botão "Editar talhão" e ícone de lápis na barra superior do detalhe. |
| 8 | Novo Registro | `lib/screens/novo_registro_screen.dart` | Botão flutuante "Registro" (Histórico); botão "Novo registro" no detalhe do talhão (já vinculado àquele talhão). |
| 9 | Notificações | `lib/screens/notificacoes_screen.dart` | Sino da barra superior do Dashboard (com contador); menu lateral em telas largas; item "Notificações recebidas" em Ajustes. |
| 10 | Ajuda e acessibilidade | `lib/screens/ajuda_screen.dart` | Menu "..." do Dashboard; ícone "?" em Relatórios e no menu lateral; item em Ajustes. |
| — | Casca de navegação | `lib/screens/home_shell.dart` | Não é uma tela: organiza as quatro seções principais. |

Em relação à Etapa 2 foram acrescentadas duas telas (Notificações e Ajuda), e os pontos que antes eram "mortos" (sino, botão "Editar talhão", "Esqueci minha senha") passaram a ter destino real.

## 4. Mecanismos de Navegação

### 4.1 Navegação principal adaptável (`home_shell.dart`)

O mecanismo muda conforme a largura disponível, sem alterar a estrutura do aplicativo:

| Largura | Mecanismo | Motivo |
|---|---|---|
| < 700 dp (celular) | `NavigationBar` inferior, 72 dp de altura, rótulos sempre visíveis | Fica na zona de alcance do polegar e forma alvos grandes. |
| 700–1099 dp (tablet) | `NavigationRail` compacto | Aproveita o espaço horizontal sem roubar altura útil. |
| ≥ 1100 dp | `NavigationRail` estendido (ícone + rótulo) com atalhos de notificações e ajuda no rodapé | Em telas grandes cabe o rótulo por extenso, reduzindo ambiguidade. |

O estado de cada seção é preservado por um `IndexedStack`: ao voltar para uma aba, a rolagem e o filtro aplicado continuam como estavam.

### 4.2 Abas internas (`historico_screen.dart`)

O Histórico usa uma `TabBar` com duas abas — **Realizadas** e **Agendadas** — para separar dois conteúdos do mesmo assunto sem criar outra tela. A aba ativa é indicada por cor, peso da fonte e sublinhado de 3 px.

### 4.3 Menu de mais opções

A barra superior do Dashboard traz um `PopupMenuButton` ("Mais opções") com Ajuda, Ajustes e Sair da conta. Ações secundárias ficam agrupadas ali, sem competir visualmente com a ação principal da tela.

### 4.4 Atalhos entre seções

`HomeShellScope` (um `InheritedWidget`) permite que uma seção troque a aba ativa em vez de empilhar mais uma tela — usado em "Ver histórico" (Dashboard) e "Ver talhões" (Relatórios). Assim o usuário não acumula telas repetidas na pilha.

## 5. Mecanismos de Feedback Visual

Todo retorno de ação passa por `lib/utils/app_feedback.dart`, o que mantém a mesma linguagem visual no aplicativo inteiro.

| Mecanismo | Onde aparece | O que comunica |
|---|---|---|
| Mensagem flutuante (`SnackBar`) em três variações — sucesso (verde), erro (vermelho) e aviso (neutro), cada uma com ícone próprio | Salvamentos, filtros, sincronização, preferências | Resultado da ação, em linguagem direta ("Talhão cadastrado com sucesso."). |
| Estado de carregamento | Botões (`PrimaryButton` com `loading`), item "Sincronizar agora", "puxar para atualizar" do Dashboard | A ação foi recebida e está em andamento; o botão fica desabilitado, impedindo envio duplicado. |
| Diálogos de confirmação | Sair da conta, descartar formulário, fechar o app | Pede uma decisão antes de uma ação irreversível. |
| Validação em campo | Formulários de login, talhão e registro | Erro exibido abaixo do próprio campo, com borda vermelha, assim que o usuário interage (`AutovalidateMode.onUserInteraction`). |
| Estados de interação | Cartões, listas e botões: realce de toque (ripple), hover, foco de teclado com borda verde de 3 px, estado desabilitado | Mostra o que é clicável e o que está ativo no momento. |
| Estado selecionado | Aba ativa, indicador usado como filtro (borda colorida + ícone de funil), chips de situação, notificações não lidas (fundo destacado + marcador) | Situação atual da interface. |
| Estados vazios | Lista filtrada sem resultados, histórico/agenda sem itens, notificações zeradas | Explica por que não há conteúdo e oferece a saída ("Mostrar todos os talhões"). |
| Contador no sino | Barra superior do Dashboard (`Badge`) | Quantidade de talhões pendentes. |

Um detalhe corrigido nesta etapa: como as seções ficam dentro da casca de navegação, cada uma recebeu o próprio `ScaffoldMessenger`; sem isso, a mensagem flutuante era ancorada ao `Scaffold` externo e chegava a **cobrir o botão flutuante** do Dashboard. Agora ela sempre aparece acima do botão.

## 6. Principais Decisões de UX

1. **Lei de Fitts — alvos grandes e bem posicionados.** Alvo mínimo de 48 dp em todo o aplicativo (`AppTheme.minTouchTarget`), botões principais com 52 dp de altura e largura preenchida, barra de navegação de 72 dp e cartão de talhão clicável por inteiro — e não por um pequeno botão "abrir".
2. **Ações frequentes perto do polegar.** A navegação principal fica na borda inferior no celular e a ação principal de cada seção é um `FloatingActionButton.extended` no canto inferior direito.
3. **Hierarquia clara de ações.** Uma única ação primária por tela (botão preenchido); ações secundárias contornadas; ações destrutivas ("Sair da conta") em vermelho, separadas das demais e sempre com confirmação.
4. **Identificação clara.** Nenhum ícone aparece sozinho: todo ícone clicável tem rótulo visível ou `tooltip`; os rótulos da barra de navegação estão sempre visíveis; os botões dizem o que fazem ("Cadastrar talhão", e não "OK").
5. **Mensagens compreensíveis.** Erros descrevem o que corrigir ("Informe um número maior que zero (ex.: 42.5)") em vez de mensagens técnicas.
6. **Proteção contra perda de trabalho.** Formulários avisam antes de descartar; o botão voltar do aparelho não fecha o app sem confirmação.
7. **Legibilidade em campo aberto.** Corpo de texto a partir de 15 px, títulos em negrito, textos secundários em `#4F5B52` (7,1:1 de contraste) no lugar do cinza claro usado na Etapa 2.
8. **Consistência.** Tema, feedback e componentes reutilizáveis centralizados (`theme/`, `utils/`, `widgets/`), de modo que as mesmas regras valham em todas as telas.

## 7. Medidas de Acessibilidade

### 7.1 Leitores de tela (TalkBack / VoiceOver)

- **Rótulos descritivos:** cada cartão de talhão é anunciado como um botão único, com uma frase completa ("Talhão 01 - Pivô Norte. Cultura Soja, 42,5 hectares. Estágio Floração (R2). Situação: Pendente. Próxima aplicação: ..."), em vez de fragmentos soltos (`TalhaoCard`, `StatTile`, `StatusBadge`).
- **Agrupamento:** `MergeSemantics` faz rótulo e valor serem lidos juntos ("Estágio atual: Floração"); `ExcludeSemantics` remove ícones puramente decorativos da leitura.
- **Cabeçalhos navegáveis:** títulos de seção usam `Semantics(header: true)`, permitindo pular de seção em seção pelos gestos do leitor de tela.
- **Anúncios de mudanças invisíveis:** troca de aba, filtro aplicado/removido, seleção de chips e mensagens de feedback são anunciados por `SemanticsService.sendAnnouncement` (`AppFeedback.anunciar`), porque são mudanças que não acontecem no ponto onde o leitor está focado.
- **Estados:** campos obrigatórios são anunciados como tais; notificações não lidas têm rótulo "Não lida"; botões em carregamento anunciam "Processando, aguarde".
- **Idioma:** `flutter_localizations` com locale `pt-BR` — os rótulos padrão do Material (inclusive "Voltar" e o seletor de datas) são lidos em português.

### 7.2 Visão e leitura

- **Contraste:** paleta revisada em `lib/theme/app_theme.dart`, com o valor de contraste anotado em comentário ao lado de cada cor. Todas as cores de texto/ícone atingem no mínimo 4,5:1 sobre o fundo claro (WCAG 2.1 AA) — o laranja de "pendente", por exemplo, passou de `#EF6C00` (3,1:1, insuficiente) para `#BF5000` (4,8:1).
- **A cor nunca é o único indicador:** situação do talhão combina cor + ícone + texto; filtro ativo combina borda + ícone + faixa explicativa; notificação não lida combina fundo, marcador e rótulo semântico.
- **Tamanho de fonte do sistema:** a aplicação respeita a configuração do aparelho, limitada a 1,8× (`textScaler.clamp` em `main.dart`); a altura dos cartões acompanha essa escala, evitando corte de texto.
- **Tipografia:** corpo a partir de 15 px e rótulos de navegação em 13 px com peso reforçado.

### 7.3 Motricidade e teclado

- Alvos de toque de no mínimo 48 dp, densidade visual padrão (não compacta) e `MaterialTapTargetSize.padded` no tema.
- Foco de teclado sempre visível (borda verde de 3 px em botões e campos).
- Encadeamento do foco entre campos dos formulários (`TextInputAction.next` + `FocusNode`), com envio direto pelo teclado no último campo.
- Dicas de preenchimento (`autofillHints`) e botão de mostrar/ocultar senha.

### 7.4 Verificação automatizada

O arquivo `test/widget_test.dart` inclui um grupo "Acessibilidade" que valida as telas contra as diretrizes oficiais do Flutter:

```dart
await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
await expectLater(tester, meetsGuideline(textContrastGuideline));
```

## 8. Instruções para Execução e Teste da Navegação

### 8.1 Executar

Pré-requisitos: Flutter SDK instalado e um emulador/dispositivo disponível.

```bash
flutter pub get
flutter run
```

### 8.2 Verificação automatizada

```bash
flutter analyze   # análise estática (sem avisos)
flutter test      # 9 testes: fluxo de navegação + diretrizes de acessibilidade
```

Os testes cobrem: exibição do login, entrada até o Dashboard, troca de seção pela barra inferior, abertura e retorno do detalhe do talhão, abertura das notificações pelo sino, cadastro com retorno e confirmação, e o aviso de descarte de formulário.

### 8.3 Roteiro de teste manual da navegação

1. **Entrada:** abra o app, apague o campo de senha e toque em "Entrar" — o erro aparece no campo e uma mensagem vermelha é exibida. Preencha novamente e entre; o botão mostra "Aguarde…" durante o processo.
2. **Seções:** percorra as quatro abas da barra inferior; observe o destaque da aba ativa e que a rolagem de cada seção é preservada.
3. **Filtro e feedback:** no Dashboard, toque no indicador "Talhões pendentes" — a lista é filtrada, uma faixa "Filtrando por: Pendente" aparece e uma mensagem confirma a ação. Toque em "Limpar" para desfazer.
4. **Ida e volta:** abra um talhão, use "Novo registro", preencha e salve — o app retorna ao detalhe com a confirmação. Volte pela seta da barra superior.
5. **Proteção de formulário:** abra "Novo talhão", digite algo e tente voltar — confirme o diálogo "Descartar alterações?".
6. **Abas internas:** na seção Histórico, alterne entre "Realizadas" e "Agendadas" e toque em um item para abrir o talhão correspondente.
7. **Menus:** use o sino (notificações) e o menu "..." da barra superior (ajuda, ajustes, sair).
8. **Voltar do aparelho:** estando em Relatórios, use o botão voltar do sistema — o app volta para a aba Talhões; use novamente e confirme o diálogo de fechamento.
9. **Tamanho de tela:** redimensione a janela (ou rode em tablet) e confira a troca da barra inferior para o menu lateral, e deste para o menu lateral estendido.
10. **Acessibilidade:** ative o TalkBack (Android) ou o VoiceOver (iOS) e percorra o Dashboard; cada cartão é lido como um botão com a descrição completa, e a troca de aba é anunciada. Aumente a fonte do sistema para conferir o redimensionamento dos cartões.

## 9. Arquivos Criados ou Alterados na Etapa 3

| Arquivo | Situação | Papel |
|---|---|---|
| `lib/routes/app_routes.dart` | novo | Mapa central de rotas nomeadas, argumentos e rota desconhecida. |
| `lib/utils/app_feedback.dart` | novo | Mensagens de sucesso/erro/aviso, anúncios para leitor de tela e diálogos de confirmação. |
| `lib/screens/notificacoes_screen.dart` | novo | Central de notificações com estado lida/não lida. |
| `lib/screens/ajuda_screen.dart` | novo | Mapa de navegação e recursos de acessibilidade dentro do app. |
| `lib/main.dart` | alterado | Rotas nomeadas, localização pt-BR e limite de escala de fonte. |
| `lib/theme/app_theme.dart` | alterado | Paleta com contraste verificado, alvos de 48 dp, estados de foco e tipografia maior. |
| `lib/screens/home_shell.dart` | alterado | Navegação adaptável em três formatos, `PopScope`, `HomeShellScope` e `ScaffoldMessenger` por seção. |
| `lib/screens/dashboard_screen.dart` | alterado | Filtros, menu "...", sino com contador, puxar para atualizar e estado vazio. |
| `lib/screens/historico_screen.dart` | alterado | Abas Realizadas/Agendadas e navegação para o talhão. |
| `lib/screens/relatorios_screen.dart` | alterado | Barras de proporção, linhas clicáveis e atalho entre seções. |
| `lib/screens/configuracoes_screen.dart` | alterado | Preferências funcionais, sincronização com carregamento e saída com confirmação. |
| `lib/screens/login_screen.dart` | alterado | Validação detalhada, carregamento, mostrar/ocultar senha e foco encadeado. |
| `lib/screens/talhao_detail_screen.dart` | alterado | Ações conectadas (novo registro e edição) com retorno de confirmação. |
| `lib/screens/cadastro_talhao_screen.dart`, `novo_registro_screen.dart` | alterados | Guarda de alterações não salvas, campos obrigatórios e campo de data validado. |
| `lib/widgets/*.dart` | alterados | Semântica, estados de interação e tamanhos mínimos nos componentes reutilizáveis. |
| `test/widget_test.dart` | alterado | Testes de fluxo de navegação e de diretrizes de acessibilidade. |
| `pubspec.yaml` | alterado | Inclusão de `flutter_localizations`. |

## 10. Limitações Conhecidas

- Sem persistência local (SQLite) e sem backend: cadastros, registros e preferências valem apenas enquanto o aplicativo está aberto.
- Login não faz autenticação real, e a sincronização é simulada.
- Notificações push ainda não são disparadas pelo sistema operacional; a tela de notificações apresenta os avisos derivados dos dados fictícios.
