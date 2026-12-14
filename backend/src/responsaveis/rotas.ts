import { Router } from 'express';

import { usuarioLogado } from '../auth/middleware.js';
import type { Banco } from '../db.js';
import { HttpError } from '../erros.js';
import { Validador } from '../validacao.js';

// /responsaveis — pessoas que podem ser escolhidas como responsáveis por uma
// aplicação (exige token válido). Cada conta tem a própria lista.
//
//   GET  /responsaveis           → todas, em ordem alfabética
//   POST /responsaveis { nome }  → 201 com a pessoa criada
//                                  409 se já existe alguém com esse nome

export interface Responsavel {
  id: number;
  nome: string;
}

const TAMANHO_MAXIMO_NOME = 100;

export async function listarResponsaveis(banco: Banco, usuarioId: number): Promise<Responsavel[]> {
  const { rows } = await banco.query(
    'SELECT id, nome FROM responsaveis WHERE usuario_id = $1 ORDER BY nome',
    [usuarioId],
  );
  return rows as Responsavel[];
}

export async function inserirResponsavel(banco: Banco, usuarioId: number, nome: string): Promise<Responsavel> {
  // "joão operador" e "João Operador" são a mesma pessoa.
  const { rows: existentes } = await banco.query(
    'SELECT id FROM responsaveis WHERE usuario_id = $1 AND lower(nome) = lower($2)',
    [usuarioId, nome],
  );
  if (existentes.length) {
    throw new HttpError(409, 'Já existe uma pessoa cadastrada com esse nome.', {
      nome: 'Já existe uma pessoa cadastrada com esse nome.',
    });
  }
  const { rows } = await banco.query(
    'INSERT INTO responsaveis (usuario_id, nome) VALUES ($1, $2) RETURNING id, nome',
    [usuarioId, nome],
  );
  return rows[0] as Responsavel;
}

export function rotasResponsaveis(banco: Banco): Router {
  const rotas = Router();

  rotas.get('/', async (_req, res) => {
    res.json(await listarResponsaveis(banco, usuarioLogado(res)));
  });

  rotas.post('/', async (req, res) => {
    const v = new Validador(req.body);
    const nome = v.texto('nome', 'o nome da pessoa', {
      obrigatorio: true,
      maximo: TAMANHO_MAXIMO_NOME,
    });
    v.concluir();
    res.status(201).json(await inserirResponsavel(banco, usuarioLogado(res), nome));
  });

  return rotas;
}
