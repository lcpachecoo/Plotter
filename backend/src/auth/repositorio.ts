import type { Banco } from '../db.js';

// Acesso à tabela `usuarios`. A senha nunca sai daqui em texto: só o hash
// é gravado e lido (ver senha.ts).

export interface Usuario {
  id: number;
  nome: string;
  email: string;
}

export interface UsuarioComSenha extends Usuario {
  senhaHash: string;
}

type Linha = Record<string, unknown>;

const paraUsuario = (l: Linha): UsuarioComSenha => ({
  id: l.id as number,
  nome: l.nome as string,
  email: l.email as string,
  senhaHash: l.senha_hash as string,
});

// O e-mail é gravado e procurado sempre em letras minúsculas.
export async function buscarUsuarioPorEmail(banco: Banco, email: string): Promise<UsuarioComSenha | null> {
  const { rows } = await banco.query('SELECT * FROM usuarios WHERE email = $1', [email.toLowerCase()]);
  return rows.length ? paraUsuario(rows[0]) : null;
}

export async function inserirUsuario(
  banco: Banco,
  dados: { nome: string; email: string; senhaHash: string },
): Promise<Usuario> {
  const { rows } = await banco.query(
    'INSERT INTO usuarios (nome, email, senha_hash) VALUES ($1, $2, $3) RETURNING *',
    [dados.nome, dados.email.toLowerCase(), dados.senhaHash],
  );
  const { senhaHash: _naoDevolvido, ...usuario } = paraUsuario(rows[0]);
  return usuario;
}
