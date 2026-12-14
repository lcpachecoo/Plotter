import type { Banco } from '../db.js';
import type { RegistroEntrada } from './validacao.js';

// Acesso à tabela `registros` (aplicações de insumo). Valores do cliente
// sempre entram como parâmetros ($1, $2...), nunca concatenados ao SQL.

export interface Registro extends RegistroEntrada {
  id: number;
}

type Linha = Record<string, unknown>;

const paraRegistro = (l: Linha): Registro => ({
  id: l.id as number,
  talhaoId: l.talhao_id as number,
  insumo: l.insumo as string,
  tipo: l.tipo as Registro['tipo'],
  data: dataIso(l.data),
  quantidade: l.quantidade as string,
  responsavel: l.responsavel as string,
  observacoes: l.observacoes as string,
});

// O driver `pg` devolve DATE como texto (ver db.ts); o banco em memória dos
// testes devolve um Date em UTC. As duas formas viram "aaaa-mm-dd".
function dataIso(valor: unknown): string {
  return valor instanceof Date ? valor.toISOString().slice(0, 10) : String(valor).slice(0, 10);
}

// Os registros pertencem à conta pelo talhão: toda consulta confere que o
// talhão é do usuário logado.
const DA_CONTA = 'talhao_id IN (SELECT id FROM talhoes WHERE usuario_id = $1)';

// Do mais recente para o mais antigo, como o histórico do aplicativo.
export async function listarRegistros(banco: Banco, usuarioId: number, talhaoId?: number): Promise<Registro[]> {
  const { rows } = talhaoId === undefined
    ? await banco.query(`SELECT * FROM registros WHERE ${DA_CONTA} ORDER BY data DESC, id DESC`, [usuarioId])
    : await banco.query(
        `SELECT * FROM registros WHERE ${DA_CONTA} AND talhao_id = $2 ORDER BY data DESC, id DESC`,
        [usuarioId, talhaoId],
      );
  return rows.map(paraRegistro);
}

export async function buscarRegistro(banco: Banco, usuarioId: number, id: number): Promise<Registro | null> {
  const { rows } = await banco.query(`SELECT * FROM registros WHERE ${DA_CONTA} AND id = $2`, [usuarioId, id]);
  return rows.length ? paraRegistro(rows[0]) : null;
}

// Quem chama confere antes que o talhão de `r` é da conta (ver rotas.ts).
export async function inserirRegistro(banco: Banco, r: RegistroEntrada): Promise<Registro> {
  const { rows } = await banco.query(
    `INSERT INTO registros (talhao_id, insumo, tipo, data, quantidade, responsavel, observacoes)
     VALUES ($1, $2, $3, $4, $5, $6, $7) RETURNING *`,
    [r.talhaoId, r.insumo, r.tipo, r.data, r.quantidade, r.responsavel, r.observacoes],
  );
  return paraRegistro(rows[0]);
}

export async function atualizarRegistro(
  banco: Banco,
  usuarioId: number,
  id: number,
  r: RegistroEntrada,
): Promise<Registro | null> {
  const { rows } = await banco.query(
    `UPDATE registros
        SET talhao_id = $2, insumo = $3, tipo = $4, data = $5,
            quantidade = $6, responsavel = $7, observacoes = $8
      WHERE ${DA_CONTA} AND id = $9 RETURNING *`,
    [usuarioId, r.talhaoId, r.insumo, r.tipo, r.data, r.quantidade, r.responsavel, r.observacoes, id],
  );
  return rows.length ? paraRegistro(rows[0]) : null;
}

export async function removerRegistro(banco: Banco, usuarioId: number, id: number): Promise<boolean> {
  const { rowCount } = await banco.query(`DELETE FROM registros WHERE ${DA_CONTA} AND id = $2`, [usuarioId, id]);
  return (rowCount ?? 0) > 0;
}
