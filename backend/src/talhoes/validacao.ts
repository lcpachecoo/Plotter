import { Validador } from '../validacao.js';

// Regras de entrada de um talhão (POST e PUT /talhoes).

export const STATUS_TALHAO = ['feito', 'pendente', 'agendado'] as const;

export interface TalhaoEntrada {
  nome: string;
  cultura: string;
  areaHa: number;
  estagio: string;
  pivo: string;
  status: (typeof STATUS_TALHAO)[number];
}

export function validarTalhao(corpo: unknown): TalhaoEntrada {
  const v = new Validador(corpo);
  const talhao: TalhaoEntrada = {
    nome: v.texto('nome', 'o nome do talhão', { obrigatorio: true }),
    cultura: v.texto('cultura', 'a cultura plantada', { obrigatorio: true }),
    areaHa: v.numeroPositivo('areaHa', 'a área'),
    estagio: v.texto('estagio', 'o estágio', { obrigatorio: false }),
    pivo: v.texto('pivo', 'o pivô', { obrigatorio: false }),
    status: v.opcao('status', 'o status', STATUS_TALHAO),
  };
  v.concluir();
  return talhao;
}
