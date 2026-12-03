import { Router } from 'express';
import { rateLimit } from 'express-rate-limit';

import type { Banco } from '../db.js';
import { HttpError } from '../erros.js';
import { buscarUsuarioPorEmail } from './repositorio.js';
import { conferirSenha, hashDeSenhaFicticia } from './senha.js';
import { type ConfigToken, gerarToken } from './token.js';
import { validarLogin } from './validacao.js';

// /auth — login do aplicativo.
//
//   POST /auth/login  { email, senha }
//   200 → { token, expiraEm, usuario: { id, nome, email } }
//   401 → { erro: "E-mail ou senha incorretos." }
//   429 → muitas tentativas erradas seguidas

export interface LimiteDeTentativas {
  janelaMs: number;
  maximo: number;
}

// Até 10 tentativas ERRADAS a cada 15 minutos por endereço IP: dificulta
// descobrir uma senha testando várias (força bruta).
export const LIMITE_PADRAO: LimiteDeTentativas = { janelaMs: 15 * 60 * 1000, maximo: 10 };

export function rotasAuth(
  banco: Banco,
  config: ConfigToken,
  limite: LimiteDeTentativas = LIMITE_PADRAO,
): Router {
  const rotas = Router();

  const limitador = rateLimit({
    windowMs: limite.janelaMs,
    limit: limite.maximo,
    skipSuccessfulRequests: true,
    standardHeaders: 'draft-8',
    legacyHeaders: false,
    handler: (_req, _res, next) => {
      next(new HttpError(429, 'Muitas tentativas de login. Aguarde alguns minutos e tente novamente.'));
    },
  });

  rotas.post('/login', limitador, async (req, res) => {
    const { email, senha } = validarLogin(req.body);
    const usuario = await buscarUsuarioPorEmail(banco, email);

    // A senha é conferida mesmo se o e-mail não existir, e a mensagem é a
    // mesma nos dois casos: quem tenta não descobre quais e-mails existem.
    const senhaConfere = await conferirSenha(senha, usuario?.senhaHash ?? (await hashDeSenhaFicticia()));
    if (!usuario || !senhaConfere) {
      throw new HttpError(401, 'E-mail ou senha incorretos.');
    }

    const { token, expiraEm } = gerarToken(usuario, config);
    res.json({
      token,
      expiraEm,
      usuario: { id: usuario.id, nome: usuario.nome, email: usuario.email },
    });
  });

  return rotas;
}
