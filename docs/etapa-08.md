# Etapa 08 — Segurança, Testes e Qualidade de Código

**Disciplina:** Tecnologia e Construção de Software 2
**Autor:** Lucas Carvalho Pacheco
**Projeto:** Plotter — gestão de lavoura por talhões

## 1. Objetivo da Etapa

Deixar o Plotter mais **confiável, seguro e organizado**, seguindo as Aulas 18 (segurança: chaves, tokens JWT e HTTPS) e 22 (testes de unidade e de widgets).

Situação antes desta etapa:

- **Credencial escrita no código.** A tela de login já abria com `produtor@fazenda.com` / `plotter123` preenchidos, e o "login" era só uma espera de 600 ms: qualquer senha entrava.
- **API sem autenticação.** Quem alcançasse o servidor podia ler, criar e apagar talhões sem token nenhum.
- **HTTP liberado para qualquer endereço.** O `AndroidManifest.xml` tinha `usesCleartextTraffic="true"`, o que deixava o app usar HTTP sem criptografia com qualquer servidor.
- **Senha do banco no `docker-compose.yml`**, versionado no Git.
- **Código organizado por tipo de arquivo** (`screens/`, `widgets/`, `data/`...), com a ação "Sair da conta" copiada em duas telas e o `PlotterCrud` acumulando funções demais.

Resultado:

- **Login real com JWT:** senha guardada só como hash no servidor, token assinado, rotas protegidas e limite de tentativas.
- **Token no cofre do sistema** (`flutter_secure_storage`: Android Keystore / iOS Keychain), apagado ao sair ou quando o servidor o recusa.
- **HTTPS obrigatório** fora do computador de desenvolvimento: conferido pelo próprio app, reforçado pelas regras do Android/iOS e exigido pelo servidor.
- **Nenhum segredo no código:** tudo vem do `.env` (servidor) ou da compilação (app), e o servidor valida a configuração ao iniciar.
- **187 testes automatizados** (125 no app e 62 no backend), com **91,9% de cobertura no app e 97,3% no backend**, e verificação automática do mínimo de 70%.
- **Análise estática em modo estrito** no app (`flutter analyze`) e **ESLint + TypeScript** no backend, todos sem avisos.
- **Código organizado por funcionalidade** (`features/autenticacao`, `features/talhoes`...) no app e no backend.
- **Esteira de CI** no GitHub Actions, que roda tudo isso a cada envio.

## 2. Informações Sensíveis e Como São Protegidas

| Informação | Onde fica | Proteção |
|---|---|---|
| **Senha do usuário** | Digitada no login; no banco, só o **hash** | Viaja uma única vez, dentro do HTTPS, até `POST /auth/login`. O servidor guarda um hash **scrypt** com sal aleatório (`backend/src/auth/senha.ts`), comparado em tempo constante. O app **não guarda a senha** em lugar nenhum e apaga o campo quando o login falha. |
| **Token JWT da sessão** | App: cofre seguro; servidor: não guarda | `flutter_secure_storage` (seção 4). Leva só o id e o nome do usuário, nunca a senha ou o e-mail (regra de ouro da Aula 18). |
| **`JWT_SECRET`** (assina os tokens) | `backend/.env` | Fora do Git (`.gitignore`). O servidor **não sobe** sem ele, se ele for curto (< 32 caracteres) ou se for o valor de exemplo (`backend/src/config.ts`). `npm run gerar-segredo` gera um valor aleatório. |
| **Chave do OpenWeatherMap** | `backend/.env` | Desde a Etapa 6 só o servidor fala com o serviço; a chave nunca vai para o app. Os logs não imprimem a URL (que contém a chave). |
| **Senha do PostgreSQL** | `backend/.env` | Saiu do `docker-compose.yml`: o Docker lê `POSTGRES_PASSWORD` do `.env` e recusa subir sem ela. O banco local só aceita conexões do próprio computador (`127.0.0.1:5433`). |
| **Usuário de demonstração** | `backend/.env` (`SEED_USUARIO_*`) | O `npm run seed` cria o usuário a partir do `.env` (senha com no mínimo 8 caracteres) e grava só o hash. Antes, o acesso de exemplo estava escrito na tela de login. |
| **Chave privada do HTTPS** | `backend/certs/` | Gerada localmente (`npm run certificado`), pasta ignorada pelo Git. |
| **Endereço da API** | Compilação do app (`--dart-define=API_URL=...`) | O endereço de produção não fica no código: o único padrão é o do emulador em desenvolvimento (`http://10.0.2.2:3000`). É validado ao abrir o app (seção 3). |
| **A própria API em desenvolvimento** | `HOST` no `.env` | Por padrão escuta só no próprio computador (`127.0.0.1`), por onde chegam o emulador e o celular com `adb reverse`; não fica exposta no Wi-Fi. |
| **Dados da fazenda no aparelho** (cópia SQLite, preferências) | Pasta privada do app | `allowBackup="false"` e regras de extração (`regras_de_backup.xml`) impedem que vão para o backup na nuvem ou para outro aparelho. Ao **sair da conta**, a cópia local é apagada. |
| **Detalhes técnicos de erros** | Log do servidor | O app recebe só mensagens genéricas ("O servidor encontrou um erro..."). O login responde a mesma mensagem para e-mail inexistente e senha errada, para não revelar quais e-mails existem. |

O arquivo `backend/.env.example` documenta todas as variáveis **sem valores verdadeiros**. A seção 10 mostra como gerar cada uma.

## 3. Estratégia de Comunicação Segura (HTTPS)

O caminho dos dados é **app → API → serviços externos**, e cada trecho é protegido:

