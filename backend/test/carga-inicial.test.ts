import { describe, expect, it } from 'vitest';

import { buscarUsuarioPorEmail } from '../src/auth/repositorio.js';
import { conferirSenha } from '../src/auth/senha.js';
import {
  diaRelativo,
  garantirUsuario,
  inserirCargaDeExemplo,
  usuarioDoAmbiente,
} from '../src/carga-inicial.js';
import { ErroDeConfiguracao } from '../src/config.js';
import { listarRegistros } from '../src/registros/repositorio.js';
import { listarTalhoes } from '../src/talhoes/repositorio.js';
import { bancoComUsuariosDeTeste, bancoEmMemoria } from './apoio.js';

// Testes da carga de exemplo e do usuário de demonstração (`npm run seed`).

describe('carga de exemplo', () => {
  it('grava os talhões e registros só quando a fazenda da conta está vazia', async () => {
    const banco = await bancoComUsuariosDeTeste();

    const primeira = await inserirCargaDeExemplo(banco, 1, new Date(2026, 11, 3));
    const segunda = await inserirCargaDeExemplo(banco, 1);

    expect(primeira).toEqual({ talhoes: 4, registros: 8 });
    expect(segunda).toBeNull();
    const registros = await listarRegistros(banco, 1);
    expect(registros).toHaveLength(8);
    expect(registros[0].data).toBe('2026-12-18'); // desfolhante, daqui a 15 dias
    // A carga é só da conta indicada: a outra continua vazia.
    expect(await listarTalhoes(banco, 2)).toEqual([]);
  });

  it('calcula datas relativas atravessando o mês', () => {
    expect(diaRelativo(new Date(2026, 0, 30), 3)).toBe('2026-02-02');
    expect(diaRelativo(new Date(2026, 2, 1), -1)).toBe('2026-02-28');
  });
});

describe('usuário de demonstração', () => {
  it('vem do .env e é criado uma única vez, com a senha guardada como hash', async () => {
    const banco = await bancoEmMemoria();
    const usuario = usuarioDoAmbiente({
      SEED_USUARIO_NOME: 'Produtor',
      SEED_USUARIO_EMAIL: 'Produtor@Fazenda.com',
      SEED_USUARIO_SENHA: 'uma-senha-longa',
    })!;

    const criado = await garantirUsuario(banco, usuario);
    expect(criado.situacao).toBe('criado');
    expect(await garantirUsuario(banco, usuario)).toEqual({ situacao: 'existente', id: criado.id });

    const gravado = await buscarUsuarioPorEmail(banco, 'produtor@fazenda.com');
    expect(gravado?.senhaHash).not.toContain('uma-senha-longa');
    expect(await conferirSenha('uma-senha-longa', gravado!.senhaHash)).toBe(true);
  });

  it('sem as variáveis, nenhum usuário é criado', () => {
    expect(usuarioDoAmbiente({})).toBeUndefined();
  });

  it('senha curta ou e-mail inválido no .env viram erro de configuração', () => {
    const ler = () =>
      usuarioDoAmbiente({ SEED_USUARIO_NOME: 'X', SEED_USUARIO_EMAIL: 'x', SEED_USUARIO_SENHA: '123' });

    expect(ler).toThrow(ErroDeConfiguracao);
    try {
      ler();
    } catch (erro) {
      expect((erro as ErroDeConfiguracao).problemas).toEqual([
        'SEED_USUARIO_EMAIL: E-mail inválido.',
        'SEED_USUARIO_SENHA: Senha deve ter ao menos 8 caracteres.',
      ]);
    }
  });
});
