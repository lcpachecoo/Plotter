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

// PostgreSQL em memória (pg-mem), com as tabelas criadas: cada teste começa
// com o banco vazio e não depende de servidor nem de Docker.
export async function bancoEmMemoria(): Promise<Banco> {
  const { Pool } = newDb().adapters.createPg();
  const pool = new Pool();
  await criarEsquema(pool);
  return pool;
}

// Cliente HTTP de teste que já envia "Authorization: Bearer <token>" em
// todas as requisições, como o aplicativo depois do login.
export function clienteAutenticado(app: Express) {
  return request.agent(app).set('Authorization', `Bearer ${TOKEN_VALIDO}`);
}