```text
App Flutter ──HTTPS + token──► API Node.js ──TLS──► PostgreSQL (Supabase)
                                        └───HTTPS──► OpenWeatherMap
```

### 3.1 No app

1. **Regra do próprio app** — `lib/core/api/endereco_api.dart`. Ao abrir, o app confere o `API_URL`:
   - **HTTPS** é sempre aceito;
   - **HTTP** só é aceito no build de **desenvolvimento** e só para `localhost`, `127.0.0.1` e `10.0.2.2`, endereços em que o tráfego não passa por nenhuma rede (o emulador falando com o computador, ou o celular ligado por USB com `adb reverse`);
   - em qualquer outro caso, inclusive **HTTP no build de release**, o app não se conecta e mostra uma tela explicando o motivo.

   Essa regra vale no Android e no iOS e tem testes de unidade (`test/core/api/endereco_api_test.dart`).

2. **Android** — `network_security_config.xml`, como na Aula 18:
   - `android/app/src/main/res/xml/network_security_config.xml` (release): `cleartextTrafficPermitted="false"` e só certificados de autoridades do sistema;
   - `android/app/src/debug/res/xml/network_security_config.xml` (só `flutter run`): a mesma regra, com exceção apenas para `10.0.2.2`, `localhost` e `127.0.0.1`;
   - o `usesCleartextTraffic="true"` da Etapa 5 foi **removido** do manifest.

3. **iOS** — App Transport Security no `ios/Runner/Info.plist`: `NSAllowsArbitraryLoads = false`, com exceção só para `localhost` (simulador).

4. **Certificado recusado** — se o HTTPS falhar (certificado vencido, de outro site, autoassinado ou uma rede que intercepta a conexão), o cliente da API transforma o erro em *"Não foi possível criar uma conexão segura com o servidor"*, o app mostra o aviso de conexão e **não continua** (`plotter_api.dart`, com teste).

**Quem vale para quê:** o cliente HTTP do Dart (pacote `http`, sobre `dart:io`) **não consulta** o `network_security_config` nem o ATS. Essas regras do sistema valem para o código nativo, os plugins e as WebViews. Para as chamadas do app à API, quem barra o HTTP é a regra do item 1. Por isso ela existe e tem testes; as do sistema são uma proteção a mais.

### 3.2 No servidor

- **HTTPS nativo:** com `TLS_CERT_FILE` e `TLS_KEY_FILE` no `.env`, a API atende em HTTPS (TLS 1.2 ou superior). `npm run certificado` gera um certificado de desenvolvimento para `localhost`, `127.0.0.1` e `10.0.2.2`.
- **Produção atrás de proxy** (Render, Railway, Nginx...): `CONFIAR_PROXY=true` faz a API confiar no `X-Forwarded-Proto` do proxy, e `EXIGIR_HTTPS=true` **recusa com 403** qualquer requisição que não chegou por HTTPS.
- **Cabeçalhos de segurança** com `helmet`: `Strict-Transport-Security` (HSTS), `X-Content-Type-Options: nosniff`, sem `X-Powered-By`.
- **Escuta só no próprio computador por padrão** (`HOST=127.0.0.1`): o emulador e o celular com `adb reverse` chegam por ele. Para aceitar outros aparelhos da rede, use `0.0.0.0` junto com o HTTPS.
- **Avisos ao iniciar:** se a API subir sem HTTPS, em produção sem `EXIGIR_HTTPS` ou com a senha de banco do `.env.example`, o terminal avisa (`avisosDeSeguranca` em `config.ts`).

### 3.3 Serviços externos usados pelo servidor

- **OpenWeatherMap:** sempre `https://`. Desde esta etapa o servidor recusa um `OPENWEATHER_URL` que não seja HTTPS.
- **PostgreSQL do Supabase:** conexão TLS. Com `DATABASE_SSL_CA` (certificado do Supabase) a identidade do servidor também é conferida (`rejectUnauthorized: true`). Sem ele, o canal continua criptografado e o servidor avisa que a identidade não foi conferida.
- **PostgreSQL local (Docker):** sem TLS, porque o tráfego não sai do computador.

## 4. Tokens e Credenciais

### 4.1 Ciclo de autenticação (Aula 18)

```text
1. LoginScreen ── e-mail + senha ──► Sessao.entrar() ──► PlotterApi.entrar()
                                                           POST /auth/login (HTTPS)
2. Servidor: confere o hash scrypt → gera o JWT (HS256, válido por JWT_EXPIRACAO)
3. Sessao: guarda token + usuário no CofreSeguro e entrega o token ao PlotterApi
4. Toda requisição seguinte: "Authorization: Bearer <token>"
5. Servidor: exigirAutenticacao() confere assinatura, emissor e validade
```

| Peça | Arquivo | Responsabilidade |
|---|---|---|
| `Sessao` | `lib/features/autenticacao/sessao.dart` | Estado global de quem está conectado: `entrar`, `restaurar` (ao abrir o app) e `sair` |
| `CofreSeguro` | `lib/features/autenticacao/cofre_seguro.dart` | Único lugar que grava ou lê o token no aparelho |
| `expiracaoDoJwt` | `lib/features/autenticacao/token_jwt.dart` | Lê a validade do token para não usar um token vencido |
| `PlotterApi` | `lib/core/api/plotter_api.dart` | Envia o token no cabeçalho e avisa a sessão quando o servidor responde 401 |
| `PlotterApp` | `lib/app/plotter_app.dart` | Observa a sessão: quando ela termina, volta ao login de qualquer tela |
| `rotasAuth` | `backend/src/auth/rotas.ts` | `POST /auth/login` e limite de tentativas |
| `exigirAutenticacao` | `backend/src/auth/middleware.ts` | Protege `/talhoes`, `/registros` e `/clima` |
| `gerarToken` / `verificarToken` | `backend/src/auth/token.ts` | Assina e confere o JWT (algoritmo fixo HS256, emissor `plotter-api`) |
| `gerarHashSenha` / `conferirSenha` | `backend/src/auth/senha.ts` | Hash scrypt com sal e comparação em tempo constante |

