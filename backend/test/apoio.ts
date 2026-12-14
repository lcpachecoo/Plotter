import { newDb } from 'pg-mem';
import request from 'supertest';

import type { Express } from 'express';

import { gerarToken, type ConfigToken } from '../src/auth/token.js';
import { criarEsquema, type Banco } from '../src/db.js';

// Ferramentas comuns aos testes do backend.

// Segredo usado SÓ nos testes automatizados (o servidor real lê o dele do
// .env). Não protege nada: os tokens gerados com ele só valem aqui.
export const CONFIG_TOKEN: ConfigToken = {
  segredo: 'segredo-usado-somente-nos-testes-automatizados',
  expiracao: '1h',
};

export const TOKEN_VALIDO = gerarToken({ id: 1, nome: 'Usuário de teste' }, CONFIG_TOKEN).token;

// Token de outra conta (id 2), para conferir que cada conta vê só a própria
// fazenda.
export const TOKEN_OUTRA_CONTA = gerarToken({ id: 2, nome: 'Outra conta' }, CONFIG_TOKEN).token;

// PostgreSQL em memória (pg-mem), com as tabelas criadas: cada teste começa
// com o banco vazio e não depende de servidor nem de Docker.
export async function bancoEmMemoria(): Promise<Banco> {
  const { Pool } = newDb().adapters.createPg();
  const pool = new Pool();
  await criarEsquema(pool);
  return pool;
}

// Banco em memória já com as contas dos tokens acima (ids 1 e 2): talhões e
// responsáveis guardam o dono, que precisa existir na tabela `usuarios`.
export async function bancoComUsuariosDeTeste(): Promise<Banco> {
  const banco = await bancoEmMemoria();
  await banco.query(`
    INSERT INTO usuarios (nome, email, senha_hash) VALUES
      ('Usuário de teste', 'teste@fazenda.com', 'hash-nao-usado'),
      ('Outra conta', 'outra@fazenda.com', 'hash-nao-usado');
  `);
  return banco;
}

// Cliente HTTP de teste que já envia "Authorization: Bearer <token>" em
// todas as requisições, como o aplicativo depois do login.
export function clienteAutenticado(app: Express, token = TOKEN_VALIDO) {
  return request.agent(app).set('Authorization', `Bearer ${token}`);
}
