import jwt from 'jsonwebtoken';

import { HttpError } from '../erros.js';

// Tokens JWT (JSON Web Token) da sessão do aplicativo.
//
// O token é assinado com HMAC-SHA256 usando o segredo JWT_SECRET, que só
// existe no .env do servidor. Quem tiver o token consegue LER o conteúdo
// (ele é só codificado em Base64), mas não consegue ALTERÁ-LO sem invalidar a
// assinatura. Por isso o conteúdo leva apenas o id e o nome do usuário,
// nunca senha, e-mail ou outro dado sensível.

export interface ConfigToken {
  segredo: string;
  // Duração no formato do pacote `ms`: "8h", "7d"...
  expiracao: string;
}

export interface UsuarioDoToken {
  id: number;
  nome: string;
}

const EMISSOR = 'plotter-api';
// O algoritmo é fixado também na verificação: um token com "alg: none" ou
// assinado de outro jeito é recusado.
const ALGORITMO = 'HS256';

export function gerarToken(
  usuario: UsuarioDoToken,
  config: ConfigToken,
): { token: string; expiraEm: string } {
  const token = jwt.sign({ nome: usuario.nome }, config.segredo, {
    algorithm: ALGORITMO,
    subject: String(usuario.id),
    issuer: EMISSOR,
    expiresIn: config.expiracao as jwt.SignOptions['expiresIn'],
  });
  const { exp } = jwt.decode(token) as jwt.JwtPayload;
  return { token, expiraEm: new Date(exp! * 1000).toISOString() };
}

// Confere assinatura, emissor e validade. Qualquer problema vira 401 com uma
// mensagem que o aplicativo mostra ao usuário.
export function verificarToken(token: string, segredo: string): UsuarioDoToken {
  let conteudo: jwt.JwtPayload;
  try {
    conteudo = jwt.verify(token, segredo, {
      algorithms: [ALGORITMO],
      issuer: EMISSOR,
    }) as jwt.JwtPayload;
  } catch (erro) {
    if (erro instanceof jwt.TokenExpiredError) {
      throw new HttpError(401, 'Sua sessão expirou. Entre novamente.');
    }
    throw new HttpError(401, 'Sessão inválida. Entre novamente.');
  }

  const id = Number(conteudo.sub);
  if (!Number.isInteger(id) || id <= 0 || typeof conteudo.nome !== 'string') {
    throw new HttpError(401, 'Sessão inválida. Entre novamente.');
  }
  return { id, nome: conteudo.nome };
}