### 4.2 Onde o token é guardado

Seguindo o "dilema do cofre" da Aula 18, o token **não** vai para o `shared_preferences` nem para o SQLite, que gravam em texto aberto. Ele fica no `flutter_secure_storage`:

- **Android:** dados criptografados com **AES-GCM**, e a chave protegida por RSA no **Android Keystore** (hardware), que não sai do aparelho nem vai para backups;
- **iOS:** **Keychain** com `first_unlock_this_device`: acessível só neste aparelho, depois do primeiro desbloqueio, e fora dos backups.

Se o cofre falhar (aparelho sem Keystore), o login continua valendo até o app ser fechado, mas nada é gravado em local inseguro.

### 4.3 Validade, expiração e saída

- **Validade:** `JWT_EXPIRACAO=7d`. Uma semana de uso no campo sem precisar de conexão para entrar de novo.
- **Ao abrir o app:** `Sessao.restaurar()` lê o cofre. Token no prazo abre direto no início, e o app continua funcionando sem internet com a cópia local. Token vencido é apagado junto com a cópia local dos dados, e a tela de login mostra *"Sua sessão expirou. Entre novamente."*
- **Servidor recusou o token (401)** em qualquer requisição: o `PlotterApi` avisa a `Sessao`, que encerra a sessão, e o app volta ao login com o mesmo aviso, limpando a pilha de telas.
- **Sair da conta** (Dashboard ou Ajustes): apaga o token do cofre e da memória e apaga a **cópia local dos dados**.
- **Sair durante uma sincronização:** se os dados do servidor chegarem depois de o usuário sair, eles são descartados e não voltam para o aparelho (`PlotterCrud` usa um contador de "geração" da cópia local).
- **Força bruta:** o servidor aceita no máximo **10 tentativas erradas a cada 15 minutos por IP** (`express-rate-limit`) e depois responde 429.
- **Enumeração de usuários:** e-mail inexistente e senha errada recebem a mesma mensagem e o mesmo tempo de resposta (o hash é calculado nos dois casos).
- **O app não confere a assinatura do token:** o segredo só existe no servidor. O app lê apenas a data de validade, e quem decide se o token vale é sempre o servidor.

## 5. Testes Automatizados

Os testes seguem o padrão **AAA** (*Arrange, Act, Assert*) e usam **dublês** no lugar do mundo externo (Aula 22): SQLite em memória, servidor HTTP simulado (`MockClient`), cofre seguro em memória, notificações falsas e **mocks com `mocktail`**. Nenhum teste precisa de internet, aparelho, Docker ou chave verdadeira.

### 5.1 App Flutter — 125 testes (`flutter test`)

| Arquivo | Tipo | Testes | O que cobre |
|---|---|---|---|
| `test/core/api/endereco_api_test.dart` | Unidade | 10 | **Regra do HTTPS:** release só aceita HTTPS; desenvolvimento aceita HTTP só para localhost/10.0.2.2; endereços malformados recusados |
| `test/features/autenticacao/sessao_test.dart` | Unidade | 13 | Login certo/errado; token enviado em `Authorization` (e não no próprio login); **sessão salva restaurada**; **token vencido descartado** (com os dados); sair apaga cofre e dados; **401 encerra a sessão**; cofre com falha na gravação e na limpeza (mocks) |
| `test/features/autenticacao/cofre_seguro_test.dart` | Unidade | 5 | Guarda/lê/apaga; **a senha nunca é guardada**; conteúdo corrompido descartado; **Keystore com falha** (mock) não derruba o app |
| `test/features/autenticacao/token_jwt_test.dart` | Unidade | 2 | Leitura da validade; tokens malformados |
| `test/features/lembretes/notificacoes_locais_test.dart` | Unidade (mocks) | 9 | Ponte com o plugin nativo de notificações: inicialização, toque, permissão Android/iOS, agendamento sem alarme exato |
| `test/core/api/plotter_api_test.dart` | Unidade | 10 | Integração com a API (Etapa 5): sincronização, gravação, sem conexão, 404, tempo esgotado, erro 500; **certificado HTTPS não confiável**; resposta em formato inesperado; **sincronização que termina depois de sair não grava** |
| `test/core/dados/plotter_crud_test.dart` | Unidade | 6 | Persistência SQLite (Etapa 4), inclusive fechar e reabrir o banco |
| `test/core/dados/preferencias_test.dart` | Unidade | 5 | Preferências gravadas no aparelho (Etapa 7) |
| `test/features/clima/previsao_tempo_test.dart` | Unidade + widget | 13 | `ClimaRepositorio`, cache de 10 minutos, cartão de previsão (carregando, sucesso, erro, sem dados), formulário |
| `test/features/lembretes/lembretes_test.dart` | Unidade | 11 | Lembretes das aplicações agendadas (Etapa 7) |
| `test/app/plotter_app_test.dart` | Widget | 28 | Navegação, cadastro, edição, exclusão, acessibilidade (diretrizes do Material), estado global e **9 testes de login e sessão**: campos vazios, senha errada, servidor fora do ar, token no cofre, sessão salva, sessão vencida, sair e 401 |
| `test/app/telas_test.dart` | Widget | 12 | **App aberto com sessão salva → "Sair da conta" volta ao login**; **token recusado ao tocar em "Sincronizar agora" → login**; filtro do Dashboard, **esqueleto de carregamento** enquanto os dados chegam, Ajuda, **novo registro do início ao fim**, validação, edição, **menu lateral em tablet**, botão voltar, rota desconhecida, Ajustes |
| `test/app/main_test.dart` | Widget | 1 | `main.dart` mostra uma explicação quando o banco do aparelho não abre |

