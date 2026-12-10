# Evidências de Funcionamento — Plotter

Este documento reúne as evidências de que o aplicativo funciona: prints do app em um celular real e o resultado das verificações automatizadas.

## 1. Prints do aplicativo

Os prints foram feitos em **23/11/2026**, em um celular Android real, com a versão da **Etapa 7**. A lista completa, com a explicação de cada imagem e de como foram capturadas, está em [`prints/README.md`](prints/README.md).

| Assunto | Prints |
|---|---|
| Login e Dashboard | `01-login.png`, `02-dashboard.png` |
| Talhão: detalhe, registros e cadastro | `03`, `04`, `18` |
| Novo registro (aplicação agendada) | `05-novo-registro.png`, `06-registro-salvo.png` |
| Histórico, Relatórios, Ajustes e Ajuda | `07`, `08`, `09`, `10`, `19` |
| Estado global e lembretes (Etapa 7) | `11` a `17` |
| Tratamento de falhas (sem conexão, notificações bloqueadas) | `20`, `21`, `22` |

**Observação:** os prints são anteriores ao login com JWT da Etapa 8. Por isso a tela de login aparece preenchida, o que hoje não acontece mais.

## 2. Verificações automatizadas

Resultado da execução em **10/12/2026**, na versão da Etapa 8:

| Verificação | Comando | Resultado |
|---|---|---|
| Análise estática do app | `flutter analyze` | Nenhum problema encontrado |
| Testes do app | `flutter test --coverage` | 125 testes, todos passaram |
| Cobertura do app | `dart run tool/verificar_cobertura.dart` | 91,9% das linhas (mínimo exigido: 70%) |
| Backend: lint, tipos e testes | `cd backend && npm run verificar` | Tudo passou, 97,3% das linhas cobertas |

As mesmas verificações rodam no GitHub Actions a cada envio (`.github/workflows/`). Os detalhes de cada teste estão em [`etapa-08.md`](etapa-08.md).

## 3. Como reproduzir

1. Siga as **Instruções para Execução** do [`README.md`](../README.md) para subir o backend e o app.
2. Use os roteiros de teste manual de cada etapa: navegação ([`etapa-03.md`](etapa-03.md)), persistência ([`etapa-04.md`](etapa-04.md)), fluxo com o backend ([`etapa-05.md`](etapa-05.md)), previsão do tempo ([`etapa-06.md`](etapa-06.md)), lembretes ([`etapa-07.md`](etapa-07.md)) e segurança ([`etapa-08.md`](etapa-08.md)).
3. Rode os comandos da tabela da seção 2 para repetir as verificações automatizadas.
