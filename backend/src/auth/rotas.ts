import { Router } from 'express';
import { rateLimit } from 'express-rate-limit';

import type { Banco } from '../db.js';
import { HttpError } from '../erros.js';
import { buscarUsuarioPorEmail, inserirUsuario, type Usuario } from './repositorio.js';
import { conferirSenha, gerarHashSenha, hashDeSenhaFicticia } from './senha.js';
import { type ConfigToken, gerarToken } from './token.js';
import { validarLogin, validarNovoUsuario } from './validacao.js';

// /auth — login e criação de conta do aplicativo.
//
//   POST /auth/login  { email, senha }
//   200 → { token, expiraEm, usuario: { id, nome, email } }
//   401 → { erro: "E-mail ou senha incorretos." }
//   429 → muitas tentativas erradas seguidas
//
//   POST /auth/cadastro  { nome, email, senha }   (senha com 8+ caracteres)
//   201 → mesma resposta do login: a conta nova já entra
//   400 → campos inválidos
//   409 → já existe uma conta com o e-mail

// Resposta comum do login e do cadastro.
function respostaDeAcesso(usuario: Usuario, config: ConfigToken) {
  const { token, expiraEm } = gerarToken(usuario, config);
  return {
    token,
    expiraEm,
    usuario: { id: usuario.id, nome: usuario.nome, email: usuario.email },
  };
}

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

  // Criação de contas: o mesmo limite, mas contando todas as tentativas,
  // para que ninguém crie contas em massa.
  const limitadorCadastro = rateLimit({
    windowMs: limite.janelaMs,
    limit: limite.maximo,
    standardHeaders: 'draft-8',
    legacyHeaders: false,
    handler: (_req, _res, next) => {
      next(new HttpError(429, 'Muitas contas criadas em pouco tempo. Aguarde alguns minutos e tente novamente.'));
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

    res.json(respostaDeAcesso(usuario, config));
  });

  rotas.post('/cadastro', limitadorCadastro, async (req, res) => {
    const dados = validarNovoUsuario(req.body);
    if (await buscarUsuarioPorEmail(banco, dados.email)) {
      throw new HttpError(409, 'Já existe uma conta com este e-mail.', {
        email: 'Já existe uma conta com este e-mail. Use "Entrar".',
      });
    }
    const usuario = await inserirUsuario(banco, {
      nome: dados.nome,
      email: dados.email,
      senhaHash: await gerarHashSenha(dados.senha),
    });
    // A conta nova já entra direto, sem pedir o login em seguida.
    res.status(201).json(respostaDeAcesso(usuario, config));
  });

  return rotas;
}
