# Arquitetura — Plotter

Este documento resume como o Plotter está organizado. Os detalhes de cada parte estão na documentação da etapa em que ela foi criada.

## 1. Visão geral

O Plotter tem três partes:

```text
┌──────────────────────┐   HTTPS + JSON (REST)   ┌──────────────────────┐   HTTPS   ┌────────────────┐
│  App Flutter         │ ──────────────────────► │  Backend (API REST)  │ ────────► │ OpenWeatherMap │
│  (celular / tablet)  │ ◄────────────────────── │  Node.js + Express   │ ◄──────── │ (previsão)     │
│                      │      token JWT          │  + TypeScript        │           └────────────────┘
│  SQLite (cópia local)│                         │  PostgreSQL          │
└──────────────────────┘                         └──────────────────────┘
```

- **App (Flutter):** telas, navegação, cópia local dos dados (SQLite), preferências, lembretes e o token de login.
- **Backend (Node.js + Express + TypeScript):** login, regras de validação e gravação no PostgreSQL. É o "dono" dos dados.
- **Serviço externo (OpenWeatherMap):** previsão do tempo. Só o backend fala com ele, então a chave do serviço nunca vai para o app.

## 2. Camadas do app

O app segue três camadas simples, de cima para baixo:

| Camada | O que faz | Onde fica |
|---|---|---|
| **Telas (UI)** | Mostram os dados e recebem as ações do usuário. Não fazem SQL nem chamadas HTTP | `lib/features/*/..._screen.dart` e componentes em `lib/core/ui/` |
| **Estado / lógica** | Guardam o estado que várias telas usam e avisam as telas quando ele muda (`ChangeNotifier`) | `PlotterCrud`, `Sessao`, `Preferencias`, `Lembretes` |
| **Dados** | Falam com o servidor (`http`), com o banco do aparelho (`sqflite`) e com o cofre seguro | `lib/core/api/`, `lib/core/dados/`, `lib/features/autenticacao/cofre_seguro.dart` |

Exemplo do caminho de uma ação (salvar um registro):

1. A tela `novo_registro_screen.dart` valida o formulário e chama `PlotterCrud.inserirRegistro(...)`.
2. O `PlotterCrud` envia o registro para a API (`PlotterApi`) e espera a resposta do servidor.
3. Com a resposta, grava a cópia no SQLite (`DatabaseHelper`) e chama `notifyListeners()`.
4. Todas as telas que usam esses dados (Dashboard, Histórico, Detalhe) se redesenham sozinhas.

## 3. Estado global

O estado compartilhado usa o que o próprio Flutter oferece: `ChangeNotifier` + `InheritedNotifier`. Os objetos são criados no `main.dart` e colocados acima do `MaterialApp`, assim qualquer tela consegue acessá-los.

| Objeto | O que guarda |
|---|---|
| `Sessao` | Usuário logado e token JWT (login e criação de conta) |
| `PlotterCrud` | Talhões, registros, avisos, catálogo de insumos e pessoas responsáveis |
| `Preferencias` | Escolhas da tela de Ajustes |
| `Lembretes` | Situação dos lembretes no aparelho |

Não usei bibliotecas como Provider ou Bloc porque o projeto é pequeno e o mecanismo nativo resolve. Assim também há menos dependências para manter.

## 4. Organização das pastas

O código é organizado **por funcionalidade** (desde a Etapa 8):

```text
lib/
├── main.dart        inicialização
├── app/             PlotterApp, rotas e casca de navegação
├── core/            o que todas as funcionalidades usam (API, banco, modelos, componentes visuais)
└── features/        uma pasta por funcionalidade: autenticacao, talhoes, registros,
                     clima, lembretes, ajustes, relatorios
test/                testes do app, na mesma estrutura de lib/
backend/src/         auth, talhoes, registros, clima + configuração e segurança
backend/test/        testes da API
```

**Por que `lib/` e `test/` em vez de `src/` e `tests/`:** a estrutura sugerida nas regras da disciplina usa `src/` e `tests/`, mas no Flutter o código do app precisa ficar em `lib/` e os testes em `test/`. São os nomes que as ferramentas (`flutter run`, `flutter test`, importações `package:plotter/...`) procuram. Mudar quebraria o projeto, então mantive o padrão do Flutter. No backend, o código fica em `src/`.

## 5. Principais decisões técnicas

| Decisão | Motivo |
|---|---|
| Flutter no app | Um único código para Android e iOS, e componentes prontos de Material Design |
| SQLite como cópia local | Permite consultar os dados sem internet no campo (Etapa 4) |
| Backend próprio com PostgreSQL | Os dados ficam centralizados e podem ser usados em mais de um aparelho (Etapa 5) |
| Previsão do tempo consultada pelo backend | A chave do OpenWeatherMap não fica no app, e o servidor guarda as respostas por 30 min (Etapa 6) |
| `ChangeNotifier` para o estado global | Mecanismo nativo do Flutter, suficiente para o tamanho do projeto (Etapa 7) |
| Notificações locais | Lembram o produtor no dia da aplicação mesmo sem internet (Etapa 7) |
| JWT + `flutter_secure_storage` + HTTPS | Login real, token guardado no cofre do sistema e comunicação criptografada (Etapa 8) |
| Catálogo de insumos e responsáveis no banco | As opções ficam no servidor (tabelas `insumos` e `responsaveis`) e o app guarda uma cópia no SQLite, para sugerir enquanto o usuário digita mesmo sem internet |
| Criação de conta pelo app | Cada pessoa cria o próprio acesso; a senha é validada no app e no servidor (mínimo de 8 caracteres) |

## 6. Onde encontrar mais detalhes

- Proposta e telas planejadas: [`proposta.md`](proposta.md)
- Interface e navegação: [`etapa-02.md`](etapa-02.md) e [`etapa-03.md`](etapa-03.md)
- Banco local: [`etapa-04.md`](etapa-04.md)
- Backend e endpoints: [`etapa-05.md`](etapa-05.md)
- Serviço externo: [`etapa-06.md`](etapa-06.md)
- Estado global e notificações: [`etapa-07.md`](etapa-07.md)
- Segurança, testes e qualidade: [`etapa-08.md`](etapa-08.md)
