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

// Do mais recente para o mais antigo, como o histórico do aplicativo.
export async function listarRegistros(banco: Banco, talhaoId?: number): Promise<Registro[]> {
  const { rows } = talhaoId === undefined
    ? await banco.query('SELECT * FROM registros ORDER BY data DESC, id DESC')
    : await banco.query(
        'SELECT * FROM registros WHERE talhao_id = $1 ORDER BY data DESC, id DESC',
        [talhaoId],
      );
  return rows.map(paraRegistro);
}

export async function buscarRegistro(banco: Banco, id: number): Promise<Registro | null> {
  const { rows } = await banco.query('SELECT * FROM registros WHERE id = $1', [id]);
  return rows.length ? paraRegistro(rows[0]) : null;
}

export async function inserirRegistro(banco: Banco, r: RegistroEntrada): Promise<Registro> {
  const { rows } = await banco.query(
    `INSERT INTO registros (talhao_id, insumo, tipo, data, quantidade, responsavel, observacoes)
     VALUES ($1, $2, $3, $4, $5, $6, $7) RETURNING *`,
    [r.talhaoId, r.insumo, r.tipo, r.data, r.quantidade, r.responsavel, r.observacoes],
  );
  return paraRegistro(rows[0]);
}

export async function atualizarRegistro(banco: Banco, id: number, r: RegistroEntrada): Promise<Registro | null> {
  const { rows } = await banco.query(
    `UPDATE registros
        SET talhao_id = $1, insumo = $2, tipo = $3, data = $4,
            quantidade = $5, responsavel = $6, observacoes = $7
      WHERE id = $8 RETURNING *`,
    [r.talhaoId, r.insumo, r.tipo, r.data, r.quantidade, r.responsavel, r.observacoes, id],
  );
  return rows.length ? paraRegistro(rows[0]) : null;
}

export async function removerRegistro(banco: Banco, id: number): Promise<boolean> {
  const { rowCount } = await banco.query('DELETE FROM registros WHERE id = $1', [id]);
  return (rowCount ?? 0) > 0;
}
