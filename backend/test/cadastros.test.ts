import { newDb } from 'pg-mem';
import request from 'supertest';
import { beforeEach, describe, expect, it } from 'vitest';

import { criarApp } from '../src/app.js';
import { adotarDadosSemDono, inserirCargaDeExemplo } from '../src/carga-inicial.js';
import { ESQUEMA, migrarEsquema, TIPOS_SQL, type Banco } from '../src/db.js';
import { CATALOGO_INSUMOS } from '../src/insumos/catalogo.js';
import { bancoComUsuariosDeTeste, clienteAutenticado, CONFIG_TOKEN } from './apoio.js';

// Testes das funcionalidades novas: criação de conta, catálogo de insumos,
// pessoas responsáveis e a migração dos tipos de insumo antigos. Seguem o
// padrão AAA: Arrange (prepara), Act (executa) e Assert (confere).

let banco: Banco;
let app: ReturnType<typeof criarApp>;

beforeEach(async () => {
  banco = await bancoComUsuariosDeTeste();
  app = criarApp(banco, { token: CONFIG_TOKEN, limiteLogin: { janelaMs: 60_000, maximo: 3 } });
});

describe('POST /auth/cadastro', () => {
  const novaConta = { nome: 'Ana Agrônoma', email: 'Ana@Fazenda.com', senha: 'senha-forte-1' };

  it('cria a conta, já devolve um token e permite entrar depois', async () => {
    // Act
    const res = await request(app).post('/auth/cadastro').send(novaConta).expect(201);

    // Assert: o token abre as rotas protegidas...
    expect(res.body.usuario).toMatchObject({ nome: 'Ana Agrônoma', email: 'ana@fazenda.com' });
    await request(app).get('/talhoes').set('Authorization', `Bearer ${res.body.token}`).expect(200);
    // ...e a senha cadastrada vale no login.
    await request(app)
      .post('/auth/login')
      .send({ email: 'ana@fazenda.com', senha: 'senha-forte-1' })
      .expect(200);
  });

  it('não deixa criar duas contas com o mesmo e-mail', async () => {
    await request(app).post('/auth/cadastro').send(novaConta).expect(201);

    const res = await request(app)
      .post('/auth/cadastro')
      .send({ ...novaConta, email: 'ana@fazenda.com' })
      .expect(409);

    expect(res.body.campos.email).toContain('Já existe uma conta');
  });

  it('valida nome, e-mail e o tamanho mínimo da senha', async () => {
    const res = await request(app)
      .post('/auth/cadastro')
      .send({ nome: '', email: 'sem-arroba', senha: '123' })
      .expect(400);

    expect(Object.keys(res.body.campos).sort()).toEqual(['email', 'nome', 'senha']);
    expect(res.body.campos.senha).toContain('8 caracteres');
  });

  it('limita a criação de contas em sequência', async () => {
    for (let i = 0; i < 3; i++) {
      await request(app)
        .post('/auth/cadastro')
        .send({ ...novaConta, email: `pessoa${i}@fazenda.com` })
        .expect(201);
    }
    await request(app)
      .post('/auth/cadastro')
      .send({ ...novaConta, email: 'outra@fazenda.com' })
      .expect(429);
  });
});

describe('GET /insumos', () => {
  it('traz o catálogo inteiro, em ordem alfabética', async () => {
    const total = Object.values(CATALOGO_INSUMOS).flat().length;

    const res = await clienteAutenticado(app).get('/insumos').expect(200);

    expect(res.body).toHaveLength(total);
    const nomes = res.body.map((i: { nome: string }) => i.nome);
    expect(nomes).toEqual([...nomes].sort((a: string, b: string) => (a < b ? -1 : a > b ? 1 : 0)));
  });

  it('filtra pelo tipo e pelo texto digitado', async () => {
    const res = await clienteAutenticado(app).get('/insumos?tipo=fungicida&busca=AZOX').expect(200);

    expect(res.body).toEqual([{ id: expect.any(Number), nome: 'Azoxistrobina', tipo: 'fungicida' }]);
  });

  it('recusa um tipo desconhecido', async () => {
    await clienteAutenticado(app).get('/insumos?tipo=semente').expect(400);
  });

  it('exige login', async () => {
    await request(app).get('/insumos').expect(401);
  });

  it('não duplica o catálogo quando o servidor reinicia', async () => {
    const total = Object.values(CATALOGO_INSUMOS).flat().length;

    await migrarEsquema(banco);

    const res = await clienteAutenticado(app).get('/insumos').expect(200);
    expect(res.body).toHaveLength(total);
  });
});

describe('/responsaveis', () => {
  it('cadastra uma pessoa e a devolve na lista, em ordem alfabética', async () => {
    const api = clienteAutenticado(app);

    await api.post('/responsaveis').send({ nome: '  Pedro Tratorista ' }).expect(201);
    await api.post('/responsaveis').send({ nome: 'Ana Agrônoma' }).expect(201);

    const res = await api.get('/responsaveis').expect(200);
    expect(res.body.map((p: { nome: string }) => p.nome)).toEqual(['Ana Agrônoma', 'Pedro Tratorista']);
  });

  it('não cadastra o mesmo nome duas vezes, mesmo com outras maiúsculas', async () => {
    const api = clienteAutenticado(app);
    await api.post('/responsaveis').send({ nome: 'João Operador' }).expect(201);

    const res = await api.post('/responsaveis').send({ nome: 'joão operador' }).expect(409);

    expect(res.body.campos.nome).toContain('Já existe');
  });

  it('exige o nome', async () => {
    const res = await clienteAutenticado(app).post('/responsaveis').send({ nome: '' }).expect(400);
    expect(res.body.campos.nome).toBeDefined();
  });

  it('a carga de exemplo cadastra os responsáveis dos registros', async () => {
    await inserirCargaDeExemplo(banco, 1, new Date(2026, 0, 15));

    const res = await clienteAutenticado(app).get('/responsaveis').expect(200);

    expect(res.body.map((p: { nome: string }) => p.nome)).toEqual(['João Operador', 'Maria Gerente']);
  });
});

