import { type ConfigClima, configClimaDoAmbiente } from './clima/servico.js';
import type { ConfigToken } from './auth/token.js';

// Configuração do servidor, lida UMA vez das variáveis de ambiente (arquivo
// .env, que não vai para o Git). Nenhum segredo fica escrito no código: se
// algo obrigatório faltar ou for inseguro, o servidor nem sobe e explica o
// que corrigir.

export interface ConfigBanco {
  url: string;
  // Caminho do certificado da autoridade do banco (ex.: Supabase), usado
  // para conferir a identidade do servidor na conexão TLS.
  certificadoCa?: string;
}

export interface ConfigTls {
  certificado: string; // caminho do arquivo .pem
  chave: string; // caminho do arquivo .pem da chave privada
}

export interface Config {
  porta: number;
  host: string;
  banco: ConfigBanco;
  token: ConfigToken;
  // Com os dois arquivos, a própria API atende em HTTPS.
  tls?: ConfigTls;
  // Recusa requisições que não chegaram por HTTPS (use em produção).
  exigirHttps: boolean;
  // A API roda atrás de um proxy que cuida do HTTPS (Render, Railway...):
  // o Express passa a confiar no cabeçalho X-Forwarded-Proto.
  confiarProxy: boolean;
  clima: ConfigClima;
}

export class ErroDeConfiguracao extends Error {
  constructor(readonly problemas: string[]) {
    super(`Configuração inválida:\n - ${problemas.join('\n - ')}`);
  }
}

// O segredo do JWT precisa ser longo e aleatório: com ele, qualquer pessoa
// conseguiria fabricar tokens válidos.
export const TAMANHO_MINIMO_SEGREDO = 32;
const SEGREDO_DE_EXEMPLO = 'troque-por-um-segredo-aleatorio';
const SENHA_DO_BANCO_DE_EXEMPLO = 'troque-esta-senha';

type Ambiente = Record<string, string | undefined>;

export function carregarConfigBanco(env: Ambiente = process.env): ConfigBanco {
  const url = texto(env.DATABASE_URL);
  if (!url) throw new ErroDeConfiguracao(['Defina DATABASE_URL no arquivo .env (veja .env.example).']);
  return { url, certificadoCa: texto(env.DATABASE_SSL_CA) };
}

export function carregarConfig(env: Ambiente = process.env): Config {
  const problemas: string[] = [];

  let banco: ConfigBanco | undefined;
  try {
    banco = carregarConfigBanco(env);
  } catch (erro) {
    problemas.push(...(erro as ErroDeConfiguracao).problemas);
  }

  const segredo = texto(env.JWT_SECRET) ?? '';
  if (!segredo) {
    problemas.push('Defina JWT_SECRET no .env. Gere um com: npm run gerar-segredo');
  } else if (segredo.startsWith(SEGREDO_DE_EXEMPLO)) {
    problemas.push('JWT_SECRET ainda é o valor de exemplo. Gere um novo com: npm run gerar-segredo');
  } else if (segredo.length < TAMANHO_MINIMO_SEGREDO) {
    problemas.push(`JWT_SECRET deve ter ao menos ${TAMANHO_MINIMO_SEGREDO} caracteres.`);
  }

  const expiracao = texto(env.JWT_EXPIRACAO) ?? '7d';
  if (!/^\d+[smhd]$/.test(expiracao)) {
    problemas.push('JWT_EXPIRACAO deve ser um número seguido de s, m, h ou d (ex.: 8h, 7d).');
  }

  const porta = Number(texto(env.PORT) ?? 3000);
  if (!Number.isInteger(porta) || porta <= 0 || porta > 65535) {
    problemas.push('PORT deve ser um número de porta válido.');
  }

  const certificado = texto(env.TLS_CERT_FILE);
  const chave = texto(env.TLS_KEY_FILE);
  if (!!certificado !== !!chave) {
    problemas.push('Para usar HTTPS defina TLS_CERT_FILE e TLS_KEY_FILE juntos.');
  }

  const clima = configClimaDoAmbiente(env);
  if (clima.baseUrl && !clima.baseUrl.startsWith('https://')) {
    problemas.push('OPENWEATHER_URL deve usar https://.');
  }

  if (problemas.length > 0) throw new ErroDeConfiguracao(problemas);

  return {
    porta,
    // Padrão: só o próprio computador. O emulador (10.0.2.2) e o celular com
    // `adb reverse` chegam por ele; use 0.0.0.0 só com HTTPS na rede.
    host: texto(env.HOST) ?? '127.0.0.1',
    banco: banco!,
    token: { segredo, expiracao },
    tls: certificado && chave ? { certificado, chave } : undefined,
    exigirHttps: sim(env.EXIGIR_HTTPS),
    confiarProxy: sim(env.CONFIAR_PROXY),
    clima,
  };
}

// Situações permitidas, mas que merecem um aviso no terminal ao iniciar.
export function avisosDeSeguranca(config: Config, ambiente = process.env.NODE_ENV): string[] {
  const avisos: string[] = [];
  const temHttps = !!config.tls || config.confiarProxy;
  if (!temHttps) {
    avisos.push(
      'A API está em HTTP, sem criptografia. Use só na rede local de desenvolvimento; ' +
        'para HTTPS defina TLS_CERT_FILE e TLS_KEY_FILE (npm run certificado).',
    );
  }
  if (ambiente === 'production' && !config.exigirHttps) {
    avisos.push('Em produção defina EXIGIR_HTTPS=true para recusar conexões sem HTTPS.');
  }
  if (config.banco.url.includes(SENHA_DO_BANCO_DE_EXEMPLO)) {
    avisos.push('A senha do banco ainda é a do .env.example. Troque POSTGRES_PASSWORD e a DATABASE_URL.');
  }
  if (ehSupabase(config.banco.url) && !config.banco.certificadoCa) {
    avisos.push(
      'Conexão com o Supabase criptografada, mas sem conferir o certificado do servidor. ' +
        'Baixe o certificado em Project Settings > Database e defina DATABASE_SSL_CA.',
    );
  }
  return avisos;
}

export const ehSupabase = (url: string) => /supabase\.(co|com)/.test(url);

function texto(valor: string | undefined): string | undefined {
  const limpo = valor?.trim();
  return limpo ? limpo : undefined;
}

const sim = (valor: string | undefined) => texto(valor)?.toLowerCase() === 'true';
