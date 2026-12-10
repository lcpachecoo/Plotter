# Plotter

Aplicativo mobile para gestão de lavoura por talhões, criado para centralizar e organizar as atividades diárias de fazendas agrícolas.

## Sobre o Projeto

Produtores rurais frequentemente controlam suas atividades de campo - aplicações de defensivos, fertilizantes - em anotações de papel, o que gera perda de dados e falta de rastreabilidade.

O **Plotter** resolve esse problema centralizando, em um único aplicativo, o controle de cada talhão ou pivô: o que já foi aplicado, o que está pendente e o que está agendado para os próximos dias.

## Problema que a Aplicação Resolve

Substitui o controle manual em papel/cadernos pelo registro digital das aplicações de insumos em cada talhão, evitando perda de dados e dando visibilidade imediata do que já foi feito, do que está pendente e do que está agendado.

## Público-Alvo

Produtores agrícolas, gerentes de fazenda e operadores de campo responsáveis pelo manejo diário de lavouras.

## Funcionalidades Implementadas (Etapas 2 a 8)

Na Etapa 2 foi construída a camada visual da aplicação; na Etapa 3 ela ganhou o fluxo de navegação completo, ergonomia das ações e acessibilidade; na Etapa 4 os dados passaram a ser gravados em um banco SQLite no próprio aparelho; na Etapa 5 o app passou a usar um backend próprio (API REST + PostgreSQL); na Etapa 6 ganhou a previsão do tempo, vinda do serviço externo OpenWeatherMap; na Etapa 7 ganhou estado global de preferências e lembretes pelas notificações do sistema; na Etapa 8 ganhou login real com JWT, comunicação por HTTPS, testes automatizados com cobertura medida e código organizado por funcionalidade:

- Login real com e-mail e senha conferidos pelo servidor (JWT), sessão lembrada no cofre seguro do aparelho, validação por campo, estado de carregamento e mostrar/ocultar senha
- **Criar conta** pela tela de login: nome, e-mail e senha (mínimo de 8 caracteres, com confirmação); a conta nova já entra no app
- Dashboard com painel de status (em dia / pendente), filtro por situação e lista de talhões
- Detalhes do talhão (cultura, estágio, última e próxima aplicação) com ações conectadas
- Previsão do tempo dos próximos 5 dias, indicando os dias favoráveis para pulverizar
- Cadastro, edição e exclusão de talhão (formulário com aviso de alterações não salvas)
- Lançamento, edição e exclusão de registros de aplicação (formulário com data validada; data futura = aplicação agendada)
- **13 tipos de insumo** (herbicida, inseticida, fungicida, acaricida, nematicida, adjuvante, fertilizante de solo, fertilizante foliar, corretivo de solo, inoculante/biológico, tratamento de sementes, regulador de crescimento e outro)
- **Catálogo de insumos no banco de dados** (cerca de 330 princípios ativos e produtos usados no Brasil): ao digitar, o campo "Insumo aplicado" sugere os insumos do tipo escolhido, sem diferenciar acentos; produtos fora da lista podem ser digitados
- **Dose** só com números e vírgula (letras são bloqueadas e o ponto vira vírgula) e **unidade** em lista (L/ha, mL/ha, kg/ha, g/ha, t/ha), sugerida pelo tipo
- **Responsável escolhido de uma lista** de pessoas cadastradas no banco, com a opção **"Adicionar pessoa"** no fim da lista
- Histórico de aplicações em duas abas: realizadas e agendadas
- Relatórios/indicadores consolidados da fazenda
- Notificações de aplicações pendentes e agendadas, com contador de não lidas no sino
- Lembretes no aparelho às 7h do dia de cada aplicação agendada, mesmo com o app fechado
- Ajuda e acessibilidade: mapa de navegação dentro do próprio aplicativo
- Configurações, preferências gravadas no aparelho e status real da conexão com o servidor, com sincronização manual
- Navegação adaptável: barra inferior no celular, menu lateral em tablets e menu lateral estendido em telas largas

