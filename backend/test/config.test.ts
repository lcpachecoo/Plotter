import { describe, expect, it } from 'vitest';

import { avisosDeSeguranca, carregarConfig, ErroDeConfiguracao } from '../src/config.js';
import { opcoesSsl } from '../src/db.js';

// Testes da configuração lida do .env (Etapa 8): segredos obrigatórios,
// valores inseguros recusados e avisos de segurança.

const SEGREDO = 'x'.repeat(48);
const AMBIENTE_VALIDO = {
  DATABASE_URL: 'postgres://plotter:senha@localhost:5432/plotter',
  JWT_SECRET: SEGREDO,
};

function problemas(env: Record<string, string | undefined>): string[] {
  try {
    carregarConfig(env);
  } catch (erro) {
    if (erro instanceof ErroDeConfiguracao) return erro.problemas;
    throw erro;
  }
  return [];
}

describe('carregarConfig', () => {
  it('usa padrões seguros quando só o obrigatório é informado', () => {
    const config = carregarConfig(AMBIENTE_VALIDO);

    expect(config).toMatchObject({
      porta: 3000,
      host: '127.0.0.1', // só o próprio computador
      banco: { url: AMBIENTE_VALIDO.DATABASE_URL },
      token: { segredo: SEGREDO, expiracao: '7d' },
      exigirHttps: false,
      confiarProxy: false,
    });
    expect(config.tls).toBeUndefined();
  });

  it('lê HTTPS, proxy e validade do token', () => {
    const config = carregarConfig({
      ...AMBIENTE_VALIDO,
      PORT: '8443',
      JWT_EXPIRACAO: '8h',
      TLS_CERT_FILE: 'certs/a.pem',
      TLS_KEY_FILE: 'certs/b.pem',
      EXIGIR_HTTPS: 'true',
      CONFIAR_PROXY: 'TRUE',
    });

    expect(config.porta).toBe(8443);
    expect(config.token.expiracao).toBe('8h');
    expect(config.tls).toEqual({ certificado: 'certs/a.pem', chave: 'certs/b.pem' });
    expect(config.exigirHttps).toBe(true);
    expect(config.confiarProxy).toBe(true);
  });

  it('sem banco nem segredo, lista o que falta e não sobe', () => {
    const lista = problemas({});
    expect(lista).toHaveLength(2);
    expect(lista[0]).toContain('DATABASE_URL');
    expect(lista[1]).toContain('JWT_SECRET');
  });

  it('recusa segredo curto ou igual ao do exemplo', () => {
    expect(problemas({ ...AMBIENTE_VALIDO, JWT_SECRET: 'curto' })[0]).toContain('ao menos 32');
    expect(problemas({ ...AMBIENTE_VALIDO, JWT_SECRET: 'troque-por-um-segredo-aleatorio' })[0]).toContain(
      'valor de exemplo',
    );
  });

  it('recusa valores inválidos de porta, validade, TLS e OpenWeatherMap sem https', () => {
    const lista = problemas({
      ...AMBIENTE_VALIDO,
      PORT: 'abc',
      JWT_EXPIRACAO: 'uma semana',
      TLS_CERT_FILE: 'so-o-certificado.pem',
      OPENWEATHER_URL: 'http://api.openweathermap.org/data/2.5',
    });
    expect(lista).toHaveLength(4);
  });
});

describe('avisosDeSeguranca', () => {
  it('avisa quando a API está sem HTTPS e quando falta EXIGIR_HTTPS em produção', () => {
    const avisos = avisosDeSeguranca(carregarConfig(AMBIENTE_VALIDO), 'production');
    expect(avisos).toHaveLength(2);
    expect(avisos[0]).toContain('HTTP');
    expect(avisos[1]).toContain('EXIGIR_HTTPS');
  });

  it('não avisa com HTTPS próprio em desenvolvimento', () => {
    const config = carregarConfig({ ...AMBIENTE_VALIDO, TLS_CERT_FILE: 'a.pem', TLS_KEY_FILE: 'b.pem' });
    expect(avisosDeSeguranca(config, 'development')).toEqual([]);
  });

  it('avisa quando a senha do banco ainda é a do .env.example', () => {
    const config = carregarConfig({
      ...AMBIENTE_VALIDO,
      DATABASE_URL: 'postgres://plotter:troque-esta-senha@localhost:5433/plotter',
      TLS_CERT_FILE: 'a.pem',
      TLS_KEY_FILE: 'b.pem',
    });
    const avisos = avisosDeSeguranca(config, 'development');
    expect(avisos).toHaveLength(1);
    expect(avisos[0]).toContain('POSTGRES_PASSWORD');
  });

  it('avisa quando o certificado do Supabase não é conferido', () => {
    const config = carregarConfig({
      ...AMBIENTE_VALIDO,
      DATABASE_URL: 'postgresql://u:s@aws-0-sa-east-1.pooler.supabase.com:5432/postgres',
      CONFIAR_PROXY: 'true',
      EXIGIR_HTTPS: 'true',
    });
    const avisos = avisosDeSeguranca(config, 'production');
    expect(avisos).toHaveLength(1);
    expect(avisos[0]).toContain('DATABASE_SSL_CA');
  });
});

describe('opcoesSsl (conexão com o banco)', () => {
  it('confere o certificado quando a autoridade é informada', () => {
    expect(opcoesSsl('postgresql://x@db.supabase.co/postgres', 'CA')).toEqual({ ca: 'CA', rejectUnauthorized: true });
  });

  it('criptografa a conexão com o Supabase mesmo sem a autoridade', () => {
    expect(opcoesSsl('postgresql://x@db.supabase.co/postgres')).toEqual({ rejectUnauthorized: false });
  });

  it('não usa TLS com o Postgres local', () => {
    expect(opcoesSsl('postgres://plotter:s@localhost:5432/plotter')).toBeUndefined();
  });
});
