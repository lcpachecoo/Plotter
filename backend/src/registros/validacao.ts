import { Validador } from '../validacao.js';

// Regras de entrada de um registro de aplicação (POST e PUT /registros).

// Tipos de insumo aceitos. O app mostra um nome legível para cada código
// (ex.: `fertilizante_foliar` → "Fertilizante foliar"). Até a Etapa 8 havia
// só `defensivo`, `fertilizante` e `outro`; os registros antigos com
// `defensivo` são convertidos pela migração em db.ts.
export const TIPOS_INSUMO = [
  'herbicida',
  'inseticida',
  'fungicida',
  'acaricida',
  'nematicida',
  'adjuvante',
  'fertilizante',
  'fertilizante_foliar',
  'corretivo',
  'biologico',
  'tratamento_sementes',
  'regulador',
  'outro',
] as const;

export type TipoInsumo = (typeof TIPOS_INSUMO)[number];

const TAMANHO_MAXIMO_OBSERVACOES = 1000;

export interface RegistroEntrada {
  talhaoId: number;
  insumo: string;
  tipo: TipoInsumo;
  data: string;
  quantidade: string;
  responsavel: string;
  observacoes: string;
}

export function validarRegistro(corpo: unknown): RegistroEntrada {
  const v = new Validador(corpo);
  const registro: RegistroEntrada = {
    talhaoId: v.idInteiro('talhaoId', 'o talhão da aplicação'),
    insumo: v.texto('insumo', 'o produto aplicado', { obrigatorio: true }),
    tipo: v.opcao('tipo', 'o tipo de insumo', TIPOS_INSUMO),
    data: v.data('data', 'a data da aplicação'),
    quantidade: v.texto('quantidade', 'a quantidade aplicada', { obrigatorio: true }),
    responsavel: v.texto('responsavel', 'o responsável', { obrigatorio: false }),
    observacoes: v.texto('observacoes', 'as observações', {
      obrigatorio: false,
      maximo: TAMANHO_MAXIMO_OBSERVACOES,
    }),
  };
  v.concluir();
  return registro;
}