### Segurança, testes e qualidade (Etapa 8)

- **Login com JWT:** o servidor guarda só o hash da senha (scrypt), devolve um token assinado e protege as rotas de talhões, registros e clima (`Authorization: Bearer`). Há limite de 10 tentativas erradas a cada 15 minutos, e a mensagem é a mesma para e-mail inexistente e senha errada
- **Token no cofre do sistema** (`flutter_secure_storage`: Android Keystore / iOS Keychain), nunca no `shared_preferences`. Sessão expirada ou recusada pelo servidor volta ao login de qualquer tela, e **Sair da conta** apaga o token e a cópia local dos dados
- **Nenhuma credencial no código:** a tela de login abre vazia; `JWT_SECRET`, senha do banco, chave do OpenWeatherMap e usuário de demonstração ficam no `backend/.env`, e o servidor não sobe se faltar algo ou se o segredo for fraco
- **HTTPS obrigatório:** o app recusa `http://` fora do computador de desenvolvimento (`localhost`/`10.0.2.2`) e em qualquer build de release; Android com `network_security_config` e iOS com App Transport Security; a API atende em HTTPS (`npm run certificado`), envia HSTS e pode recusar HTTP em produção (`EXIGIR_HTTPS`)
- **187 testes automatizados** (125 no app, 62 no backend) no padrão AAA e com mocks: **91,9% de cobertura no app e 97,3% no backend**, com mínimo de 70% verificado automaticamente
- **Análise estática:** `flutter analyze` em modo estrito e `dart format` no app; ESLint, TypeScript estrito e `npm audit` no backend; tudo roda no GitHub Actions a cada envio
- **Organização por funcionalidade** (`lib/features/...`, `backend/src/auth`, `talhoes`, `registros`, `clima`) e responsabilidades separadas (sessão, clima, configuração)
- Detalhes, resultados dos testes e roteiro em [`docs/etapa-08.md`](docs/etapa-08.md)

### Estado global e lembretes de aplicações (Etapa 7)

- **Estado global** com o mecanismo do próprio Flutter (`ChangeNotifier` + `InheritedNotifier`), no mesmo padrão do `PlotterCrud`: `Preferencias` (`lib/core/dados/preferencias.dart`) e `Lembretes` (`lib/features/lembretes/lembretes.dart`) ficam acima do `MaterialApp` e são vistos por todas as telas
- **Avisos lidos** deixaram de ser variáveis da tela de Notificações: o sino do Dashboard e o do menu lateral mostram só os **não lidos**, atualizados na hora, e a leitura continua valendo depois de fechar o app. Se a situação do talhão muda, o aviso volta a aparecer como não lido
- **Preferências de Ajustes** (lembretes, economia de dados) são compartilhadas e gravadas no aparelho com `shared_preferences`
- **Recurso nativo: notificações locais** (`flutter_local_notifications`). Cada aplicação agendada gera um aviso do sistema às 7h do dia, que funciona sem internet e com o app fechado. Os lembretes são refeitos sozinhos a cada cadastro, edição, exclusão ou sincronização, e tocar no aviso abre o talhão
- **Permissões:** `POST_NOTIFICATIONS` (pedida só quando o usuário liga os lembretes, no Android 13+) e `RECEIVE_BOOT_COMPLETED` (reagendar após reiniciar). Sem alarme exato
- **Falhas tratadas:** permissão negada (mensagem com atalho para as configurações), permissão retirada depois (aviso e retorno automático ao liberar), falha ao agendar ("Tentar de novo") e aparelho sem suporte (recurso indisponível, resto do app normal)
- Estados globais, justificativa, permissões, fluxo, falhas e roteiro de teste em [`docs/etapa-07.md`](docs/etapa-07.md)

### Previsão do tempo — serviço externo (Etapa 6)

