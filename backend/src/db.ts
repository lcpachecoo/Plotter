import { readFileSync } from 'node:fs';

import pg from 'pg';

import { type ConfigBanco, ehSupabase } from './config.js';
import { CATALOGO_INSUMOS } from './insumos/catalogo.js';
import { TIPOS_INSUMO } from './registros/validacao.js';

// Conexão com o PostgreSQL e criação das tabelas.
//
// A mesma API funciona com o Postgres local (docker-compose.yml) e com o
// Postgres hospedado no Supabase: muda apenas a DATABASE_URL.

// Por padrão o driver converte colunas DATE em objetos Date no fuso do
// servidor, o que pode deslocar o dia. A data trafega como texto aaaa-mm-dd.
const TIPO_DATE = 1082;
pg.types.setTypeParser(TIPO_DATE, (valor) => valor);

// Pool mínimo usado pelos repositórios. Tanto o `pg.Pool` real quanto o
// banco em memória dos testes (pg-mem) atendem a esta interface.
export type Banco = Pick<pg.Pool, 'query'>;

// Conexão criptografada (TLS) com o banco:
// * com o certificado da autoridade (DATABASE_SSL_CA), a identidade do
//   servidor é conferida, o que protege contra interceptação;
// * Supabase sem o certificado: o canal é criptografado, mas a identidade não
//   é conferida (o servidor avisa ao iniciar);
// * Postgres local (Docker): sem TLS, pois o tráfego não sai do computador.
export function opcoesSsl(url: string, certificadoCa?: string | Buffer): pg.PoolConfig['ssl'] {
  if (certificadoCa) return { ca: certificadoCa, rejectUnauthorized: true };
  if (ehSupabase(url)) return { rejectUnauthorized: false };
  return undefined;
}

export function criarPool(config: ConfigBanco): pg.Pool {
  const ca = config.certificadoCa ? readFileSync(config.certificadoCa) : undefined;
  return new pg.Pool({ connectionString: config.url, ssl: opcoesSsl(config.url, ca) });
}

// Lista SQL dos tipos aceitos: 'herbicida', 'inseticida', ...
export const TIPOS_SQL = TIPOS_INSUMO.map((tipo) => `'${tipo}'`).join(', ');

// Mesmas tabelas do SQLite do aplicativo (Etapa 4), agora no servidor, mais
// a tabela de usuários (Etapa 8) e as de insumos e responsáveis. As
// restrições CHECK repetem no banco as regras de validação da API.
//
// A restrição do tipo de insumo tem nome fixo (`registros_tipo_check`, o
// mesmo que o PostgreSQL dá sozinho) para que a migração abaixo consiga
// trocá-la quando a lista de tipos mudar.
export const ESQUEMA = `
  CREATE TABLE IF NOT EXISTS usuarios (
    id         SERIAL PRIMARY KEY,
    nome       TEXT NOT NULL,
    email      TEXT NOT NULL UNIQUE,
    senha_hash TEXT NOT NULL
  );

  -- Cada talhão pertence a uma conta: cada usuário enxerga só a própria
  -- fazenda. Os registros pertencem à conta pelo talhão.
  CREATE TABLE IF NOT EXISTS talhoes (
    id         SERIAL PRIMARY KEY,
    usuario_id INTEGER REFERENCES usuarios (id) ON DELETE CASCADE,
    nome    TEXT             NOT NULL,
    cultura TEXT             NOT NULL,
    area_ha DOUBLE PRECISION NOT NULL CHECK (area_ha > 0),
    estagio TEXT             NOT NULL DEFAULT '',
    pivo    TEXT             NOT NULL DEFAULT '',
    status  TEXT             NOT NULL
            CHECK (status IN ('feito', 'pendente', 'agendado'))
  );

  CREATE TABLE IF NOT EXISTS registros (
    id          SERIAL PRIMARY KEY,
    talhao_id   INTEGER NOT NULL REFERENCES talhoes (id) ON DELETE CASCADE,
    insumo      TEXT    NOT NULL,
    tipo        TEXT    NOT NULL
                CONSTRAINT registros_tipo_check CHECK (tipo IN (${TIPOS_SQL})),
    data        DATE    NOT NULL,
    quantidade  TEXT    NOT NULL,
    responsavel TEXT    NOT NULL DEFAULT '',
    observacoes TEXT    NOT NULL DEFAULT ''
  );

  CREATE INDEX IF NOT EXISTS idx_registros_talhao ON registros (talhao_id);

  -- Catálogo de insumos, usado nas sugestões do formulário de registro.
  CREATE TABLE IF NOT EXISTS insumos (
    id   SERIAL PRIMARY KEY,
    nome TEXT NOT NULL,
    tipo TEXT NOT NULL CHECK (tipo IN (${TIPOS_SQL})),
    UNIQUE (nome, tipo)
  );

  -- Pessoas que podem ser escolhidas como responsáveis por uma aplicação,
  -- também separadas por conta. O nome único por conta fica no índice
  -- criado pela migração.
  CREATE TABLE IF NOT EXISTS responsaveis (
    id         SERIAL PRIMARY KEY,
    usuario_id INTEGER REFERENCES usuarios (id) ON DELETE CASCADE,
    nome       TEXT NOT NULL
  );
`;

