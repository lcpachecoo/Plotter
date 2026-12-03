# Prints do Funcionamento — Plotter

Capturas do aplicativo em execução real, feitas em **23/11/2026** com a versão da **Etapa 7**.

| Item | Como foi feito |
|---|---|
| Aparelho | Celular Android 17 (Samsung), conectado por depuração USB |
| App | Build de depuração (`flutter build apk --debug --dart-define=API_URL=http://localhost:3000`); a API foi exposta ao celular com `adb reverse tcp:3000 tcp:3000` |
| Backend | API local (`npm run dev`) com PostgreSQL no Docker e a carga de exemplo (`npm run seed`) |
| Previsão do tempo | Sem chave do OpenWeatherMap no `backend/.env`, por isso o cartão de previsão mostra o estado de erro *"ainda não foi configurada no servidor"* (Etapa 6) |
| Edição | A barra de status do celular foi recortada e as imagens foram reduzidas para 540 px de largura |

A ordem dos arquivos segue o uso do app: entrar, consultar, lançar uma aplicação, ativar os lembretes e, por fim, as situações de falha.

## 1. Fluxo principal

| Print | O que mostra |
|---|---|
| <img src="01-login.png" width="200"> | **01 — Login.** Campos validados, mostrar/ocultar senha e o botão **Entrar**. |
| <img src="02-dashboard.png" width="200"> | **02 — Dashboard.** Painel "em dia / pendentes" com filtro, lista de talhões e botão flutuante **Novo talhão**. O sino mostra **3 avisos não lidos** (estado global da Etapa 7). |
| <img src="03-detalhe-talhao.png" width="200"> | **03 — Detalhe do talhão.** Cultura, área, estágio, última e próxima aplicação e o cartão **Condições para aplicação** (previsão do tempo, aqui no estado de erro por falta de chave). |
| <img src="04-detalhe-talhao-registros.png" width="200"> | **04 — Registros do talhão.** Ações **Novo registro** e **Editar talhão**, histórico do talhão e **Excluir talhão**. |
| <img src="05-novo-registro.png" width="200"> | **05 — Novo registro.** Formulário preenchido com uma **data futura** (25/11/2026), que vira uma aplicação agendada. |
| <img src="06-registro-salvo.png" width="200"> | **06 — Registro salvo.** O registro aparece como *"Agendada para 25/11/2026"*, com a confirmação na parte de baixo. A gravação passou pela API e chegou ao PostgreSQL. |
| <img src="07-historico-realizadas.png" width="200"> | **07 — Histórico, aba Realizadas.** Aplicações já feitas, da mais recente para a mais antiga. |
| <img src="08-historico-agendadas.png" width="200"> | **08 — Histórico, aba Agendadas.** A aplicação lançada no print 05. |
| <img src="09-relatorios.png" width="200"> | **09 — Relatórios.** Indicadores consolidados: área total, talhões e situação. |
| <img src="10-ajustes.png" width="200"> | **10 — Ajustes.** Status real da conexão (*"Conectado ao servidor"*), **Sincronizar agora**, conta e atalhos. |
| <img src="18-cadastro-talhao.png" width="200"> | **18 — Cadastro de talhão.** Campos obrigatórios marcados e situação inicial. |
| <img src="19-ajuda.png" width="200"> | **19 — Ajuda.** Explicação de cada recurso, incluindo o item novo **Lembretes de aplicações**. |

## 2. Etapa 7 — Estado global e lembretes (notificações do aparelho)

| Print | O que mostra |
|---|---|
| <img src="11-ajustes-preferencias.png" width="200"> | **11 — Preferências (antes).** *Lembretes de aplicações* desligado: *"Aviso no aparelho às 7h do dia de cada aplicação agendada"*. |
| <img src="12-notificacoes.png" width="200"> | **12 — Notificações.** Faixa convidando a **Ativar lembretes** e os **3 avisos não lidos** (ponto verde). |
| <img src="13-permissao-notificacoes.png" width="200"> | **13 — Pedido de permissão do Android** (`POST_NOTIFICATIONS`), feito só no momento em que o usuário ativa os lembretes. O diálogo está em inglês porque o celular usa o sistema em inglês. |
| <img src="14-lembretes-ativados.png" width="200"> | **14 — Lembretes ativados.** Confirmação *"1 aplicação agendada vai gerar um aviso às 7h do dia"*, e a faixa some. O alarme criado no Android está em [`alarme-agendado.txt`](alarme-agendado.txt): **25/11/2026 07:00**, entregue pelo `ScheduledNotificationReceiver` do plugin. |
| <img src="15-ajustes-lembretes-ativos.png" width="200"> | **15 — Preferências (depois).** Interruptor ligado: *"Ativos · 1 lembrete agendado para as 7h"*. A escolha fica gravada no aparelho. |
| <img src="16-notificacoes-lidas.png" width="200"> | **16 — Marcar todas como lidas.** *"Nenhuma notificação não lida"*. |
| <img src="17-dashboard-sino-lido.png" width="200"> | **17 — Estado global.** De volta ao Dashboard, o sino **já não mostra número**: a leitura feita em outra tela vale aqui também. |

## 3. Tratamento de falhas

| Print | O que mostra |
|---|---|
| <img src="20-sem-conexao.png" width="200"> | **20 — Sem conexão com o servidor** (túnel USB da API desligado e "puxar para atualizar"). O app mantém os dados salvos no aparelho, avisa que salvar exige conexão e oferece **Tentar de novo**. Ao religar e tocar no botão, a faixa some. |
| <img src="21-lembretes-bloqueados.png" width="200"> | **21 — Notificações bloqueadas no aparelho** (permissão retirada com `adb shell pm revoke … POST_NOTIFICATIONS`). Ajustes mostra *"Bloqueados…"* e o atalho **Permitir notificações**, e os lembretes são cancelados. |
| <img src="22-notificacoes-bloqueadas.png" width="200"> | **22 — Mesma situação na tela de Notificações.** Faixa laranja com **Abrir configurações**. Ao devolver a permissão e voltar ao app, os lembretes reaparecem **sozinhos**: o alarme de 25/11 às 7h foi reagendado sem nenhum toque. |
