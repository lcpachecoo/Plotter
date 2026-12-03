import https from 'node:https';
import type { AddressInfo } from 'node:net';

import { generate } from 'selfsigned';
import request from 'supertest';
import { describe, expect, it } from 'vitest';

import { criarApp } from '../src/app.js';
import type { Banco } from '../src/db.js';
import { criarServidor } from '../src/seguranca.js';
import { CONFIG_TOKEN } from './apoio.js';

// Testes da comunicação segura (Etapa 8): cabeçalhos de segurança, recusa de
// HTTP quando o HTTPS é exigido e servidor HTTPS de verdade.

const bancoNaoUsado = {} as Banco;

describe('cabeçalhos de segurança (helmet)', () => {
  it('envia HSTS e nosniff e esconde a tecnologia do servidor', async () => {
    const res = await request(criarApp(bancoNaoUsado, { token: CONFIG_TOKEN })).get('/health').expect(200);

    expect(res.headers['strict-transport-security']).toContain('max-age=');
    expect(res.headers['x-content-type-options']).toBe('nosniff');
    expect(res.headers['x-powered-by']).toBeUndefined();
  });
});

describe('EXIGIR_HTTPS', () => {
  it('recusa requisições que chegam por HTTP', async () => {
    const app = criarApp(bancoNaoUsado, { token: CONFIG_TOKEN, exigirHttps: true });
    const res = await request(app).get('/health').expect(403);
    expect(res.body.erro).toBe('A API só aceita conexões HTTPS.');
  });

  it('atrás de um proxy confiável, aceita o que o proxy recebeu em HTTPS', async () => {
    const app = criarApp(bancoNaoUsado, { token: CONFIG_TOKEN, exigirHttps: true, confiarProxy: true });
    await request(app).get('/health').set('X-Forwarded-Proto', 'https').expect(200);
    await request(app).get('/health').set('X-Forwarded-Proto', 'http').expect(403);
  });
});

describe('servidor HTTPS', () => {
  it('atende por TLS e só é aceito por quem confia no certificado', async () => {
    // Arrange: certificado autoassinado, como o de `npm run certificado`.
    const pems = await generate([{ name: 'commonName', value: 'localhost' }], {
      keySize: 2048,
      algorithm: 'sha256',
      extensions: [{ name: 'subjectAltName', altNames: [{ type: 2, value: 'localhost' }] }],
    });
    const app = criarApp(bancoNaoUsado, { token: CONFIG_TOKEN, exigirHttps: true });
    const servidor = criarServidor(app, { cert: pems.cert, key: pems.private });
    await new Promise<void>((pronto) => servidor.listen(0, '127.0.0.1', pronto));
    const porta = (servidor.address() as AddressInfo).port;

    const buscar = (ca?: string) =>
      new Promise<{ status: number; corpo: string }>((resolver, rejeitar) => {
        https
          .get({ host: '127.0.0.1', servername: 'localhost', port: porta, path: '/health', ca }, (res) => {
            let corpo = '';
            res.on('data', (parte) => (corpo += parte));
            res.on('end', () => resolver({ status: res.statusCode!, corpo }));
          })
          .on('error', rejeitar);
      });

    try {
      // Act + Assert: com o certificado, a conexão é aceita e chega como HTTPS.
      await expect(buscar(pems.cert)).resolves.toEqual({ status: 200, corpo: '{"status":"ok"}' });
      // Sem confiar no certificado, o cliente recusa a conexão (proteção
      // contra um servidor falso no meio do caminho).
      await expect(buscar()).rejects.toThrow();
    } finally {
      await new Promise((fechado) => servidor.close(fechado));
    }
  });

  it('sem certificado cria um servidor HTTP comum', () => {
    const servidor = criarServidor(criarApp(bancoNaoUsado, { token: CONFIG_TOKEN }));
    expect(servidor).not.toBeInstanceOf(https.Server);
  });
});
