import { Router } from 'express';

import type { Banco } from '../db.js';
import { HttpError } from '../erros.js';
import { Validador } from '../validacao.js';

// /responsaveis — pessoas que podem ser escolhidas como responsáveis por uma
// aplicação (exige token válido).
//
//   GET  /responsaveis           → todas, em ordem alfabética
//   POST /responsaveis { nome }  → 201 com a pessoa criada
//                                  409 se já existe alguém com esse nome

export interface Responsavel {
  id: number;
  nome: string;
}

const TAMANHO_MAXIMO_NOME = 100;

export async function listarResponsaveis(banco: Banco): Promise<Responsavel[]> {
  const { rows } = await banco.query('SELECT id, nome FROM responsaveis ORDER BY nome');
  return rows as Responsavel[];
}

export async function inserirResponsavel(banco: Banco, nome: string): Promise<Responsavel> {
  // "joão operador" e "João Operador" são a mesma pessoa.
  const { rows: existentes } = await banco.query(
    'SELECT id FROM responsaveis WHERE lower(nome) = lower($1)',
    [nome],
  );
  if (existentes.length) {
    throw new HttpError(409, 'Já existe uma pessoa cadastrada com esse nome.', {
      nome: 'Já existe uma pessoa cadastrada com esse nome.',
    });
  }
  const { rows } = await banco.query(
    'INSERT INTO responsaveis (nome) VALUES ($1) RETURNING id, nome',
    [nome],
  );
  return rows[0] as Responsavel;
}

export function rotasResponsaveis(banco: Banco): Router {
  const rotas = Router();

  rotas.get('/', async (_req, res) => {
    res.json(await listarResponsaveis(banco));
  });

  rotas.post('/', async (req, res) => {
    const v = new Validador(req.body);
    const nome = v.texto('nome', 'o nome da pessoa', {
      obrigatorio: true,
      maximo: TAMANHO_MAXIMO_NOME,
    });
    v.concluir();
    res.status(201).json(await inserirResponsavel(banco, nome));
  });

  return rotas;
}