- Integração com o **OpenWeatherMap** (previsão de 5 dias em intervalos de 3 horas), feita pelo backend na rota `GET /clima/previsao`. A chave do serviço fica só no `backend/.env`, nunca no app ou no repositório
- O servidor resume a previsão por dia e avalia cada intervalo de 3 horas para pulverização: sem chuva, vento de até 10 km/h, temperatura de até 30 °C e umidade de pelo menos 50%
- Cartão **"Condições para aplicação"** no detalhe do talhão, com selo *Favorável* / *Evitar*, motivo e horários favoráveis de cada dia
- No formulário de registro, a previsão da data escolhida aparece logo abaixo do campo de data
- Estados tratados: carregando, sucesso, erro (com "Tentar de novo") e ausência de dados (sem previsão ou data além dos 5 dias)
- Erros do serviço externo (não configurado, chave inválida, limite de consultas, demora, fora do ar) viram mensagens claras no app; cache de 30 min no servidor e de 10 min no app
- Serviço, endpoints, formato dos dados, configuração e roteiro de teste em [`docs/etapa-06.md`](docs/etapa-06.md)

### Backend e integração (Etapa 5)

- API REST em **Node.js + Express + TypeScript** (pasta `backend/`), com PostgreSQL local (Docker) ou no Supabase
- Fluxo completo **criar → visualizar → alterar → excluir** de talhões e registros passando pelo servidor: o app só confirma a operação depois da resposta da API
- Validação no servidor (campos obrigatórios, tipos, datas existentes, valores permitidos, talhão existente), com mensagem por campo exibida no app
- O SQLite do aparelho virou a cópia local dos dados do servidor: sem internet, o app continua exibindo os últimos dados recebidos e avisa que está sem conexão
- "Puxar para atualizar" no Dashboard e "Sincronizar agora" em Ajustes baixam os dados do servidor
- Mensagens claras para servidor fora do ar, tempo esgotado, item já excluído e erro interno
- Fluxo, endpoints, tratamento de erros, decisões técnicas e roteiro de teste em [`docs/etapa-05.md`](docs/etapa-05.md)

### Persistência local (Etapa 4)

- Banco **SQLite** (`sqflite`) com as tabelas `talhoes` e `registros`, ligadas por chave estrangeira com exclusão em cascata
- Todas as operações (criar, recuperar, atualizar e remover) centralizadas em `lib/core/dados/plotter_crud.dart`; as telas não executam SQL
- Os dados são carregados antes da primeira tela e continuam disponíveis após fechar e reabrir o aplicativo
- Na Etapa 4, a primeira execução gravava uma carga de exemplo (`lib/core/dados/mock_data.dart`). Desde a Etapa 5 a carga de exemplo fica no servidor (`npm run seed`), e o banco do aparelho é a cópia dos dados recebidos
- A última e a próxima aplicação de cada talhão são calculadas a partir dos registros gravados
- Detalhes, estrutura das tabelas e roteiro de verificação em [`docs/etapa-04.md`](docs/etapa-04.md)

### Navegação, UX e acessibilidade (Etapa 3)

- Rotas nomeadas centralizadas em `lib/app/app_routes.dart`, com tratamento de rota desconhecida
- Retorno consistente: seta na barra superior, botão voltar do aparelho, confirmação antes de descartar formulários e antes de fechar o app
- Feedback visual padronizado em `lib/core/ui/app_feedback.dart`: mensagens de sucesso/erro/aviso, carregamento, diálogos de confirmação e estados vazios
- Lei de Fitts: alvos de toque de no mínimo 48 dp, ação principal em botão flutuante e navegação na borda inferior
- Contraste mínimo de 4,5:1 em todos os textos, situação indicada por cor + ícone + texto e suporte ao tamanho de fonte do sistema
- Suporte a leitores de tela: rótulos descritivos, cabeçalhos navegáveis, anúncio de trocas de aba e filtros, e interface localizada em português

### Insumos, responsáveis e criação de conta (após a Etapa 8)