Dublês compartilhados ficam em `test/apoio/`: `login_falso.dart` (servidor de login e token de teste), `app_de_teste.dart` (monta o app inteiro com dublês) e `canal_notificacoes_falso.dart`.

> Durante esta etapa, o teste de tablet encontrou um **erro real**: a barra de progresso dos Relatórios informava ao leitor de tela o valor `"25 por cento"`, e o Flutter exige um número nesse campo. Com o TalkBack ligado, isso gerava erro. Como o texto ao lado já informa o percentual, a barra passou a ser ignorada pelo leitor de tela (`ExcludeSemantics`).
>
> A revisão final encontrou outro **erro real**, comprovado por um teste antes da correção: com o app aberto **por uma sessão salva** (direto no início), "Sair da conta" ou uma sessão expirada **não voltavam ao login**. O `PlotterApp` só lia a situação anterior da sessão quando ela já tinha mudado. Agora ela é lida ao montar o app (`initState`).

### 5.2 Backend — 62 testes (`npm test`, Vitest + Supertest)

| Arquivo | Testes | O que cobre |
|---|---|---|
| `backend/test/auth.test.ts` | 14 | Hash scrypt (sal aleatório, formato inválido); JWT com só id e nome; token de outro segredo, **vencido**, **sem assinatura (`alg: none`)** ou incompleto recusado; login certo abre as rotas; **mesma mensagem para senha errada e e-mail inexistente**; validação; **bloqueio por força bruta (429)**; rotas sem token → 401 com `WWW-Authenticate`; `/health` público |
| `backend/test/config.test.ts` | 12 | Padrões seguros (inclusive `HOST` só local); aviso de senha de banco de exemplo; leitura de HTTPS/proxy; **não sobe sem banco ou segredo**; recusa segredo curto ou de exemplo, porta inválida, TLS incompleto e OpenWeatherMap sem HTTPS; avisos de segurança; TLS com o banco |
| `backend/test/seguranca.test.ts` | 5 | Cabeçalhos do `helmet`; `EXIGIR_HTTPS` recusa HTTP (403); proxy confiável; **servidor HTTPS real** aceito só por quem confia no certificado |
| `backend/test/carga-inicial.test.ts` | 5 | Carga de exemplo só com o banco vazio; datas relativas; **usuário do `.env` criado uma vez, com hash**; `.env` inválido vira erro claro |
| `backend/test/api.test.ts` | 14 | CRUD de talhões e registros com token (Etapa 5); corpo grande demais → 413 |
| `backend/test/clima.test.ts` | 12 | Integração com o OpenWeatherMap simulada (Etapa 6) |

## 6. Arquivos e Módulos Testados (Cobertura)

### 6.1 App — 91,9% das linhas (`flutter test --coverage` + `dart run tool/verificar_cobertura.dart`)

O script `tool/verificar_cobertura.dart` lê o `coverage/lcov.info` e **inclui os arquivos de `lib/` que nenhum teste carregou**, contados como 0%. Isso impede que a cobertura pareça maior do que é. Ele falha (código 1) abaixo do mínimo.

```text
Cobertura por arquivo (linhas cobertas / linhas de código):
  33.3%       6/18  lib/main.dart
  78.6%    121/154  lib/features/talhoes/dashboard_screen.dart
  78.7%      48/61  lib/features/registros/registro_tile.dart
  80.0%      52/65  lib/features/lembretes/aviso_lembretes.dart
  83.1%      49/59  lib/features/lembretes/notificacoes_screen.dart
  85.9%    110/128  lib/features/talhoes/cadastro_talhao_screen.dart
  86.2%    162/188  lib/features/registros/novo_registro_screen.dart
  88.2%      60/68  lib/core/api/plotter_api.dart
  88.4%      61/69  lib/features/registros/historico_screen.dart
  88.9%      24/27  lib/core/ui/primary_button.dart
  90.0%      18/20  lib/features/clima/clima_repositorio.dart
  91.6%     98/107  lib/features/ajustes/configuracoes_screen.dart
  92.0%      23/25  lib/core/dados/database_helper.dart
  92.0%    104/113  lib/app/home_shell.dart
  92.5%      62/67  lib/core/ui/app_theme.dart
  93.8%      15/16  lib/core/api/endereco_api.dart
  93.8%      76/81  lib/features/relatorios/relatorios_screen.dart
  94.2%      49/52  lib/core/dados/preferencias.dart
  94.6%      88/93  lib/features/autenticacao/login_screen.dart
  95.0%    113/119  lib/features/talhoes/talhao_detail_screen.dart
  95.5%      42/44  lib/core/ui/app_feedback.dart
  96.4%      27/28  lib/core/dados/mock_data.dart
  96.5%    111/115  lib/features/lembretes/lembretes.dart
  96.8%    180/186  lib/features/clima/previsao_tempo_card.dart
  97.4%      37/38  lib/features/lembretes/notificacoes_locais.dart
  97.8%    134/137  lib/core/dados/plotter_crud.dart
  98.0%      48/49  lib/app/app_routes.dart
  98.0%      49/50  lib/app/plotter_app.dart
 100.0%   (16 arquivos: sessao, cofre_seguro, token_jwt, sair_da_conta,
           modelos, ajuda_screen, talhao_card, previsao_tempo e widgets de core/ui)

Total: 91.9% (2390 de 2600 linhas, 44 arquivos). Mínimo exigido: 70%.
Cobertura OK.
```

