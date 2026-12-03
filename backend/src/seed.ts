import 'dotenv/config';

import { garantirUsuario, inserirCargaDeExemplo, usuarioDoAmbiente } from './carga-inicial.js';
import { carregarConfigBanco, ErroDeConfiguracao } from './config.js';
import { criarEsquema, criarPool } from './db.js';

// `npm run seed`: cria as tabelas, a carga de exemplo (se o banco estiver
// vazio) e o usuário de demonstração definido no .env. A lógica fica em
// carga-inicial.ts, que tem testes; aqui só a execução pelo terminal.

try {
  const usuario = usuarioDoAmbiente();
  const pool = criarPool(carregarConfigBanco());
  await criarEsquema(pool);

  const carga = await inserirCargaDeExemplo(pool);
  console.log(
    carga
      ? `Inseridos ${carga.talhoes} talhões e ${carga.registros} registros.`
      : 'O banco já possui talhões; nenhum talhão foi inserido.',
  );

  if (!usuario) {
    console.warn(
      'Nenhum usuário criado: preencha SEED_USUARIO_NOME, SEED_USUARIO_EMAIL e ' +
        'SEED_USUARIO_SENHA no .env para criar o acesso de demonstração.',
    );
  } else if ((await garantirUsuario(pool, usuario)) === 'criado') {
    console.log(`Usuário ${usuario.email} criado.`);
  } else {
    console.log(`Usuário ${usuario.email} já existia; a senha não foi alterada.`);
  }

  await pool.end();
} catch (erro) {
  console.error(erro instanceof ErroDeConfiguracao ? erro.message : erro);
  process.exit(1);
}
