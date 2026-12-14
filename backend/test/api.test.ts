import { beforeEach, describe, expect, it } from 'vitest';

import { criarApp } from '../src/app.js';
import { bancoComUsuariosDeTeste, clienteAutenticado, CONFIG_TOKEN, TOKEN_OUTRA_CONTA } from './apoio.js';

// Testes das rotas de talhões e registros com um PostgreSQL em memória
// (pg-mem): cada teste começa com o banco vazio e não depende de servidor
// nem de Docker. As requisições já levam um token válido (ver apoio.ts); os
// casos sem token ou com token inválido estão em auth.test.ts.

let api: ReturnType<typeof clienteAutenticado>;
let outraConta: ReturnType<typeof clienteAutenticado>;

beforeEach(async () => {
  const app = criarApp(await bancoComUsuariosDeTeste(), { token: CONFIG_TOKEN });
  api = clienteAutenticado(app);
  outraConta = clienteAutenticado(app, TOKEN_OUTRA_CONTA);
});

const talhaoValido = {
  nome: 'Talhão 01 - Pivô Norte',
  cultura: 'Soja',
  areaHa: 42.5,
  estagio: 'Floração (R2)',
  pivo: 'Pivô Norte',
  status: 'pendente',
};

const registroValido = (talhaoId: number) => ({
  talhaoId,
  insumo: 'Fungicida Triazol',
  tipo: 'fungicida',
  data: '2026-10-20',
  quantidade: '0.5 L/ha',
  responsavel: 'João Operador',
  observacoes: '',
});

async function criarTalhao() {
  const res = await api.post('/talhoes').send(talhaoValido).expect(201);
  return res.body.id as number;
}

describe('GET /health', () => {
  it('informa que o servidor está no ar', async () => {
    await api.get('/health').expect(200, { status: 'ok' });
  });
});

describe('fluxo completo de talhão', () => {
  it('cria, lista, consulta, altera e exclui', async () => {
    const id = await criarTalhao();

    const lista = await api.get('/talhoes').expect(200);
    expect(lista.body).toHaveLength(1);
    expect(lista.body[0]).toMatchObject({ id, ...talhaoValido });

    await api
      .put(`/talhoes/${id}`)
      .send({ ...talhaoValido, status: 'feito', areaHa: 40 })
      .expect(200);
    const alterado = await api.get(`/talhoes/${id}`).expect(200);
    expect(alterado.body).toMatchObject({ status: 'feito', areaHa: 40 });

    await api.delete(`/talhoes/${id}`).expect(200, { registrosRemovidos: 0 });
    await api.get(`/talhoes/${id}`).expect(404);
  });

  it('remove os textos com espaços nas pontas', async () => {
    const res = await api
      .post('/talhoes')
      .send({ ...talhaoValido, nome: '  Talhão 05  ' })
      .expect(201);
    expect(res.body.nome).toBe('Talhão 05');
  });
});

describe('fluxo completo de registro', () => {
  it('cria, lista, altera e exclui um registro do talhão', async () => {
    const talhaoId = await criarTalhao();

    const criado = await api.post('/registros').send(registroValido(talhaoId)).expect(201);
    expect(criado.body).toMatchObject(registroValido(talhaoId));
    const id = criado.body.id as number;

    const doTalhao = await api.get(`/registros?talhaoId=${talhaoId}`).expect(200);
    expect(doTalhao.body.map((r: { id: number }) => r.id)).toEqual([id]);

    const alterado = await api
      .put(`/registros/${id}`)
      .send({ ...registroValido(talhaoId), data: '2026-12-01' })
      .expect(200);
    expect(alterado.body.data).toBe('2026-12-01');

    await api.delete(`/registros/${id}`).expect(204);
    await api.get(`/registros/${id}`).expect(404);
  });

  it('lista do mais recente para o mais antigo', async () => {
    const talhaoId = await criarTalhao();
    for (const data of ['2026-01-10', '2026-03-05', '2026-02-01']) {
      await api.post('/registros').send({ ...registroValido(talhaoId), data }).expect(201);
    }
    const res = await api.get('/registros').expect(200);
    expect(res.body.map((r: { data: string }) => r.data)).toEqual(['2026-03-05', '2026-02-01', '2026-01-10']);
  });

  it('exclui os registros junto com o talhão', async () => {
    const talhaoId = await criarTalhao();
    await api.post('/registros').send(registroValido(talhaoId)).expect(201);
    await api.post('/registros').send(registroValido(talhaoId)).expect(201);

    await api.delete(`/talhoes/${talhaoId}`).expect(200, { registrosRemovidos: 2 });
    const res = await api.get('/registros').expect(200);
    expect(res.body).toEqual([]);
  });
});