O `main.dart` fica com 33% porque o caminho de sucesso (abrir o banco real do aparelho) só existe em um celular; o teste cobre o caminho de falha.

### 6.2 Backend — 97,3% das linhas (`npm run test:cobertura`)

O mínimo de 70% (linhas, comandos, funções e desvios) está configurado em `backend/vitest.config.ts`: abaixo dele, o comando falha.

```text
 Test Files  6 passed (6)
      Tests  62 passed (62)
-------------------|---------|----------|---------|---------|--------------------
File               | % Stmts | % Branch | % Funcs | % Lines | Uncovered Line #s
-------------------|---------|----------|---------|---------|--------------------
All files          |   96.44 |    90.82 |   97.63 |   97.34 |
 src               |    93.5 |    92.81 |   94.73 |   94.47 |
 src/auth          |     100 |    96.55 |     100 |     100 |
 src/clima         |   98.63 |    91.15 |   97.67 |   99.17 |
 src/registros     |      96 |       70 |     100 |   97.82 |
 src/talhoes       |   97.56 |    83.33 |     100 |     100 |
-------------------|---------|----------|---------|---------|--------------------
```

Ficam fora da medição só os pontos de entrada pelo terminal (`src/server.ts` e `src/seed.ts`), que apenas leem o `.env` e chamam funções que já são testadas.

## 7. Resultado da Execução

Executado em 03/12/2026, no Windows 11, com Flutter 3.47.2 e Node.js 24:

```text
$ dart format --output=none --set-exit-if-changed lib test tool
Formatted 61 files (0 changed)

$ flutter analyze
No issues found!

$ flutter test --coverage
02:00 +125: All tests passed!

$ dart run tool/verificar_cobertura.dart
Total: 91.9% (2390 de 2600 linhas, 44 arquivos). Mínimo exigido: 70%.
Cobertura OK.

$ cd backend && npm run verificar        # lint + tipos + testes com cobertura
> eslint .                               (sem problemas)
> tsc -p tsconfig.check.json            (sem erros, inclusive nos testes)
> vitest run --coverage
 Test Files  6 passed (6)
      Tests  62 passed (62)
Lines        : 97.34% ( 440/452 )
```

**Teste ponta a ponta com o servidor real** (API em HTTPS com o certificado de `npm run certificado` e PostgreSQL 16 em Docker, depois do `npm run seed`):

```text
GET /health (HTTPS)                              200 {"status":"ok"}
  Strict-Transport-Security                      max-age=31536000; includeSubDomains
GET /talhoes sem token                           401 Faça login para continuar.
POST /auth/login com senha errada                401 E-mail ou senha incorretos.
POST /auth/login com senha certa                 200 usuario=produtor@fazenda.com
  conteúdo do token                              {"nome":"Produtor Demonstração","iss":"plotter-api","sub":"1",...}
GET /talhoes com token                           200 4 talhões
GET /talhoes com token adulterado                401 Sessão inválida. Entre novamente.
11ª tentativa errada seguida                     429 Muitas tentativas de login. Aguarde alguns minutos...
HTTP simples na porta HTTPS                      conexão recusada
```

A configuração nativa do Android (rede segura, backup desligado e plugin do cofre) foi verificada com `flutter build apk --debug`.

## 8. Análise Estática e Lint

| Onde | Ferramenta | Configuração |
|---|---|---|
| App | `flutter analyze` (analisador do Dart) com `flutter_lints` | `analysis_options.yaml` |
| App | `dart format` | Formatação oficial do Dart; a CI recusa código fora do padrão |
| Backend | **ESLint** + **typescript-eslint** | `backend/eslint.config.js` |
| Backend | **TypeScript** em modo `strict` (`tsc -p tsconfig.check.json`: código, testes e scripts) | `backend/tsconfig.json` e `backend/tsconfig.check.json` |
| Backend | `npm audit` | Vulnerabilidades conhecidas nas dependências (na CI) |

O que foi endurecido no app nesta etapa:

- **Modo estrito de tipos** (`strict-casts`, `strict-inference`, `strict-raw-types`): proíbe usar o retorno `dynamic` de um JSON como se fosse um `Map` sem conversão explícita. Isso obrigou o cliente da API a converter cada resposta com `as`, e um erro de formato passou a aparecer onde acontece.
- **Regras extras:** imports por pacote e em ordem (`always_use_package_imports`, `directives_ordering`); nenhuma `Future` esquecida (`unawaited_futures` como **erro**); `avoid_dynamic_calls`, `prefer_final_locals`, `close_sinks`, `cancel_subscriptions`, entre outras.

No backend, além das regras recomendadas: `eqeqeq`, `prefer-const`, `no-var`, `consistent-type-imports` e variáveis não usadas como erro.

### Esteira de CI (`.github/workflows/qualidade.yml`)

A cada `push` na `main` ou *pull request*, o GitHub Actions roda dois trabalhos:

- **App:** `dart format`, `flutter analyze`, `flutter test --coverage` e cobertura mínima de 70%.
- **Backend:** `npm ci`, `npm audit`, ESLint, `tsc` e testes com cobertura mínima de 70%.

## 9. Organização e Separação de Responsabilidades

### 9.1 Pastas por funcionalidade

