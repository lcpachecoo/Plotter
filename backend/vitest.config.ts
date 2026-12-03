import { defineConfig } from 'vitest/config';

// Testes do backend (`npm test`) e cobertura (`npm run test:cobertura`).
export default defineConfig({
  test: {
    coverage: {
      provider: 'v8',
      include: ['src/**/*.ts'],
      // Pontos de entrada pelo terminal: só leem o .env e chamam funções que
      // já são testadas (criarApp, carregarConfig, inserirCargaDeExemplo...).
      exclude: ['src/server.ts', 'src/seed.ts'],
      reporter: ['text', 'html', 'lcov'],
      // A suíte falha se a cobertura ficar abaixo de 70% (meta da Etapa 8).
      thresholds: { lines: 70, statements: 70, functions: 70, branches: 70 },
    },
  },
});