- **Banco de dados:** duas tabelas novas no PostgreSQL — `insumos` (catálogo, gravado pelo servidor ao iniciar, em `backend/src/insumos/catalogo.ts`) e `responsaveis`. O SQLite do aparelho guarda uma cópia das duas (versão 2 do banco local), para as sugestões funcionarem sem internet
- **Rotas novas:** `POST /auth/cadastro`, `GET /insumos` (filtros `?tipo=` e `?busca=`), `GET /responsaveis` e `POST /responsaveis`
- **Migração automática:** registros antigos com o tipo "defensivo" recebem o tipo indicado pelo nome do produto (ex.: "Fungicida Triazol" → fungicida) ou "outro", e quem já aparecia como responsável vira uma pessoa cadastrada
- **Testes:** 76 no backend e 136 no app, cobrindo cadastro de conta, catálogo, responsáveis, dose e as duas migrações (servidor e aparelho)

## Limitações Conhecidas

- Sem conexão com o servidor o app permite apenas consultar: criar, editar e excluir exigem a API acessível (ainda não há fila de sincronização offline).
- Sair da conta apaga o token do aparelho, mas não o invalida no servidor: um token copiado antes vale até expirar (7 dias). O app também não usa *certificate pinning*.
- Todos os usuários veem a mesma fazenda, sem perfis com permissões diferentes. Qualquer pessoa com o app pode criar uma conta (não há aprovação do gerente) e ainda não há tela de troca de senha.
- Em desenvolvimento a API pode rodar em HTTP, mas o app só aceita isso para `localhost`/`10.0.2.2` (emulador ou celular por USB). Por Wi-Fi ou em produção, é preciso HTTPS.
- A API está hospedada no plano gratuito do Render, que "dorme" após 15 minutos sem uso: a primeira requisição depois disso pode levar até 1 minuto (o app espera até 60 s antes de mostrar "O servidor demorou para responder").
- Se dois aparelhos editarem o mesmo item, prevalece a última gravação (sem detecção de conflito).
- A previsão do tempo usa uma única localização para a fazenda inteira, cobre só os próximos 5 dias e não fica disponível sem conexão.
- Os lembretes têm horário fixo (7h), entrega aproximada e valem só para aplicações agendadas (talhões pendentes sem data não geram aviso do sistema).
- A preferência "Economia de dados" é gravada, mas ainda não altera a sincronização.
- O estado "lido" das notificações é do aparelho, não da conta. A configuração do iOS segue a documentação do plugin, mas só o Android foi compilado e testado.
- A situação do talhão (em dia / pendente / agendado) é escolhida manualmente, não calculada a partir dos registros.

## Funcionalidades Principais (planejadas)

- Gerenciamento de talhões/pivôs
- Histórico de aplicações de insumos
- Notificações push enviadas pelo servidor (os lembretes locais de aplicações agendadas já existem desde a Etapa 7)
- Painel de status (feito vs. pendente) por talhão
- Sincronização offline, para uso em campo sem internet

## Telas da Aplicação

1. **Login** — tela inicial, autenticação do usuário no servidor (JWT)
   - **Criar conta** — cadastro de um novo usuário, aberto pelo login
2. **Dashboard (Talhões)** — visão geral dos talhões ativos, com filtro por situação
3. **Histórico e Agenda** — abas de aplicações realizadas e agendadas
4. **Relatórios/Indicadores** — visão consolidada da fazenda para o gerente
5. **Ajustes** — conta, preferências e status de sincronização
6. **Detalhes do Talhão** — cultura, estágio e manejo do talhão selecionado
7. **Cadastro/Edição de Talhão** — criação e edição de talhões
8. **Novo Registro** — formulário para lançar uma nova aplicação, com sugestões de insumos do catálogo, dose numérica e escolha do responsável ("Adicionar pessoa")
9. **Notificações** — avisos de aplicações pendentes e agendadas
10. **Ajuda e acessibilidade** — como navegar e quais recursos estão disponíveis

## Fluxo de Navegação

