import http from 'node:http';
import https from 'node:https';

import type { Express, RequestHandler } from 'express';

import { HttpError } from './erros.js';

// Segurança da comunicação entre o aplicativo e a API.

// Em produção (EXIGIR_HTTPS=true) a API recusa qualquer requisição que não
// tenha chegado por HTTPS, para que tokens e dados nunca trafeguem abertos.
// `req.secure` é verdadeiro quando a própria API atende em HTTPS ou, atrás de
// um proxy confiável (CONFIAR_PROXY=true), quando o proxy recebeu em HTTPS.
export const exigirHttps: RequestHandler = (req, _res, next) => {
  if (req.secure) return next();
  next(new HttpError(403, 'A API só aceita conexões HTTPS.'));
};

export interface ArquivosTls {
  cert: string | Buffer;
  key: string | Buffer;
}

// Com certificado e chave, cria um servidor HTTPS (TLS); sem eles, HTTP.
export function criarServidor(app: Express, tls?: ArquivosTls): http.Server | https.Server {
  return tls ? https.createServer({ cert: tls.cert, key: tls.key, minVersion: 'TLSv1.2' }, app) : http.createServer(app);
}
