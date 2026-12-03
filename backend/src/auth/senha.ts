import { randomBytes, scrypt, timingSafeEqual } from 'node:crypto';

// Senhas nunca são gravadas: o banco guarda só um "hash" (resumo
// irreversível) gerado com o scrypt, algoritmo do próprio Node feito para
// senhas. Ele é lento de propósito e usa um "sal" aleatório por usuário, o
// que dificulta descobrir a senha mesmo com uma cópia do banco.
//
// Formato gravado: scrypt$<sal em base64>$<hash em base64>

const TAMANHO_HASH = 64;
const TAMANHO_SAL = 16;
// Custo do scrypt: 2^15 iterações e blocos de 8 (cerca de 32 MB de memória
// por cálculo). O limite de memória padrão do Node (32 MB) é ampliado.
const CUSTO = { N: 2 ** 15, r: 8, p: 1, maxmem: 64 * 1024 * 1024 };

function calcular(senha: string, sal: Buffer, tamanho: number): Promise<Buffer> {
  return new Promise((resolver, rejeitar) => {
    // NFKC: o mesmo texto digitado em teclados diferentes vira os mesmos bytes.
    scrypt(senha.normalize('NFKC'), sal, tamanho, CUSTO, (erro, hash) =>
      erro ? rejeitar(erro) : resolver(hash),
    );
  });
}

export async function gerarHashSenha(senha: string): Promise<string> {
  const sal = randomBytes(TAMANHO_SAL);
  const hash = await calcular(senha, sal, TAMANHO_HASH);
  return `scrypt$${sal.toString('base64')}$${hash.toString('base64')}`;
}

// Compara em tempo constante (timingSafeEqual): o tempo da resposta não
// revela quantos bytes da senha estavam certos.
export async function conferirSenha(senha: string, armazenado: string): Promise<boolean> {
  const [algoritmo, sal, hash] = armazenado.split('$');
  if (algoritmo !== 'scrypt' || !sal || !hash) return false;
  const esperado = Buffer.from(hash, 'base64');
  const obtido = await calcular(senha, Buffer.from(sal, 'base64'), esperado.length);
  return timingSafeEqual(esperado, obtido);
}

// Hash de uma senha que ninguém conhece. Quando o e-mail não existe, o login
// confere a senha contra ele mesmo assim: a resposta demora o mesmo tempo e
// não revela quais e-mails estão cadastrados.
let hashFicticio: Promise<string> | undefined;
export function hashDeSenhaFicticia(): Promise<string> {
  hashFicticio ??= gerarHashSenha(randomBytes(16).toString('hex'));
  return hashFicticio;
}