describe('entradas inválidas', () => {
  it('rejeita talhão sem campos obrigatórios, informando cada campo', async () => {
    const res = await api
      .post('/talhoes')
      .send({ nome: '   ', areaHa: -3, status: 'qualquer' })
      .expect(400);
    expect(Object.keys(res.body.campos).sort()).toEqual(['areaHa', 'cultura', 'nome', 'status']);
  });

  it('rejeita área enviada como texto', async () => {
    const res = await api.post('/talhoes').send({ ...talhaoValido, areaHa: '42' }).expect(400);
    expect(res.body.campos).toHaveProperty('areaHa');
  });

  it('rejeita data inexistente e tipo desconhecido', async () => {
    const talhaoId = await criarTalhao();
    const res = await api
      .post('/registros')
      .send({ ...registroValido(talhaoId), data: '2026-02-30', tipo: 'semente' })
      .expect(400);
    expect(Object.keys(res.body.campos).sort()).toEqual(['data', 'tipo']);
  });

  it('rejeita registro de talhão inexistente', async () => {
    const res = await api.post('/registros').send(registroValido(999)).expect(400);
    expect(res.body.campos.talhaoId).toBe('O talhão informado não existe.');
  });

  it('rejeita JSON malformado', async () => {
    await api
      .post('/talhoes')
      .set('Content-Type', 'application/json')
      .send('{"nome": ')
      .expect(400);
  });

  it('recusa corpo grande demais com 413, e não como erro interno', async () => {
    const res = await api
      .post('/talhoes')
      .send({ ...talhaoValido, estagio: 'x'.repeat(200 * 1024) })
      .expect(413);
    expect(res.body.erro).toBe('Os dados enviados são grandes demais.');
  });

  it('rejeita id inválido na URL', async () => {
    await api.get('/talhoes/abc').expect(400);
  });

  it('devolve 404 para item e rota inexistentes', async () => {
    await api.put('/talhoes/999').send(talhaoValido).expect(404);
    await api.delete('/registros/999').expect(404);
    await api.get('/nada').expect(404);
  });
});

describe('uma fazenda por conta', () => {
  it('outra conta não vê nem altera os talhões e registros desta', async () => {
    // Arrange
    const talhaoId = await criarTalhao();
    const registro = await api.post('/registros').send(registroValido(talhaoId)).expect(201);

    // Act + Assert: listas vazias para a outra conta...
    await outraConta.get('/talhoes').expect(200, []);
    await outraConta.get('/registros').expect(200, []);
    // ...e o talhão e o registro "não existem" para ela.
    await outraConta.get(`/talhoes/${talhaoId}`).expect(404);
    await outraConta.put(`/talhoes/${talhaoId}`).send(talhaoValido).expect(404);
    await outraConta.delete(`/talhoes/${talhaoId}`).expect(404);
    await outraConta.get(`/registros/${registro.body.id}`).expect(404);
    await outraConta.put(`/registros/${registro.body.id}`).send(registroValido(talhaoId)).expect(400);
    await outraConta.delete(`/registros/${registro.body.id}`).expect(404);
    await outraConta.post('/registros').send(registroValido(talhaoId)).expect(400);

    // Os dados continuam intactos para a dona.
    await api.get(`/talhoes/${talhaoId}`).expect(200);
    const registros = await api.get('/registros').expect(200);
    expect(registros.body).toHaveLength(1);
  });

  it('cada conta tem a própria lista de responsáveis', async () => {
    await api.post('/responsaveis').send({ nome: 'João Operador' }).expect(201);

    await outraConta.get('/responsaveis').expect(200, []);
    // O mesmo nome pode existir nas duas contas.
    await outraConta.post('/responsaveis').send({ nome: 'João Operador' }).expect(201);
  });
});