Antes, o `lib/` era organizado por **tipo de arquivo** (`screens/`, `widgets/`, `models/`, `data/`, `state/`, `services/`): para mexer nos talhões era preciso abrir quatro pastas. Agora ele é organizado por **funcionalidade**, com uma regra de dependência: o `core` **não depende de nenhuma funcionalidade**; as funcionalidades usam o `core` e a navegação de `app/` (rotas nomeadas e abas da casca); e o `app/` junta tudo. A ligação entre as funcionalidades e o `app/` vem das rotas nomeadas (Etapa 3). O próximo passo seria mover os nomes das rotas para o `core`.

```text
lib/
├── main.dart                  Só inicializa: valida o endereço, abre o banco, restaura a sessão
├── app/                       O "esqueleto": PlotterApp, rotas, casca de navegação
├── core/                      O que todas as funcionalidades usam
│   ├── api/                   plotter_api (cliente HTTP + token), endereco_api (regra do HTTPS)
│   ├── dados/                 plotter_crud (SQLite + sincronização), preferencias, database_helper
│   ├── modelos/               talhao, registro, aviso, usuario
│   └── ui/                    tema, feedback, campos, botões e selos reutilizáveis
└── features/
    ├── autenticacao/          login_screen, sessao, cofre_seguro, token_jwt, sair_da_conta
    ├── talhoes/               dashboard, detalhe, cadastro, talhao_card
    ├── registros/             novo_registro, historico, registro_tile
    ├── clima/                 clima_repositorio, previsao_tempo, previsao_tempo_card
    ├── lembretes/             lembretes, notificacoes_locais, notificacoes_screen, aviso_lembretes
    ├── ajustes/               configuracoes, ajuda
    └── relatorios/            relatorios_screen
test/                          Mesma estrutura de lib/, mais test/apoio/ (dublês)
```

O backend seguiu a mesma ideia. Cada funcionalidade tem `rotas.ts` (HTTP), `repositorio.ts` (SQL) e `validacao.ts` (regras de entrada):

```text
backend/src/
├── server.ts       Só sobe o servidor          ├── auth/       login, JWT, senha, middleware
├── app.ts          Monta rotas e middlewares   ├── talhoes/    rotas, repositório, validação
├── config.ts       Lê e valida o .env          ├── registros/  rotas, repositório, validação
├── seguranca.ts    HTTPS e EXIGIR_HTTPS        ├── clima/      serviço OpenWeatherMap e rota
├── db.ts           Conexão (TLS) e tabelas     ├── validacao.ts  ferramentas comuns de validação
└── carga-inicial.ts  Carga de exemplo e usuário de demonstração
```

Os arquivos foram movidos com `git mv`, então o histórico de cada um continua no Git.

### 9.2 Principais melhorias

| Antes | Depois |
|---|---|
| "Sair da conta" copiado em `dashboard_screen` e `configuracoes_screen` | Uma função só: `sairDaConta()` em `features/autenticacao/sair_da_conta.dart` |
| As telas navegavam para o login ao sair | As telas só mudam o estado (`Sessao.sair()`); o `PlotterApp` observa a sessão e navega. Isso funciona também quando a sessão expira em segundo plano |
| `PlotterCrud` cuidava de talhões, registros, sincronização, status **e previsão do tempo** | Previsão do tempo extraída para `ClimaRepositorio` (`features/clima`) |
| `main.dart` subia o app **e** declarava o widget `PlotterApp` | `main.dart` só inicializa; o app fica em `app/plotter_app.dart` |
| Backend lia o `.env` em três arquivos (`server.ts`, `clima.ts`, `seed.ts`) | Um único `config.ts`, que valida tudo e explica o que falta |
| `seed.ts` misturava dados de exemplo e execução pelo terminal | Lógica em `carga-inicial.ts` (testada); `seed.ts` só executa |
| `repositorio.ts` e `validacao.ts` únicos para todos os recursos | Um por funcionalidade, mais as ferramentas comuns em `validacao.ts` |
| Ajustes mostrava "Produtor · Fazenda Modelo" fixo | Mostra o nome e o e-mail de quem entrou |
| Cliente da API devolvia `dynamic` | Devolve `Object?`, com conversões explícitas (modo estrito) |
| Erro de certificado HTTPS ou de rede de baixo nível escapava sem tratamento (o app ficava "conectando…") | Viram `ApiException` com mensagem clara, e qualquer falha inesperada marca o servidor como sem conexão |
| `Sessao.sair()` podia parar no meio se a limpeza falhasse | A limpeza é feita do melhor jeito possível e o app volta ao login mesmo assim |
| Logo depois do login, com os dados ainda chegando, o Dashboard dizia "Nenhum talhão cadastrado" | **Esqueleto de carregamento** (Aulas 10 e 17) no Dashboard e no Histórico: `core/ui/esqueleto_carregando.dart` |
| Confirmações e erros eram só visuais e sonoros (leitor de tela) | **Vibração** leve no sucesso e mais forte no erro (Aula 13), centralizada no `AppFeedback` |

## 10. Instruções para Executar os Testes e as Ferramentas de Qualidade

### 10.1 App (na raiz do projeto)

```bash
flutter pub get
dart format --output=none --set-exit-if-changed lib test tool   # formatação
flutter analyze                                                 # análise estática
flutter test                                                    # 125 testes
flutter test --coverage                                         # gera coverage/lcov.info
dart run tool/verificar_cobertura.dart                          # tabela + mínimo de 70%
```

Relatório HTML da cobertura (opcional, precisa do `lcov`): `genhtml coverage/lcov.info -o coverage/html`.

### 10.2 Backend (pasta `backend/`)

```bash
npm install
npm run lint             # ESLint
npm run typecheck        # TypeScript (código, testes e scripts)
npm test                 # 62 testes
npm run test:cobertura   # testes + cobertura (relatório HTML em backend/coverage/index.html)
npm run verificar        # os três acima de uma vez
```

