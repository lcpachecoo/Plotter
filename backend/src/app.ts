import express from 'express';
import helmet from 'helmet';

import { exigirAutenticacao } from './auth/middleware.js';
import { type LimiteDeTentativas, rotasAuth } from './auth/rotas.js';
import type { ConfigToken } from './auth/token.js';
import { rotasClima } from './clima/rotas.js';
import { ServicoClima } from './clima/servico.js';
import type { Banco } from './db.js';
import { rotaDesconhecida, tratarErros } from './erros.js';
import { rotasInsumos } from './insumos/rotas.js';
import { rotasRegistros } from './registros/rotas.js';
import { rotasResponsaveis } from './responsaveis/rotas.js';
import { exigirHttps } from './seguranca.js';
import { rotasTalhoes } from './talhoes/rotas.js';

export interface OpcoesApp {
  // Segredo e validade dos tokens JWT (Etapa 8).
  token: ConfigToken;
  // Serviço de previsão do tempo (Etapa 6). Os testes passam um serviço com
  // um `fetch` falso; sem ele, a rota /clima responde que não está configurada.
  clima?: ServicoClima;
  exigirHttps?: boolean;
  confiarProxy?: boolean;
  limiteLogin?: LimiteDeTentativas;
}

// Monta a aplicação Express. O banco e a configuração são recebidos por
// parâmetro para que os testes usem um Postgres em memória e o servidor use
// o real.
export function criarApp(banco: Banco, opcoes: OpcoesApp) {
  const app = express();

  if (opcoes.confiarProxy) app.set('trust proxy', 1);

  // Cabeçalhos de segurança (HSTS, nosniff, sem X-Powered-By...).
  app.use(helmet());
  if (opcoes.exigirHttps) app.use(exigirHttps);
  app.use(express.json({ limit: '100kb' }));

  // Público: usado para saber se o servidor está acessível.
  app.get('/health', (_req, res) => {
    res.json({ status: 'ok' });
  });

  // Público: login (troca e-mail e senha por um token) e criação de conta.
  app.use('/auth', rotasAuth(banco, opcoes.token, opcoes.limiteLogin));

  // Protegidos: exigem "Authorization: Bearer <token>".
  const autenticado = exigirAutenticacao(opcoes.token);
  app.use('/talhoes', autenticado, rotasTalhoes(banco));
  app.use('/registros', autenticado, rotasRegistros(banco));
  app.use('/insumos', autenticado, rotasInsumos(banco));
  app.use('/responsaveis', autenticado, rotasResponsaveis(banco));
  app.use('/clima', autenticado, rotasClima(opcoes.clima ?? new ServicoClima()));

  app.use(rotaDesconhecida);
  app.use(tratarErros);
  return app;
}
