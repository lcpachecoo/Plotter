import { inserirUsuario, buscarUsuarioPorEmail } from './auth/repositorio.js';
import { gerarHashSenha } from './auth/senha.js';
import { type UsuarioEntrada, validarNovoUsuario } from './auth/validacao.js';
import { ErroDeConfiguracao } from './config.js';
import type { Banco } from './db.js';
import { HttpError } from './erros.js';
import { inserirRegistro } from './registros/repositorio.js';
import type { RegistroEntrada } from './registros/validacao.js';
import { inserirTalhao, listarTalhoes } from './talhoes/repositorio.js';
import type { TalhaoEntrada } from './talhoes/validacao.js';

// Carga de exemplo (`npm run seed`): os mesmos talhões e registros que o
// aplicativo gravava no SQLite na Etapa 4 (lib/core/dados/mock_data.dart),
// para que a demonstração não comece vazia, e o usuário de demonstração
// (Etapa 8), cujos dados vêm do .env e não do código. Cada conta tem a
// própria fazenda: a carga de exemplo vai só para o usuário de demonstração;
// contas criadas pelo aplicativo começam vazias.

const TALHOES: TalhaoEntrada[] = [
  { nome: 'Talhão 01 - Pivô Norte', cultura: 'Soja', areaHa: 42.5, estagio: 'Floração (R2)', pivo: 'Pivô Norte', status: 'pendente' },
  { nome: 'Talhão 02 - Baixada', cultura: 'Milho', areaHa: 30.0, estagio: 'Vegetativo (V8)', pivo: '', status: 'feito' },
  { nome: 'Talhão 03 - Pivô Sul', cultura: 'Soja', areaHa: 55.2, estagio: 'Enchimento de grãos (R5)', pivo: 'Pivô Sul', status: 'agendado' },
  { nome: 'Talhão 04 - Fundo de Vale', cultura: 'Algodão', areaHa: 21.8, estagio: 'Formação de capulho', pivo: '', status: 'pendente' },
];

// [posição do talhão, insumo, tipo, dias a partir de hoje, quantidade, responsável]
const REGISTROS: [number, string, RegistroEntrada['tipo'], number, string, string][] = [
  [1, 'Ureia 45%', 'fertilizante', -3, '180000 mL/ha', 'João Operador'],
  [2, 'Inseticida Lambda', 'inseticida', -9, '300 mL/ha', 'Maria Gerente'],
  [0, 'Fungicida Triazol', 'fungicida', -11, '500 mL/ha', 'João Operador'],
  [3, 'Regulador Mepiquat', 'regulador', -17, '600 mL/ha', 'Maria Gerente'],
  [0, 'Inseticida', 'inseticida', 2, '400 mL/ha', ''],
  [1, 'Herbicida', 'herbicida', 10, '2000 mL/ha', ''],
  [2, 'Fungicida', 'fungicida', 4, '500 mL/ha', ''],
  [3, 'Desfolhante', 'outro', 15, '1500 mL/ha', ''],
];

export function diaRelativo(hoje: Date, deslocamento: number): string {
  const data = new Date(hoje);
  data.setDate(data.getDate() + deslocamento);
  const mes = String(data.getMonth() + 1).padStart(2, '0');
  const dia = String(data.getDate()).padStart(2, '0');
  return `${data.getFullYear()}-${mes}-${dia}`;
}

// Grava os talhões e registros de exemplo na fazenda do usuário indicado.
// Só age se essa conta ainda não tem talhões; devolve `null` quando já tinha.
export async function inserirCargaDeExemplo(
  banco: Banco,
  usuarioId: number,
  hoje = new Date(),
): Promise<{ talhoes: number; registros: number } | null> {
  if ((await listarTalhoes(banco, usuarioId)).length > 0) return null;

  const ids: number[] = [];
  for (const talhao of TALHOES) ids.push((await inserirTalhao(banco, usuarioId, talhao)).id);
  for (const [pos, insumo, tipo, dias, quantidade, responsavel] of REGISTROS) {
    await inserirRegistro(banco, {
      talhaoId: ids[pos], insumo, tipo, data: diaRelativo(hoje, dias), quantidade, responsavel, observacoes: '',
    });
  }
  // Quem aparece como responsável nos registros vira uma pessoa cadastrada.
  for (const nome of new Set(REGISTROS.map(([, , , , , responsavel]) => responsavel).filter(Boolean))) {
    await banco.query(
      'INSERT INTO responsaveis (usuario_id, nome) VALUES ($1, $2) ON CONFLICT DO NOTHING',
      [usuarioId, nome],
    );
  }
  return { talhoes: TALHOES.length, registros: REGISTROS.length };
}

// Até as contas terem fazendas separadas, todos os talhões eram de todos.
// Esses dados antigos (sem dono) passam para o usuário de demonstração.
// Devolve quantos talhões foram transferidos.
export async function adotarDadosSemDono(banco: Banco, usuarioId: number): Promise<number> {
  const { rowCount } = await banco.query('UPDATE talhoes SET usuario_id = $1 WHERE usuario_id IS NULL', [usuarioId]);
  // Nome que a conta já tem não é duplicado: o antigo sem dono é descartado.
  await banco.query(
    `DELETE FROM responsaveis
      WHERE usuario_id IS NULL
        AND lower(nome) IN (SELECT lower(nome) FROM responsaveis WHERE usuario_id = $1)`,
    [usuarioId],
  );
  await banco.query('UPDATE responsaveis SET usuario_id = $1 WHERE usuario_id IS NULL', [usuarioId]);
  return rowCount ?? 0;
}

// Usuário de demonstração definido no .env (SEED_USUARIO_NOME,
// SEED_USUARIO_EMAIL e SEED_USUARIO_SENHA). Devolve `undefined` se nenhuma
// das três variáveis foi preenchida.
export function usuarioDoAmbiente(
  env: Record<string, string | undefined> = process.env,
): UsuarioEntrada | undefined {
  const corpo = { nome: env.SEED_USUARIO_NOME, email: env.SEED_USUARIO_EMAIL, senha: env.SEED_USUARIO_SENHA };
  if (Object.values(corpo).every((valor) => !valor)) return undefined;
  try {
    return validarNovoUsuario(corpo);
  } catch (erro) {
    if (!(erro instanceof HttpError)) throw erro;
    const campos = erro.campos ?? {};
    const variavel: Record<string, string> = { nome: 'SEED_USUARIO_NOME', email: 'SEED_USUARIO_EMAIL', senha: 'SEED_USUARIO_SENHA' };
    throw new ErroDeConfiguracao(Object.entries(campos).map(([campo, motivo]) => `${variavel[campo]}: ${motivo}`));
  }
}

// Cria o usuário se o e-mail ainda não estiver cadastrado. A senha é
// gravada só como hash. Devolve também o id, dono da carga de exemplo.
export async function garantirUsuario(
  banco: Banco,
  dados: UsuarioEntrada,
): Promise<{ situacao: 'criado' | 'existente'; id: number }> {
  const existente = await buscarUsuarioPorEmail(banco, dados.email);
  if (existente) return { situacao: 'existente', id: existente.id };
  const criado = await inserirUsuario(banco, {
    nome: dados.nome, email: dados.email, senhaHash: await gerarHashSenha(dados.senha),
  });
  return { situacao: 'criado', id: criado.id };
}
