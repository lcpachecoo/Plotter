import type { RequestHandler } from 'express';

import { HttpError } from '../erros.js';
import { type ConfigToken, verificarToken } from './token.js';

// Protege as rotas de dados: só passa quem envia um JWT válido no cabeçalho
//
//   Authorization: Bearer <token>
//
// O usuário do token fica em `res.locals.usuario` para as rotas usarem.
export function exigirAutenticacao(config: ConfigToken): RequestHandler {
  return (req, res, next) => {
    try {
      const [tipo, token] = (req.headers.authorization ?? '').split(' ');
      if (tipo !== 'Bearer' || !token) {
        throw new HttpError(401, 'Faça login para continuar.');
      }
      res.locals.usuario = verificarToken(token, config.segredo);
    } catch (erro) {
      // Na recusa, o cabeçalho diz ao cliente qual credencial é esperada.
      res.setHeader('WWW-Authenticate', 'Bearer');
      throw erro;
    }
    next();
  };
}