```text
Login
 └── Início (casca de navegação com 4 seções)
      ├── Talhões ──► Detalhes do Talhão ──► Novo Registro
      │      │                      └──────► Editar Talhão
      │      ├──────► Novo Talhão
      │      ├──────► Notificações ──► Detalhes do Talhão
      │      └──────► menu "..." ──► Ajuda · Ajustes · Sair
      ├── Histórico (abas: Realizadas | Agendadas) ──► Novo Registro · Detalhes do Talhão
      ├── Relatórios ──► Detalhes do Talhão
      └── Ajustes ──► Notificações · Ajuda · Sair da conta
```

As quatro seções principais ficam sempre acessíveis pela barra inferior (celular) ou pelo menu lateral (tablet e telas largas); as demais telas são empilhadas sobre elas e fechadas pela seta "Voltar" ou pelo botão voltar do aparelho.

Detalhes completos em [`docs/proposta.md`](docs/proposta.md), [`docs/etapa-02.md`](docs/etapa-02.md), [`docs/etapa-03.md`](docs/etapa-03.md), [`docs/etapa-04.md`](docs/etapa-04.md), [`docs/etapa-05.md`](docs/etapa-05.md), [`docs/etapa-06.md`](docs/etapa-06.md), [`docs/etapa-07.md`](docs/etapa-07.md) e [`docs/etapa-08.md`](docs/etapa-08.md).

## Tecnologias

| Camada | Tecnologia |
|---|---|
| Mobile | Flutter |
| Backend | Node.js + Express + TypeScript — implementado na Etapa 5 (`backend/`) |
| Banco do servidor | PostgreSQL — local via Docker ou no Supabase |
| Banco local (offline) | SQLite (`sqflite`) — Etapa 4; cópia local dos dados do servidor desde a Etapa 5 |
| Comunicação app ↔ API | REST/JSON com o pacote `http` |
| API externa | OpenWeatherMap (previsão do tempo) — Etapa 6, consultado pelo backend |
| Estado global | `ChangeNotifier` + `InheritedNotifier` (Flutter) — `Sessao`, `PlotterCrud`, `Preferencias` e `Lembretes` |
| Preferências no aparelho | `shared_preferences` — Etapa 7 |
| Recurso nativo | Notificações locais (`flutter_local_notifications` + `timezone`) — Etapa 7 |
| Autenticação | JWT (`jsonwebtoken`) e hash scrypt no backend; token no `flutter_secure_storage` (Keystore/Keychain) — Etapa 8 |
| Segurança da API | HTTPS (TLS), `helmet` e `express-rate-limit` — Etapa 8 |
| Testes | `flutter_test` + `mocktail` (app); Vitest + Supertest + pg-mem (backend) |
| Qualidade | `flutter analyze` (modo estrito), `dart format`, ESLint + typescript-eslint, GitHub Actions |

## Instruções para Execução

