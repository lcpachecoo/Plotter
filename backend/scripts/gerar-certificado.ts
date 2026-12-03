import { mkdirSync, writeFileSync } from 'node:fs';

import { generate } from 'selfsigned';

// `npm run certificado`: gera um certificado autoassinado para testar a API
// em HTTPS no computador de desenvolvimento.
//
// Os arquivos ficam em backend/certs/, pasta ignorada pelo Git: a chave
// privada nunca vai para o repositório. Em produção o certificado vem de uma
// autoridade certificadora (ex.: Let's Encrypt) ou da plataforma de hospedagem.

const PASTA = 'certs';
const validade = new Date();
validade.setFullYear(validade.getFullYear() + 1);

const pems = await generate([{ name: 'commonName', value: 'localhost' }], {
  keySize: 2048,
  algorithm: 'sha256',
  notAfterDate: validade,
  extensions: [
    { name: 'basicConstraints', cA: false },
    { name: 'keyUsage', digitalSignature: true, keyEncipherment: true },
    { name: 'extKeyUsage', serverAuth: true },
    {
      name: 'subjectAltName',
      altNames: [
        { type: 2, value: 'localhost' }, // emulador iOS e celular com adb reverse
        { type: 7, ip: '127.0.0.1' },
        { type: 7, ip: '10.0.2.2' }, // emulador Android
      ],
    },
  ],
});

mkdirSync(PASTA, { recursive: true });
writeFileSync(`${PASTA}/dev-cert.pem`, pems.cert);
writeFileSync(`${PASTA}/dev-key.pem`, pems.private, { mode: 0o600 });

console.log(`Certificado gerado em ${PASTA}/ (válido até ${validade.toLocaleDateString('pt-BR')}).`);
console.log('Adicione ao .env:');
console.log(`  TLS_CERT_FILE=${PASTA}/dev-cert.pem`);
console.log(`  TLS_KEY_FILE=${PASTA}/dev-key.pem`);
console.log(`Teste: curl --cacert ${PASTA}/dev-cert.pem https://localhost:3000/health`);
