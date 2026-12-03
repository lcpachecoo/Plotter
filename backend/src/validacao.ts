import { HttpError } from './erros.js';

// Validação dos dados recebidos pela API (parte comum a todas as rotas).
//
// O aplicativo já valida os formulários, mas o servidor não pode confiar
// no cliente: toda entrada é conferida antes de chegar ao banco. As regras de
// cada recurso ficam na pasta dele (talhoes/validacao.ts,
// registros/validacao.ts, auth/validacao.ts); aqui ficam as ferramentas
// usadas por todas.

const TAMANHO_MAXIMO = 120;

// Acumula os problemas de cada campo para devolver todos de uma vez, e não
// só o primeiro.
export class Validador {
  readonly erros: Record<string, string> = {};
  private readonly corpo: Record<string, unknown>;

  constructor(corpo: unknown) {
    this.corpo = objeto(corpo);
  }

  texto(campo: string, rotulo: string, opcoes: { obrigatorio: boolean; maximo?: number }): string {
    const valor = this.corpo[campo];
    const maximo = opcoes.maximo ?? TAMANHO_MAXIMO;

    if (valor === undefined || valor === null) {
      if (opcoes.obrigatorio) this.erros[campo] = `Informe ${rotulo}.`;
      return '';
    }
    if (typeof valor !== 'string') {
      this.erros[campo] = `${capitalizar(rotulo)} deve ser um texto.`;
      return '';
    }
    const limpo = valor.trim();
    if (opcoes.obrigatorio && limpo.length === 0) {
      this.erros[campo] = `Informe ${rotulo}.`;
    } else if (limpo.length > maximo) {
      this.erros[campo] = `${capitalizar(rotulo)} deve ter no máximo ${maximo} caracteres.`;
    }
    return limpo;
  }

  // E-mail em letras minúsculas, sem espaços nas pontas.
  email(campo: string, rotulo: string): string {
    const valor = this.texto(campo, rotulo, { obrigatorio: true, maximo: 254 }).toLowerCase();
    if (!this.erros[campo] && !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(valor)) {
      this.erros[campo] = `${capitalizar(rotulo)} inválido.`;
    }
    return valor;
  }

  // Senha: diferente dos outros textos, não perde os espaços das pontas.
  senha(campo: string, rotulo: string, opcoes: { minimo?: number } = {}): string {
    const valor = this.corpo[campo];
    if (typeof valor !== 'string' || valor.length === 0) {
      this.erros[campo] = `Informe ${rotulo}.`;
      return '';
    }
    if (valor.length > 200) {
      this.erros[campo] = `${capitalizar(rotulo)} deve ter no máximo 200 caracteres.`;
    } else if (opcoes.minimo && valor.length < opcoes.minimo) {
      this.erros[campo] = `${capitalizar(rotulo)} deve ter ao menos ${opcoes.minimo} caracteres.`;
    }
    return valor;
  }

  opcao<T extends string>(campo: string, rotulo: string, validas: readonly T[]): T {
    const valor = this.corpo[campo];
    if (typeof valor !== 'string' || !validas.includes(valor as T)) {
      this.erros[campo] = `${capitalizar(rotulo)} inválido. Use: ${validas.join(', ')}.`;
    }
    return valor as T;
  }

  numeroPositivo(campo: string, rotulo: string): number {
    const valor = this.corpo[campo];
    if (typeof valor !== 'number' || !Number.isFinite(valor) || valor <= 0) {
      this.erros[campo] = `${capitalizar(rotulo)} deve ser um número maior que zero.`;
    }
    return valor as number;
  }

  idInteiro(campo: string, rotulo: string): number {
    const valor = this.corpo[campo];
    if (typeof valor !== 'number' || !Number.isInteger(valor) || valor <= 0) {
      this.erros[campo] = `Informe ${rotulo}.`;
    }
    return valor as number;
  }

  // Data no formato aaaa-mm-dd que exista no calendário (rejeita 2026-02-30).
  data(campo: string, rotulo: string): string {
    const valor = this.corpo[campo];
    if (typeof valor !== 'string' || !dataIsoValida(valor)) {
      this.erros[campo] = `${capitalizar(rotulo)} inválida. Use o formato aaaa-mm-dd.`;
    }
    return valor as string;
  }

  // Lança 400 com a lista de campos inválidos, se houver algum.
  concluir(): void {
    if (Object.keys(this.erros).length > 0) {
      throw new HttpError(400, 'Dados inválidos. Revise os campos informados.', this.erros);
    }
  }
}

// Converte o `:id` da URL em número, rejeitando valores como "abc" ou "1.5".
export function validarId(texto: string): number {
  const id = Number(texto);
  if (!Number.isInteger(id) || id <= 0) {
    throw new HttpError(400, 'Identificador inválido na URL.');
  }
  return id;
}

function objeto(corpo: unknown): Record<string, unknown> {
  if (typeof corpo !== 'object' || corpo === null || Array.isArray(corpo)) {
    throw new HttpError(400, 'Envie os dados como um objeto JSON.');
  }
  return corpo as Record<string, unknown>;
}

function dataIsoValida(texto: string): boolean {
  if (!/^\d{4}-\d{2}-\d{2}$/.test(texto)) return false;
  const [ano, mes, dia] = texto.split('-').map(Number);
  const data = new Date(Date.UTC(ano, mes - 1, dia));
  return data.getUTCFullYear() === ano && data.getUTCMonth() === mes - 1 && data.getUTCDate() === dia;
}

function capitalizar(texto: string): string {
  const semArtigo = texto.replace(/^(o|a|os|as) /, '');
  return semArtigo.charAt(0).toUpperCase() + semArtigo.slice(1);
}
