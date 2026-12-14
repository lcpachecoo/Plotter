import { Router } from 'express';

import { HttpError } from '../erros.js';
import { type Coordenadas, coordenadasValidas, type ServicoClima } from './servico.js';

// /clima — previsão do tempo do local de quem usa o app, obtida do serviço
// externo OpenWeatherMap (ver ./servico.ts). Falhas do serviço externo chegam
// ao middleware `tratarErros` como HttpError 502, 503 ou 504.
//
//   GET /clima/previsao?lat=-17.79&lon=-50.92
export function rotasClima(clima: ServicoClima): Router {
  const rotas = Router();

  rotas.get('/previsao', async (req, res) => {
    res.json(await clima.previsao(coordenadasDaConsulta(req.query.lat, req.query.lon)));
  });

  return rotas;
}

// Sem `lat` e `lon`, o serviço usa as coordenadas padrão do .env.
function coordenadasDaConsulta(lat: unknown, lon: unknown): Coordenadas | undefined {
  if (lat === undefined && lon === undefined) return undefined;
  const latitude = typeof lat === 'string' && lat.trim() !== '' ? Number(lat) : NaN;
  const longitude = typeof lon === 'string' && lon.trim() !== '' ? Number(lon) : NaN;
  if (!coordenadasValidas(latitude, longitude)) {
    throw new HttpError(400, 'Localização inválida. Envie latitude e longitude em graus decimais.');
  }
  return { latitude, longitude };
}
