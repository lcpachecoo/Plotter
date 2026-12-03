import { Validador } from '../validacao.js';

// Regras de entrada de um registro de aplicação (POST e PUT /registros).

export const TIPOS_INSUMO = ['defensivo', 'fertilizante', 'outro'] as const;

const TAMANHO_MAXIMO_OBSERVACOES = 1000;

export interface RegistroEntrada {
  talhaoId: number;
  insumo: string;
  tipo: (typeof TIPOS_INSUMO)[number];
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