### 10.3 Executar o app com login

```bash
cd backend
cp .env.example .env
npm run gerar-segredo          # copie o valor para JWT_SECRET no .env
# preencha POSTGRES_PASSWORD (a mesma senha na DATABASE_URL) e SEED_USUARIO_*
docker compose up -d           # PostgreSQL local (porta 5433, só neste computador)
npm run seed                   # talhões de exemplo + usuário de demonstração
npm run dev                    # API em http://localhost:3000
```

```bash
# em outro terminal, na raiz do projeto
flutter run                                                     # emulador Android (10.0.2.2)
adb reverse tcp:3000 tcp:3000                                   # celular por USB:
flutter run --dart-define=API_URL=http://localhost:3000         #   o tráfego vai pelo cabo
```

Entre com o e-mail e a senha definidos em `SEED_USUARIO_EMAIL` e `SEED_USUARIO_SENHA`.

**Testar a API em HTTPS:** `npm run certificado`, depois coloque `TLS_CERT_FILE=certs/dev-cert.pem` e `TLS_KEY_FILE=certs/dev-key.pem` no `.env` e rode `npm run dev`. Confira com `curl --cacert certs/dev-cert.pem https://localhost:3000/health`.

**Build de produção (Aula 18):** só HTTPS, com o código ofuscado:

```bash
flutter build apk --release --obfuscate --split-debug-info=debug-info \
  --dart-define=API_URL=https://api.seu-dominio.com.br
```

A pasta `debug-info/` guarda os símbolos para ler relatórios de erro e está no `.gitignore`. Um `API_URL` com `http://` faz esse build mostrar a tela de endereço inseguro.

### 10.4 Roteiro de teste manual da segurança

1. Abra o app: a tela de login vem **com os campos vazios**.
2. Tente uma senha errada: aparece *"E-mail ou senha incorretos."* e o campo de senha é limpo.
3. Entre com o usuário do `.env`: o Dashboard abre e Ajustes mostra seu nome e e-mail.
4. Feche e abra o app: ele abre **direto no início** (sessão restaurada do cofre).
5. Ajustes → **Sair da conta** → confirme: volta ao login, e "voltar" não reabre o app.
6. Com o app aberto, troque o `JWT_SECRET` no `.env` e reinicie a API. Puxe a lista para atualizar: o app volta ao login com *"Sua sessão expirou."*
7. Com a API parada, tente entrar: aparece *"Sem conexão com o servidor"*.

## 11. Principais Decisões Técnicas

1. **JWT sem estado (stateless)** em vez de sessão no servidor: o servidor não guarda sessões, e o mesmo token funciona em várias instâncias da API. A contrapartida está nas limitações (seção 13).
2. **scrypt do próprio Node** em vez de bcrypt: algoritmo recomendado para senhas, sem dependência nativa para compilar.
3. **`jsonwebtoken` com algoritmo e emissor fixos na verificação:** impede o ataque de trocar o algoritmo para `none`, que tem teste próprio.
4. **Validade de 7 dias:** o app é usado no campo, muitas vezes sem sinal. Pedir login todo dia impediria o acesso à cópia local. Para reduzir, basta mudar `JWT_EXPIRACAO`.
5. **Apagar a cópia local ao sair:** os dados da fazenda não ficam no aparelho de quem saiu.
6. **HTTPS conferido no próprio app:** o cliente HTTP do Dart não consulta o `network_security_config` nem o ATS, então a regra do `EnderecoApi` é a que realmente barra o HTTP nas chamadas do app, igual nas duas plataformas e com testes. As regras do sistema protegem o código nativo e os plugins.
7. **HTTP apenas para loopback em desenvolvimento:** `10.0.2.2` e `localhost` (com `adb reverse`) não passam por rede Wi-Fi. Por isso o endereço por IP da rede (`192.168.x.x`), que a Etapa 5 permitia, deixou de ser aceito em HTTP.
8. **Sessão como estado global observado pelo `PlotterApp`:** qualquer tela pode encerrar a sessão (inclusive uma requisição em segundo plano), e só um lugar decide a navegação.
9. **`mocktail`** para os mocks: mesma ideia do `mockito` da Aula 22, sem precisar de geração de código.
10. **Cobertura contando os arquivos sem teste** (`tool/verificar_cobertura.dart`), para o número não ser inflado.

### Bibliotecas adicionadas

| Onde | Biblioteca | Uso |
|---|---|---|
| App | `flutter_secure_storage` ^11.2.0 | Cofre do token (Keystore/Keychain) |
| App (testes) | `mocktail` ^1.0.5 | Mocks do plugin de notificações e do cofre |
| Backend | `jsonwebtoken` ^9.0.3 | Gerar e conferir os tokens JWT |
| Backend | `helmet` ^8.3.0 | Cabeçalhos de segurança HTTP |
| Backend | `express-rate-limit` ^8.7.5 | Limite de tentativas de login |
| Backend (dev) | `eslint`, `typescript-eslint`, `@eslint/js` | Lint |
| Backend (dev) | `@vitest/coverage-v8` | Cobertura dos testes |
| Backend (dev) | `selfsigned` | Certificado HTTPS de desenvolvimento (`npm run certificado`) |

## 12. Arquivos Criados ou Alterados na Etapa 8

