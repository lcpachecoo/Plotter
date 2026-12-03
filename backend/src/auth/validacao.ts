import { Validador } from '../validacao.js';

// Regras de entrada do login (POST /auth/login) e do usuário criado pela
// carga de exemplo.

export interface LoginEntrada {
  email: string;
  senha: string;
}

export interface UsuarioEntrada extends LoginEntrada {
  nome: string;
}

// Tamanho mínimo exigido ao CRIAR uma senha. No login não há mínimo: a senha
// informada só é comparada com a gravada.
export const SENHA_MINIMA = 8;

export function validarLogin(corpo: unknown): LoginEntrada {
  const v = new Validador(corpo);
  const login = {
    email: v.email('email', 'o e-mail'),
    senha: v.senha('senha', 'a senha'),
  };
  v.concluir();
  return login;
}

export function validarNovoUsuario(corpo: unknown): UsuarioEntrada {
  const v = new Validador(corpo);
  const usuario = {
    nome: v.texto('nome', 'o nome', { obrigatorio: true }),
    email: v.email('email', 'o e-mail'),
    senha: v.senha('senha', 'a senha', { minimo: SENHA_MINIMA }),
  };
  v.concluir();
  return usuario;
}
