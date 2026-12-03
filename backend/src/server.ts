import 'dotenv/config';

import { readFileSync } from 'node:fs';

import { criarApp } from './app.js';
import { ServicoClima } from './clima/servico.js';
import { avisosDeSeguranca, carregarConfig, ErroDeConfiguracao } from './config.js';
import { criarEsquema, criarPool } from './db.js';
import { criarServidor } from './seguranca.js';

// Ponto de entrada: lê e valida a configuração do .env, garante as tabelas e
// sobe a API (HTTPS quando há certificado). Por padrão escuta só no próprio
// computador (HOST=127.0.0.1), por onde chegam o emulador e o celular com
// `adb reverse`.

let config;
try {
  config = carregarConfig();
} catch (erro) {
  if (!(erro instanceof ErroDeConfiguracao)) throw erro;
  console.error(erro.message);
  process.exit(1);
}

for (const aviso of avisosDeSeguranca(config)) console.warn(`Aviso: ${aviso}`);

const pool = criarPool(config.banco);
try {
  await criarEsquema(pool);
} catch (erro) {
  // Só a mensagem: o objeto de erro pode conter a URL do banco com a senha.
  console.error('Não foi possível conectar ao PostgreSQL:', (erro as Error).message);
  process.exit(1);
}

// Previsão do tempo (Etapa 6): sem a chave, o resto da API funciona e a rota
// /clima/previsao responde 503 explicando que não está configurada.
const clima = new ServicoClima(config.clima);
if (!clima.configurado) {
  console.warn(
    'Previsão do tempo desativada: defina OPENWEATHER_API_KEY, FAZENDA_LAT e ' +
      'FAZENDA_LON no arquivo .env (veja .env.example).',
  );
}

const app = criarApp(pool, {
  token: config.token,
  clima,
  exigirHttps: config.exigirHttps,
  confiarProxy: config.confiarProxy,
});
const tls = config.tls && { cert: readFileSync(config.tls.certificado), key: readFileSync(config.tls.chave) };
const protocolo = tls ? 'https' : 'http';

criarServidor(app, tls).listen(config.porta, config.host, () => {
  console.log(`API do Plotter em ${protocolo}://localhost:${config.porta} (escutando em ${config.host})`);
});
