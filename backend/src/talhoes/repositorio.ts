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

// Toda função recebe o id do usuário logado: cada conta só lê e altera os
// talhões da própria fazenda. Talhão de outra conta é tratado como
// inexistente (404), sem revelar que ele existe.

export async function listarTalhoes(banco: Banco, usuarioId: number): Promise<Talhao[]> {
  const { rows } = await banco.query('SELECT * FROM talhoes WHERE usuario_id = $1 ORDER BY id', [usuarioId]);
  return rows.map(paraTalhao);
}

export async function buscarTalhao(banco: Banco, usuarioId: number, id: number): Promise<Talhao | null> {
  const { rows } = await banco.query('SELECT * FROM talhoes WHERE id = $1 AND usuario_id = $2', [id, usuarioId]);
  return rows.length ? paraTalhao(rows[0]) : null;
}

export async function inserirTalhao(banco: Banco, usuarioId: number, t: TalhaoEntrada): Promise<Talhao> {
  const { rows } = await banco.query(
    `INSERT INTO talhoes (usuario_id, nome, cultura, area_ha, estagio, pivo, status)
     VALUES ($1, $2, $3, $4, $5, $6, $7) RETURNING *`,
    [usuarioId, t.nome, t.cultura, t.areaHa, t.estagio, t.pivo, t.status],
  );
  return paraTalhao(rows[0]);
}

// Devolve `null` se o talhão não existir (ou for de outra conta).
export async function atualizarTalhao(
  banco: Banco,
  usuarioId: number,
  id: number,
  t: TalhaoEntrada,
): Promise<Talhao | null> {
  const { rows } = await banco.query(
    `UPDATE talhoes
        SET nome = $1, cultura = $2, area_ha = $3, estagio = $4, pivo = $5, status = $6
      WHERE id = $7 AND usuario_id = $8 RETURNING *`,
    [t.nome, t.cultura, t.areaHa, t.estagio, t.pivo, t.status, id, usuarioId],
  );
  return rows.length ? paraTalhao(rows[0]) : null;
}

// Remove o talhão e, pelo ON DELETE CASCADE, os registros dele. Devolve
// quantos registros foram removidos junto, ou `null` se o talhão não existir.
export async function removerTalhao(banco: Banco, usuarioId: number, id: number): Promise<number | null> {
  if (!(await buscarTalhao(banco, usuarioId, id))) return null;
  const contagem = await banco.query(
    'SELECT COUNT(*)::int AS total FROM registros WHERE talhao_id = $1',
    [id],
  );
  const { rowCount } = await banco.query('DELETE FROM talhoes WHERE id = $1 AND usuario_id = $2', [id, usuarioId]);
  return rowCount ? (contagem.rows[0].total as number) : null;
}
