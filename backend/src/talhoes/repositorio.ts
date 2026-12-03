import type { Banco } from '../db.js';
import type { TalhaoEntrada } from './validacao.js';

// Acesso à tabela `talhoes`. Só os arquivos repositorio.ts contêm SQL: as
// rotas chamam as funções abaixo e recebem objetos já no formato da API
// (camelCase).
//
// Todos os valores vindos do cliente entram como parâmetros ($1, $2...),
// nunca concatenados ao SQL, o que impede injeção de SQL.

export interface Talhao extends TalhaoEntrada {
  id: number;
}

type Linha = Record<string, unknown>;

const paraTalhao = (l: Linha): Talhao => ({
  id: l.id as number,
  nome: l.nome as string,
  cultura: l.cultura as string,
  areaHa: Number(l.area_ha),
  estagio: l.estagio as string,
  pivo: l.pivo as string,
  status: l.status as Talhao['status'],
});

export async function listarTalhoes(banco: Banco): Promise<Talhao[]> {
  const { rows } = await banco.query('SELECT * FROM talhoes ORDER BY id');
  return rows.map(paraTalhao);
}

export async function buscarTalhao(banco: Banco, id: number): Promise<Talhao | null> {
  const { rows } = await banco.query('SELECT * FROM talhoes WHERE id = $1', [id]);
  return rows.length ? paraTalhao(rows[0]) : null;
}

export async function inserirTalhao(banco: Banco, t: TalhaoEntrada): Promise<Talhao> {
  const { rows } = await banco.query(
    `INSERT INTO talhoes (nome, cultura, area_ha, estagio, pivo, status)
     VALUES ($1, $2, $3, $4, $5, $6) RETURNING *`,
    [t.nome, t.cultura, t.areaHa, t.estagio, t.pivo, t.status],
  );
  return paraTalhao(rows[0]);
}

// Devolve `null` se o talhão não existir.
export async function atualizarTalhao(banco: Banco, id: number, t: TalhaoEntrada): Promise<Talhao | null> {
  const { rows } = await banco.query(
    `UPDATE talhoes
        SET nome = $1, cultura = $2, area_ha = $3, estagio = $4, pivo = $5, status = $6
      WHERE id = $7 RETURNING *`,
    [t.nome, t.cultura, t.areaHa, t.estagio, t.pivo, t.status, id],
  );
  return rows.length ? paraTalhao(rows[0]) : null;
}

// Remove o talhão e, pelo ON DELETE CASCADE, os registros dele. Devolve
// quantos registros foram removidos junto, ou `null` se o talhão não existir.
export async function removerTalhao(banco: Banco, id: number): Promise<number | null> {
  const contagem = await banco.query(
    'SELECT COUNT(*)::int AS total FROM registros WHERE talhao_id = $1',
    [id],
  );
  const { rowCount } = await banco.query('DELETE FROM talhoes WHERE id = $1', [id]);
  return rowCount ? (contagem.rows[0].total as number) : null;
}
