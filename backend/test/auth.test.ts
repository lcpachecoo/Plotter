import jwt from 'jsonwebtoken';
import request from 'supertest';
import { beforeAll, beforeEach, describe, expect, it } from 'vitest';

import { criarApp } from '../src/app.js';
import { inserirUsuario } from '../src/auth/repositorio.js';
import { conferirSenha, gerarHashSenha } from '../src/auth/senha.js';
import { gerarToken, verificarToken } from '../src/auth/token.js';
import type { Banco } from '../src/db.js';
import { bancoEmMemoria, CONFIG_TOKEN } from './apoio.js';

// Testes da autenticação (Etapa 8): hash de senha, JWT, login e proteção
// das rotas. Seguem o padrão AAA: Arrange (prepara), Act (executa) e Assert
// (confere).

const SENHA = 'senha-de-teste-123';
let hashDaSenha: string;

beforeAll(async () => {
  // O scrypt é lento de propósito; o hash é gerado uma vez para todos.
  hashDaSenha = await gerarHashSenha(SENHA);
});

describe('hash de senha (scrypt)', () => {
  it('não guarda a senha e confere só a senha certa', async () => {
    // Arrange
    const hash = await gerarHashSenha('minha-senha');

    // Act + Assert
    expect(hash).not.toContain('minha-senha');
    expect(hash.startsWith('scrypt$')).toBe(true);
    expect(await conferirSenha('minha-senha', hash)).toBe(true);
    expect(await conferirSenha('minha-senhA', hash)).toBe(false);
  });

  it('gera hashes diferentes para a mesma senha (sal aleatório)', async () => {
    const [a, b] = await Promise.all([gerarHashSenha('igual'), gerarHashSenha('igual')]);
    expect(a).not.toBe(b);
  });

  it('recusa um hash em formato desconhecido', async () => {
    expect(await conferirSenha('qualquer', 'md5$abc')).toBe(false);
    expect(await conferirSenha('qualquer', '')).toBe(false);
  });
});

describe('token JWT', () => {
  it('leva só o id e o nome, assinados, com validade', () => {
    // Act
    const { token, expiraEm } = gerarToken({ id: 7, nome: 'Ana' }, CONFIG_TOKEN);
    const conteudo = jwt.decode(token) as jwt.JwtPayload;

    // Assert
    expect(conteudo).toMatchObject({ sub: '7', nome: 'Ana', iss: 'plotter-api' });
    expect(Object.keys(conteudo).sort()).toEqual(['exp', 'iat', 'iss', 'nome', 'sub']);
    expect(new Date(expiraEm).getTime()).toBe(conteudo.exp! * 1000);
    expect(verificarToken(token, CONFIG_TOKEN.segredo)).toEqual({ id: 7, nome: 'Ana' });
  });

  it('recusa token assinado com outro segredo', () => {
    const { token } = gerarToken({ id: 1, nome: 'Ana' }, { ...CONFIG_TOKEN, segredo: 'outro-segredo-qualquer-de-teste' });
    expect(() => verificarToken(token, CONFIG_TOKEN.segredo)).toThrow('Sessão inválida');
  });

  it('recusa token expirado', () => {
    const token = jwt.sign({ nome: 'Ana', exp: Math.floor(Date.now() / 1000) - 60 }, CONFIG_TOKEN.segredo, {
      subject: '1',
      issuer: 'plotter-api',
    });
    expect(() => verificarToken(token, CONFIG_TOKEN.segredo)).toThrow('Sua sessão expirou');
  });

  it('recusa token sem assinatura (alg "none") e sem os dados esperados', () => {
    const semAssinatura = jwt.sign({ nome: 'Ana' }, '', { algorithm: 'none', subject: '1', issuer: 'plotter-api' });
    const semNome = jwt.sign({}, CONFIG_TOKEN.segredo, { subject: '1', issuer: 'plotter-api' });
    const semId = jwt.sign({ nome: 'Ana' }, CONFIG_TOKEN.segredo, { subject: 'abc', issuer: 'plotter-api' });

    for (const token of [semAssinatura, semNome, semId]) {
      expect(() => verificarToken(token, CONFIG_TOKEN.segredo)).toThrow('Sessão inválida');
    }
  });
});

describe('POST /auth/login', () => {
  let banco: Banco;
  let app: ReturnType<typeof criarApp>;

  beforeEach(async () => {
    banco = await bancoEmMemoria();
    await inserirUsuario(banco, { nome: 'Maria Gerente', email: 'maria@fazenda.com', senhaHash: hashDaSenha });
    app = criarApp(banco, { token: CONFIG_TOKEN, limiteLogin: { janelaMs: 60_000, maximo: 3 } });
  });

  it('com e-mail e senha certos devolve um token que abre as rotas protegidas', async () => {
    // Act
    const res = await request(app)
      .post('/auth/login')
      .send({ email: '  MARIA@fazenda.com ', senha: SENHA })
      .expect(200);

    // Assert
    expect(res.body.usuario).toEqual({ id: 1, nome: 'Maria Gerente', email: 'maria@fazenda.com' });
    expect(res.body).not.toHaveProperty('usuario.senhaHash');
    expect(typeof res.body.expiraEm).toBe('string');
    await request(app).get('/talhoes').set('Authorization', `Bearer ${res.body.token}`).expect(200, []);
  });

  it('senha errada e e-mail inexistente recebem a mesma mensagem', async () => {
    const senhaErrada = await request(app).post('/auth/login').send({ email: 'maria@fazenda.com', senha: 'errada' });
    const semCadastro = await request(app).post('/auth/login').send({ email: 'ninguem@fazenda.com', senha: SENHA });

    expect(senhaErrada.status).toBe(401);
    expect(semCadastro.status).toBe(401);
    expect(senhaErrada.body).toEqual(semCadastro.body);
    expect(senhaErrada.body.erro).toBe('E-mail ou senha incorretos.');
  });

  it('valida os campos enviados', async () => {
    const res = await request(app).post('/auth/login').send({ email: 'sem-arroba', senha: '' }).expect(400);
    expect(Object.keys(res.body.campos).sort()).toEqual(['email', 'senha']);
  });

  it('bloqueia depois de várias tentativas erradas (força bruta)', async () => {
    for (let i = 0; i < 3; i++) {
      await request(app).post('/auth/login').send({ email: 'maria@fazenda.com', senha: 'errada' }).expect(401);
    }
    const bloqueado = await request(app).post('/auth/login').send({ email: 'maria@fazenda.com', senha: SENHA });

    expect(bloqueado.status).toBe(429);
    expect(bloqueado.body.erro).toContain('Muitas tentativas');
  });
});

describe('rotas protegidas', () => {
  let app: ReturnType<typeof criarApp>;

  beforeEach(async () => {
    app = criarApp(await bancoEmMemoria(), { token: CONFIG_TOKEN });
  });

  it('sem token respondem 401 pedindo o login', async () => {
    for (const rota of ['/talhoes', '/registros', '/clima/previsao']) {
      const res = await request(app).get(rota).expect(401);
      expect(res.body.erro).toBe('Faça login para continuar.');
      expect(res.headers['www-authenticate']).toBe('Bearer');
    }
  });

  it('com token inválido ou em outro formato respondem 401', async () => {
    await request(app).get('/talhoes').set('Authorization', 'Bearer abc.def.ghi').expect(401);
    await request(app).get('/talhoes').set('Authorization', 'Basic dXNlcjpzZW5oYQ==').expect(401);
  });

  it('/health continua público', async () => {
    await request(app).get('/health').expect(200, { status: 'ok' });
  });
});