// Atualiza um banco criado por uma versão anterior da API. Cada passo pode
// ser repetido sem efeito colateral, por isso roda a cada inicialização.
const MIGRACAO = `
  -- 1. Tipos de insumo: até a Etapa 8 só havia 'defensivo', 'fertilizante' e
  --    'outro'. A restrição antiga sai, os registros 'defensivo' ganham o
  --    tipo indicado pelo nome do produto (ou 'outro') e a nova restrição
  --    entra.
  ALTER TABLE registros DROP CONSTRAINT IF EXISTS registros_tipo_check;
  UPDATE registros SET tipo = CASE
      WHEN insumo ILIKE '%herbicida%'  THEN 'herbicida'
      WHEN insumo ILIKE '%inseticida%' THEN 'inseticida'
      WHEN insumo ILIKE '%fungicida%'  THEN 'fungicida'
      WHEN insumo ILIKE '%acaricida%'  THEN 'acaricida'
      WHEN insumo ILIKE '%nematicida%' THEN 'nematicida'
      WHEN insumo ILIKE '%regulador%'  THEN 'regulador'
      ELSE 'outro'
    END
    WHERE tipo = 'defensivo';
  ALTER TABLE registros
    ADD CONSTRAINT registros_tipo_check CHECK (tipo IN (${TIPOS_SQL}));

  -- 2. Uma fazenda por conta: talhões e responsáveis ganham o dono. Os que
  --    já existiam ficam sem dono até o "npm run seed" entregá-los ao
  --    usuário de demonstração (ver carga-inicial.ts).
  ALTER TABLE talhoes ADD COLUMN IF NOT EXISTS usuario_id INTEGER
    REFERENCES usuarios (id) ON DELETE CASCADE;
  CREATE INDEX IF NOT EXISTS idx_talhoes_usuario ON talhoes (usuario_id);
  ALTER TABLE responsaveis ADD COLUMN IF NOT EXISTS usuario_id INTEGER
    REFERENCES usuarios (id) ON DELETE CASCADE;
  ALTER TABLE responsaveis DROP CONSTRAINT IF EXISTS responsaveis_nome_key;
  CREATE UNIQUE INDEX IF NOT EXISTS idx_responsaveis_usuario_nome
    ON responsaveis (usuario_id, nome);

  -- 3. Quem já aparecia como responsável em algum registro vira uma pessoa
  --    cadastrada na conta dona do talhão.
  INSERT INTO responsaveis (usuario_id, nome)
    SELECT DISTINCT t.usuario_id, r.responsavel
      FROM registros r JOIN talhoes t ON t.id = r.talhao_id
     WHERE r.responsavel <> '' AND t.usuario_id IS NOT NULL
    ON CONFLICT DO NOTHING;
`;

// Comando que grava o catálogo de insumos. Os valores vão como parâmetros
// ($1, $2...), nunca concatenados ao SQL; os que já existem são ignorados.
function comandoDoCatalogo(): { sql: string; valores: string[] } {
  const valores: string[] = [];
  const linhas: string[] = [];
  for (const [tipo, nomes] of Object.entries(CATALOGO_INSUMOS)) {
    for (const nome of nomes) {
      valores.push(nome, tipo);
      linhas.push(`($${valores.length - 1}, $${valores.length})`);
    }
  }
  return {
    sql: `INSERT INTO insumos (nome, tipo) VALUES ${linhas.join(', ')}
          ON CONFLICT (nome, tipo) DO NOTHING`,
    valores,
  };
}

// Cria as tabelas que ainda não existem e atualiza o banco. Pode ser
// executado a cada inicialização do servidor sem apagar dados.
export async function criarEsquema(banco: Banco): Promise<void> {
  await banco.query(ESQUEMA);
  await migrarEsquema(banco);
}

// Aplica a migração e grava o catálogo de insumos (separado de
// criarEsquema para poder ser testado sozinho).
export async function migrarEsquema(banco: Banco): Promise<void> {
  await banco.query(MIGRACAO);
  const catalogo = comandoDoCatalogo();
  await banco.query(catalogo.sql, catalogo.valores);
}