| Arquivo | Situação | Papel |
|---|---|---|
| `lib/` e `test/` (todos) | movidos | Organização por funcionalidade (seção 9), imports por pacote e formatação oficial |
| `lib/features/autenticacao/sessao.dart` | novo | Estado global da sessão |
| `lib/features/autenticacao/cofre_seguro.dart` | novo | Token no Keystore/Keychain |
| `lib/features/autenticacao/token_jwt.dart` | novo | Validade do JWT |
| `lib/features/autenticacao/sair_da_conta.dart` | novo | Ação única de sair |
| `lib/features/autenticacao/login_screen.dart` | alterado | Login real, sem credenciais no código, aviso de sessão expirada |
| `lib/core/api/endereco_api.dart` | novo | Regra do HTTPS |
| `lib/core/api/plotter_api.dart` | alterado | Token no cabeçalho, 401, rota de login, tipos estritos |
| `lib/core/modelos/usuario.dart` | novo | Usuário autenticado |
| `lib/core/dados/plotter_crud.dart` | alterado | Previsão extraída; `limparCopiaLocal` e `chamarServidor` |
| `lib/features/clima/clima_repositorio.dart` | novo | Previsão do tempo com cache |
| `lib/app/plotter_app.dart` | novo | App, escopos globais e reação ao fim da sessão |
| `lib/main.dart` | alterado | Só inicialização |
| `lib/features/relatorios/relatorios_screen.dart` | alterado | Correção do erro de acessibilidade da barra de progresso |
| `lib/core/ui/esqueleto_carregando.dart` | novo | Esqueleto de carregamento (Dashboard e Histórico) |
| `lib/core/ui/app_feedback.dart` | alterado | Vibração de confirmação e de erro |
| `android/app/src/main/res/xml/network_security_config.xml` | novo | HTTP bloqueado (release) |
| `android/app/src/debug/res/xml/network_security_config.xml` | novo | Exceção só para o computador de desenvolvimento |
| `android/app/src/main/res/xml/regras_de_backup.xml` | novo | Dados fora do backup |
| `android/app/src/main/AndroidManifest.xml` | alterado | Sem `usesCleartextTraffic`; `networkSecurityConfig`; `allowBackup="false"` |
| `ios/Runner/Info.plist` | alterado | App Transport Security |
| `analysis_options.yaml` | alterado | Modo estrito e regras extras |
| `tool/verificar_cobertura.dart` | novo | Cobertura com mínimo de 70% |
| `.github/workflows/qualidade.yml` | novo | Esteira de CI |
| `backend/src/auth/` | novo | Login, JWT, senha, middleware, repositório e validação de usuários |
| `backend/src/config.ts` | novo | Configuração validada do `.env` |
| `backend/src/seguranca.ts` | novo | HTTPS e `EXIGIR_HTTPS` |
| `backend/src/carga-inicial.ts` | novo | Carga de exemplo e usuário de demonstração |
| `backend/src/talhoes/`, `registros/`, `clima/` | movidos/divididos | Organização por funcionalidade |
| `backend/src/app.ts`, `db.ts`, `erros.ts`, `server.ts`, `seed.ts`, `validacao.ts` | alterados | `helmet`, rotas protegidas, TLS do banco, tabela `usuarios`, resposta 413 |
| `backend/scripts/gerar-certificado.ts` | novo | Certificado HTTPS de desenvolvimento |
| `backend/eslint.config.js`, `backend/vitest.config.ts`, `backend/tsconfig.check.json` | novos | Lint, cobertura mínima e checagem de tipos dos testes |
| `backend/docker-compose.yml`, `backend/.env.example` | alterados | Senha do banco fora do código; banco acessível só pelo próprio computador, na porta 5433 (a 5432 costuma estar ocupada por outro PostgreSQL, como o do WSL); novas variáveis documentadas |
| `backend/test/auth.test.ts`, `config.test.ts`, `seguranca.test.ts`, `carga-inicial.test.ts`, `apoio.ts` | novos | Testes da etapa |
| `test/features/autenticacao/*`, `test/core/api/endereco_api_test.dart`, `test/features/lembretes/notificacoes_locais_test.dart`, `test/app/telas_test.dart`, `test/app/main_test.dart`, `test/apoio/*` | novos | Testes da etapa |
| `.gitignore` | alterado | Regras presas à raiz: a anterior escondia o `docs/etapa-03.md`. Ignora os slides, `debug-info/` e `.kotlin/` |
| `docs/etapa-03.md` | adicionado | Existia desde a Etapa 3, mas o `.gitignore` o deixava fora do repositório |
| `README.md` | alterado | Etapa 8, execução com login e qualidade |

## 13. Limitações Conhecidas

- **Sair não invalida o token no servidor.** Como o JWT não tem estado, um token copiado antes do logout vale até expirar (no máximo 7 dias). O caminho seria uma lista de tokens revogados ou tokens curtos com *refresh token*.
- **Sem certificate pinning.** O app confia nas autoridades certificadoras do sistema. O *pinning* (Aula 18) exigiria atualizar o app a cada renovação do certificado do servidor.
- **Todos os usuários veem a mesma fazenda.** Não há perfis com permissões diferentes (produtor, gerente, operador), e os usuários são criados pelo `npm run seed`, sem tela de cadastro nem de troca de senha.
- **O limite de tentativas fica na memória do servidor:** zera ao reiniciar a API e não é compartilhado entre várias instâncias.
- **HTTP continua permitido no desenvolvimento** para `localhost` e `10.0.2.2`. Testar no celular por Wi-Fi (IP da rede) exige HTTPS.
- **O Supabase sem `DATABASE_SSL_CA`** usa conexão criptografada, mas sem conferir a identidade do servidor (o servidor avisa ao iniciar).
- **Os prints de `docs/prints/` são da Etapa 7** (antes do login com JWT): mostram a tela de login preenchida e o perfil fixo, que esta etapa substituiu.
- **Primeiro login exige conexão.** Depois dele o app abre sem internet enquanto o token estiver no prazo.