Pré-requisitos: [Flutter SDK](https://docs.flutter.dev/get-started/install), um emulador Android/iOS (ou dispositivo físico), [Node.js](https://nodejs.org/) 20+ e [Docker](https://www.docker.com/) (ou um projeto no Supabase).

**1. Backend** (em um terminal):

```bash
cd backend
npm install
cp .env.example .env        # veja abaixo o que preencher
npm run gerar-segredo       # copie o valor gerado para JWT_SECRET no .env
docker compose up -d        # PostgreSQL local (porta 5433, só neste computador)
npm run seed                # carga de exemplo + usuário de demonstração
npm run dev                 # API em http://localhost:3000
```

No `.env`, preencha: `POSTGRES_PASSWORD` (a mesma senha que aparece na `DATABASE_URL`), `JWT_SECRET` e o usuário de demonstração (`SEED_USUARIO_NOME`, `SEED_USUARIO_EMAIL` e `SEED_USUARIO_SENHA`, com no mínimo 8 caracteres). O servidor explica o que falta se algo não estiver preenchido. Para a API em HTTPS: `npm run certificado` e as variáveis `TLS_CERT_FILE`/`TLS_KEY_FILE` ([`docs/etapa-08.md`](docs/etapa-08.md#10-instruções-para-executar-os-testes-e-as-ferramentas-de-qualidade)).

**2. App** (em outro terminal, na raiz do projeto):

```bash
flutter pub get
flutter run                                                    # emulador Android → http://10.0.2.2:3000
adb reverse tcp:3000 tcp:3000                                  # celular por USB: liga a porta do celular à do computador
flutter run --dart-define=API_URL=http://localhost:3000        # ...e o app usa o cabo, sem passar pela rede
```

Entre com o e-mail e a senha de `SEED_USUARIO_EMAIL` e `SEED_USUARIO_SENHA`. Por segurança, o app só aceita `http://` para `localhost` e `10.0.2.2` em modo de desenvolvimento. Qualquer outro endereço, e todo build de release, precisa de `https://`:

```bash
flutter build apk --release --obfuscate --split-debug-info=debug-info --dart-define=API_URL=https://api.seu-dominio.com.br
```

Para verificar dispositivos disponíveis: `flutter devices`.

**Previsão do tempo:** crie uma conta gratuita no [OpenWeatherMap](https://home.openweathermap.org/users/sign_up), copie a chave em *API keys* e coloque-a em `OPENWEATHER_API_KEY` no `backend/.env`, junto com as coordenadas da fazenda (`FAZENDA_LAT` e `FAZENDA_LON`). Chaves novas podem levar até 2 horas para serem ativadas. Sem a chave, o resto do app funciona normalmente e o cartão de previsão informa que o serviço não está configurado. Detalhes em [`docs/etapa-06.md`](docs/etapa-06.md#7-configuração-do-serviço).

Verificações automatizadas (as mesmas que rodam no GitHub Actions a cada envio):

```bash
flutter analyze                              # análise estática (modo estrito)
dart format --output=none --set-exit-if-changed lib test tool
flutter test --coverage                      # 136 testes: login, segurança, navegação, persistência, API, clima, lembretes...
dart run tool/verificar_cobertura.dart       # cobertura por arquivo + mínimo de 70%
cd backend && npm run verificar              # ESLint + TypeScript + 76 testes com cobertura mínima de 70%
```

O roteiro de teste manual da navegação está em [`docs/etapa-03.md`](docs/etapa-03.md#8-instruções-para-execução-e-teste-da-navegação), o da persistência (incluindo fechar e reabrir o app) em [`docs/etapa-04.md`](docs/etapa-04.md#8-verificação-da-persistência-após-encerrar-e-reabrir-o-app), o do fluxo completo com o backend em [`docs/etapa-05.md`](docs/etapa-05.md#3-passo-a-passo-para-executar-o-fluxo), o da previsão do tempo em [`docs/etapa-06.md`](docs/etapa-06.md#82-roteiro-de-teste-manual), o do estado global e dos lembretes em [`docs/etapa-07.md`](docs/etapa-07.md#102-roteiro-de-teste-manual) e o do login e da segurança em [`docs/etapa-08.md`](docs/etapa-08.md#104-roteiro-de-teste-manual-da-segurança).

## Estrutura do Projeto

Desde a Etapa 8 o código é organizado **por funcionalidade**: tudo sobre talhões fica em `features/talhoes`, tudo sobre o login em `features/autenticacao`, e assim por diante. O que todas usam fica em `core/`.

```text
Plotter/
├── docs/
│   ├── proposta.md           <-- Proposta técnica/comercial (Etapa 1)
│   ├── arquitetura.md        <-- Visão geral da arquitetura e decisões técnicas
│   ├── evidencias.md         <-- Evidências de funcionamento (prints e testes)
│   ├── etapa-02.md ... etapa-08.md   <-- Documentação de cada etapa
│   └── prints/                <-- Prints do app em funcionamento
├── README.md                  <-- Este arquivo
├── .github/workflows/          <-- Esteira de CI: análise, testes e cobertura
├── backend/                   <-- API REST (Node.js + Express + TypeScript)
│   ├── src/
│   │   ├── auth/               <-- Login, JWT, hash de senha e proteção das rotas
│   │   ├── talhoes/, registros/  <-- Rotas, acesso ao banco e validação de cada recurso
│   │   ├── clima/              <-- Integração com o OpenWeatherMap
│   │   ├── config.ts           <-- Leitura e validação do .env
│   │   └── seguranca.ts        <-- HTTPS e recusa de HTTP em produção
│   ├── test/                   <-- Testes da API (Vitest + Supertest)
│   └── docker-compose.yml      <-- PostgreSQL local
├── android/, ios/             <-- Projetos nativos (inclui a configuração de HTTPS)
├── lib/                       <-- Código-fonte do app
│   ├── main.dart              <-- Inicialização
│   ├── app/                   <-- PlotterApp, rotas e casca de navegação
│   ├── core/                  <-- Cliente da API, banco local, modelos e componentes visuais comuns
│   └── features/
│       ├── autenticacao/      <-- Login, sessão e cofre do token
│       ├── talhoes/           <-- Dashboard, detalhe e cadastro de talhão
│       ├── registros/         <-- Novo registro e histórico
│       ├── clima/             <-- Previsão do tempo
│       ├── lembretes/         <-- Lembretes e notificações
│       ├── ajustes/           <-- Ajustes e ajuda
│       └── relatorios/        <-- Indicadores
├── test/                      <-- Testes do app, na mesma estrutura de lib/
└── tool/                      <-- Verificação da cobertura mínima
```

**Sobre `lib/` e `test/`:** a estrutura sugerida pela disciplina usa `src/` e `tests/`, mas no Flutter o código do app precisa ficar em `lib/` e os testes em `test/`, porque são as pastas que as ferramentas (`flutter run`, `flutter test`) procuram. Por isso foi mantido o padrão do Flutter. No backend o código fica em `backend/src/`. Mais detalhes em [`docs/arquitetura.md`](docs/arquitetura.md#4-organização-das-pastas).

## Uso de Ferramentas de IA

Conforme a seção 5 das regras da disciplina, registro que usei o **Claude Code** (assistente de IA da Anthropic) como apoio durante o desenvolvimento: para tirar dúvidas, sugerir e revisar código, escrever testes e revisar a documentação. As decisões do projeto (escopo, telas, tecnologias e funcionalidades) foram minhas. Todo o código foi revisado e testado por mim, e as verificações automatizadas descritas acima comprovam o funcionamento.

## Documentação

Consulte a visão geral da arquitetura em [`docs/arquitetura.md`](docs/arquitetura.md), as evidências de funcionamento em [`docs/evidencias.md`](docs/evidencias.md), a proposta técnica/comercial completa em [`docs/proposta.md`](docs/proposta.md), a documentação da Etapa 2 em [`docs/etapa-02.md`](docs/etapa-02.md), a da Etapa 3 (navegação, UX e acessibilidade) em [`docs/etapa-03.md`](docs/etapa-03.md) a da Etapa 4 (persistência local) em [`docs/etapa-04.md`](docs/etapa-04.md), a da Etapa 5 (backend e fluxo completo) em [`docs/etapa-05.md`](docs/etapa-05.md) a da Etapa 6 (integração com o serviço externo de previsão do tempo) em [`docs/etapa-06.md`](docs/etapa-06.md) a da Etapa 7 (estado global e lembretes pelas notificações do aparelho) em [`docs/etapa-07.md`](docs/etapa-07.md) e a da Etapa 8 (segurança, testes e qualidade de código) em [`docs/etapa-08.md`](docs/etapa-08.md).

Prints do app em funcionamento (fluxo principal, lembretes e tratamento de falhas), capturados em um celular Android real **na Etapa 7** (antes do login com JWT), estão em [`docs/prints/`](docs/prints/README.md).
