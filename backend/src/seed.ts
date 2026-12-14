import 'dotenv/config';

import { adotarDadosSemDono, garantirUsuario, inserirCargaDeExemplo, usuarioDoAmbiente } from './carga-inicial.js';
import { carregarConfigBanco, ErroDeConfiguracao } from './config.js';
import { criarEsquema, criarPool } from './db.js';

// `npm run seed`: cria as tabelas, o usuário de demonstração definido no
// .env e a carga de exemplo na fazenda dele (se ela estiver vazia). A lógica fica em
// carga-inicial.ts, que tem testes; aqui só a execução pelo terminal.

try {
  const usuario = usuarioDoAmbiente();
  if (!usuario) {
    console.error(
      'Preencha SEED_USUARIO_NOME, SEED_USUARIO_EMAIL e SEED_USUARIO_SENHA no .env: ' +
        'a carga de exemplo é gravada na fazenda desse usuário.',
    );
    process.exit(1);
  }

  const pool = criarPool(carregarConfigBanco());
  await criarEsquema(pool);

  const { situacao, id } = await garantirUsuario(pool, usuario);
  console.log(
    situacao === 'criado'
      ? `Usuário ${usuario.email} criado.`
      : `Usuário ${usuario.email} já existia; a senha não foi alterada.`,
  );

  const adotados = await adotarDadosSemDono(pool, id);
  if (adotados > 0) console.log(`${adotados} talhões sem dono passaram para ${usuario.email}.`);

  const carga = await inserirCargaDeExemplo(pool, id);
  console.log(
    carga
      ? `Inseridos ${carga.talhoes} talhões e ${carga.registros} registros.`
      : `A fazenda de ${usuario.email} já possui talhões; nenhum talhão foi inserido.`,
  );

  await pool.end();
} catch (erro) {
  console.error(erro instanceof ErroDeConfiguracao ? erro.message : erro);
  process.exit(1);
}