describe('migração de um banco da versão anterior', () => {
  it('converte os registros "defensivo" e cadastra os responsáveis', async () => {
    // Arrange: banco com a restrição antiga do tipo de insumo.
    const { Pool } = newDb().adapters.createPg();
    const antigo: Banco = new Pool();
    await antigo.query(ESQUEMA.replace(TIPOS_SQL, "'defensivo', 'fertilizante', 'outro'"));
    await antigo.query(`
      INSERT INTO usuarios (nome, email, senha_hash) VALUES ('Dona', 'dona@fazenda.com', 'x');
      INSERT INTO talhoes (usuario_id, nome, cultura, area_ha, status) VALUES (1, 'T1', 'Soja', 10, 'feito');
      INSERT INTO registros (talhao_id, insumo, tipo, data, quantidade, responsavel) VALUES
        (1, 'Fungicida Triazol', 'defensivo', '2026-01-10', '0,5 L/ha', 'João Operador'),
        (1, 'Herbicida', 'defensivo', '2026-01-11', '2 L/ha', ''),
        (1, 'Desfolhante', 'defensivo', '2026-01-12', '1 L/ha', 'Maria Gerente'),
        (1, 'Ureia', 'fertilizante', '2026-01-13', '180 kg/ha', 'João Operador');
    `);

    // Act
    await migrarEsquema(antigo);

    // Assert
    const { rows: registros } = await antigo.query('SELECT insumo, tipo FROM registros ORDER BY id');
    expect(registros.map((r) => r.tipo)).toEqual(['fungicida', 'herbicida', 'outro', 'fertilizante']);
    const { rows: pessoas } = await antigo.query('SELECT usuario_id, nome FROM responsaveis ORDER BY nome');
    expect(pessoas).toEqual([
      { usuario_id: 1, nome: 'João Operador' },
      { usuario_id: 1, nome: 'Maria Gerente' },
    ]);
    // A restrição nova vale: o tipo antigo não é mais aceito.
    await expect(
      antigo.query(`INSERT INTO registros (talhao_id, insumo, tipo, data, quantidade)
                    VALUES (1, 'X', 'defensivo', '2026-01-14', '1 L/ha')`),
    ).rejects.toThrow();
  });
});

describe('migração para uma fazenda por conta', () => {
  it('acrescenta o dono a um banco antigo e o seed entrega os dados antigos ao usuário de demonstração', async () => {
    // Arrange: tabelas como eram antes, sem a coluna usuario_id.
    const { Pool } = newDb().adapters.createPg();
    const antigo: Banco = new Pool();
    await antigo.query(`
      CREATE TABLE usuarios (id SERIAL PRIMARY KEY, nome TEXT NOT NULL, email TEXT NOT NULL UNIQUE, senha_hash TEXT NOT NULL);
      CREATE TABLE talhoes (id SERIAL PRIMARY KEY, nome TEXT NOT NULL, cultura TEXT NOT NULL,
        area_ha DOUBLE PRECISION NOT NULL, estagio TEXT NOT NULL DEFAULT '', pivo TEXT NOT NULL DEFAULT '',
        status TEXT NOT NULL);
      CREATE TABLE registros (id SERIAL PRIMARY KEY, talhao_id INTEGER NOT NULL REFERENCES talhoes (id),
        insumo TEXT NOT NULL, tipo TEXT NOT NULL, data DATE NOT NULL, quantidade TEXT NOT NULL,
        responsavel TEXT NOT NULL DEFAULT '', observacoes TEXT NOT NULL DEFAULT '');
      CREATE TABLE insumos (id SERIAL PRIMARY KEY, nome TEXT NOT NULL, tipo TEXT NOT NULL, UNIQUE (nome, tipo));
      CREATE TABLE responsaveis (id SERIAL PRIMARY KEY, nome TEXT NOT NULL UNIQUE);
      INSERT INTO talhoes (nome, cultura, area_ha, status) VALUES ('Antigo', 'Soja', 10, 'feito');
      INSERT INTO responsaveis (nome) VALUES ('João Operador');
      INSERT INTO usuarios (nome, email, senha_hash) VALUES ('Demo', 'demo@fazenda.com', 'x');
    `);

    // Act: a migração que roda ao iniciar o servidor, depois o seed.
    await migrarEsquema(antigo);
    const adotados = await adotarDadosSemDono(antigo, 1);

    // Assert
    expect(adotados).toBe(1);
    const { rows: talhoes } = await antigo.query('SELECT usuario_id, nome FROM talhoes');
    expect(talhoes).toEqual([{ usuario_id: 1, nome: 'Antigo' }]);
    const { rows: pessoas } = await antigo.query('SELECT usuario_id, nome FROM responsaveis');
    expect(pessoas).toEqual([{ usuario_id: 1, nome: 'João Operador' }]);
  });
});
