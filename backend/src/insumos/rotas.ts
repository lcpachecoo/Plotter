import { Router } from 'express';

import type { Banco } from '../db.js';
import { HttpError } from '../erros.js';
import { TIPOS_INSUMO, type TipoInsumo } from '../registros/validacao.js';

// /insumos — catálogo de insumos (exige token válido). Somente leitura: o
// catálogo é gravado pelo servidor ao iniciar (ver db.ts e catalogo.ts).
//
//   GET /insumos                     → todos, em ordem alfabética
//   GET /insumos?tipo=fungicida      → só os de um tipo
//   GET /insumos?busca=azox          → nome contendo o texto (sem distinguir
//                                      maiúsculas de minúsculas)

export interface Insumo {
  id: number;
  nome: string;
  tipo: TipoInsumo;
}

export async function listarInsumos(
  banco: Banco,
  filtro: { tipo?: TipoInsumo; busca?: string } = {},
): Promise<Insumo[]> {
  const condicoes: string[] = [];
  const valores: string[] = [];
  if (filtro.tipo) {
    valores.push(filtro.tipo);
    condicoes.push(`tipo = $${valores.length}`);
  }
  if (filtro.busca) {
    valores.push(`%${filtro.busca}%`);
    condicoes.push(`nome ILIKE $${valores.length}`);
  }
  const where = condicoes.length ? `WHERE ${condicoes.join(' AND ')}` : '';
  const { rows } = await banco.query(
    `SELECT id, nome, tipo FROM insumos ${where} ORDER BY nome, tipo`,
    valores,
  );
  return rows as Insumo[];
}

export function rotasInsumos(banco: Banco): Router {
  const rotas = Router();

  rotas.get('/', async (req, res) => {
    const { tipo, busca } = req.query;
    if (tipo !== undefined && !TIPOS_INSUMO.includes(tipo as TipoInsumo)) {
      throw new HttpError(400, `Tipo de insumo inválido. Use: ${TIPOS_INSUMO.join(', ')}.`);
    }
    res.json(
      await listarInsumos(banco, {
        tipo: tipo as TipoInsumo | undefined,
        busca: typeof busca === 'string' ? busca.trim() : undefined,
      }),
    );
  });

  return rotas;
}
