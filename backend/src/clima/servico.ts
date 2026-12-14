import { HttpError } from '../erros.js';

// Integração com o serviço externo de previsão do tempo (OpenWeatherMap).
//
// O aplicativo não fala direto com o OpenWeatherMap: ele chama
// GET /clima/previsao nesta API, que consulta o serviço externo com a chave
// guardada no .env do servidor e devolve só o que o app precisa (resumo do
// tempo por dia). Assim a chave não fica no app nem no repositório.
//
// As coordenadas vêm do aparelho (localização atual de quem usa o app). Sem
// elas, valem as do .env (FAZENDA_LAT e FAZENDA_LON), se definidas.
//
// Endpoint usado: "5 day / 3 hour forecast" (plano gratuito)
//   GET https://api.openweathermap.org/data/2.5/forecast
//       ?lat=..&lon=..&units=metric&lang=pt_br&appid=<chave>

export const URL_PADRAO_OPENWEATHER = 'https://api.openweathermap.org/data/2.5';

// Menor que os 8 s que o app espera pela API, para que o app receba a
// mensagem de "serviço demorou" em vez de um tempo esgotado genérico.
const TEMPO_LIMITE_PADRAO_MS = 6000;

// O OpenWeatherMap atualiza a previsão a cada 3 horas; 30 minutos de cache
// evitam gastar a cota gratuita com consultas repetidas.
const VALIDADE_CACHE_PADRAO_MS = 30 * 60 * 1000;

const DIAS_PREVISTOS = 5;

// Coordenadas arredondadas para a chave do cache (~1 km): quem consulta do
// mesmo lugar aproveita a mesma previsão.
const CASAS_CACHE = 2;
const MAXIMO_LOCAIS_EM_CACHE = 200;

export interface ConfigClima {
  apiKey?: string;
  latitude?: number;
  longitude?: number;
  baseUrl?: string;
  tempoLimiteMs?: number;
  validadeCacheMs?: number;
}

// --- Formato devolvido ao aplicativo ----------------------------------------

export interface PrevisaoDia {
  data: string; // aaaa-mm-dd, no fuso do local consultado
  descricao: string;
  icone: string; // código do ícone do OpenWeatherMap (ex.: "10d")
  tempMin: number; // °C
  tempMax: number; // °C
  umidade: number; // %, média do dia
  ventoKmh: number; // maior velocidade média prevista no dia
  probChuva: number; // %, maior probabilidade prevista no dia
  chuvaMm: number; // total previsto no dia
}

export interface Previsao {
  fonte: 'OpenWeatherMap';
  local: string;
  latitude: number;
  longitude: number;
  atualizadoEm: string; // ISO 8601
  dias: PrevisaoDia[];
}

// --- Formato recebido do OpenWeatherMap (apenas os campos usados) -----------

interface PeriodoOpenWeather {
  dt: number; // instante do início do intervalo, em segundos (UTC)
  main: { temp: number; temp_min: number; temp_max: number; humidity: number };
  weather: { description: string; icon: string }[];
  wind: { speed: number }; // m/s com units=metric
  pop?: number; // probabilidade de chuva, de 0 a 1
  rain?: { '3h'?: number }; // mm no intervalo
}

interface RespostaOpenWeather {
  list: unknown[];
  city?: { name?: string; timezone?: number }; // timezone: deslocamento em s
}

// ----------------------------------------------------------------------------

export function configClimaDoAmbiente(env: NodeJS.ProcessEnv = process.env): ConfigClima {
  return {
    apiKey: env.OPENWEATHER_API_KEY?.trim() || undefined,
    latitude: numero(env.FAZENDA_LAT),
    longitude: numero(env.FAZENDA_LON),
    baseUrl: env.OPENWEATHER_URL?.trim() || undefined,
  };
}

export interface Coordenadas {
  latitude: number;
  longitude: number;
}

export function coordenadasValidas(latitude: number, longitude: number): boolean {
  return Number.isFinite(latitude) && Math.abs(latitude) <= 90 &&
    Number.isFinite(longitude) && Math.abs(longitude) <= 180;
}

export class ServicoClima {
  private readonly cache = new Map<string, { previsao: Previsao; expiraEm: number }>();
  private readonly emAndamento = new Map<string, Promise<Previsao>>();

  constructor(
    private readonly config: ConfigClima = {},
    private readonly buscar: typeof fetch = (url, init) => fetch(url, init),
    private readonly agora: () => number = () => Date.now(),
  ) {}

  // Chave do OpenWeatherMap definida no .env.
  get configurado(): boolean {
    return !!this.config.apiKey;
  }

  // Coordenadas padrão do .env, usadas quando o app não envia as dele.
  private get padrao(): Coordenadas | undefined {
    const { latitude, longitude } = this.config;
    if (latitude === undefined || longitude === undefined) return undefined;
    return coordenadasValidas(latitude, longitude) ? { latitude, longitude } : undefined;
  }

  async previsao(local?: Coordenadas): Promise<Previsao> {
    if (!this.configurado) {
      throw new HttpError(503, 'A previsão do tempo ainda não foi configurada no servidor.');
    }
    const coordenadas = local ?? this.padrao;
    if (!coordenadas) {
      throw new HttpError(400, 'Informe a localização (latitude e longitude) para consultar o clima.');
    }

    const chave = `${coordenadas.latitude.toFixed(CASAS_CACHE)},${coordenadas.longitude.toFixed(CASAS_CACHE)}`;
    const guardada = this.cache.get(chave);
    if (guardada && this.agora() < guardada.expiraEm) return guardada.previsao;

    // Pedidos simultâneos (ex.: duas telas abertas) aproveitam a mesma
    // consulta ao serviço externo.
    let pedido = this.emAndamento.get(chave);
    if (!pedido) {
      pedido = this.consultar(chave, coordenadas).finally(() => this.emAndamento.delete(chave));
      this.emAndamento.set(chave, pedido);
    }
    return pedido;
  }

  private async consultar(chave: string, { latitude, longitude }: Coordenadas): Promise<Previsao> {
    const apiKey = this.config.apiKey!;
    const base = (this.config.baseUrl ?? URL_PADRAO_OPENWEATHER).replace(/\/+$/, '');
    const url = new URL(`${base}/forecast`);
    url.search = new URLSearchParams({
      lat: String(latitude),
      lon: String(longitude),
      units: 'metric', // °C e m/s
      lang: 'pt_br', // descrições em português
      appid: apiKey,
    }).toString();

    let dados: unknown;
    try {
      const resposta = await this.buscar(url, {
        headers: { Accept: 'application/json' },
        signal: AbortSignal.timeout(this.config.tempoLimiteMs ?? TEMPO_LIMITE_PADRAO_MS),
      });
      if (!resposta.ok) throw erroDoServico(resposta.status);
      dados = await resposta.json();
    } catch (erro) {
      throw traduzirFalha(erro);
    }

    const previsao = resumirPrevisao(dados, latitude, longitude, new Date(this.agora()));
    // O cache não cresce sem limite: ao lotar, sai o local mais antigo.
    if (this.cache.size >= MAXIMO_LOCAIS_EM_CACHE && !this.cache.has(chave)) {
      this.cache.delete(this.cache.keys().next().value!);
    }
    this.cache.set(chave, {
      previsao,
      expiraEm: this.agora() + (this.config.validadeCacheMs ?? VALIDADE_CACHE_PADRAO_MS),
    });
    return previsao;
  }
}

// Resposta de erro do OpenWeatherMap. O detalhe fica só no log do servidor
// (sem a URL, que contém a chave); o app recebe uma mensagem compreensível.
function erroDoServico(status: number): HttpError {
  if (status === 401) {
    console.error(
      'OpenWeatherMap recusou a chave (401). Confira OPENWEATHER_API_KEY no .env; ' +
        'chaves recém-criadas podem levar até 2 horas para serem ativadas.',
    );
  } else {
    console.error(`OpenWeatherMap respondeu com status ${status}.`);
  }
  if (status === 429) {
    return new HttpError(
      503,
      'O limite de consultas à previsão do tempo foi atingido. Tente novamente mais tarde.',
    );
  }
  return new HttpError(502, 'O serviço de previsão do tempo está indisponível no momento.');
}

function traduzirFalha(erro: unknown): HttpError {
  if (erro instanceof HttpError) return erro;
  const nome = (erro as { name?: string } | null)?.name;
  if (nome === 'TimeoutError' || nome === 'AbortError') {
    console.error('OpenWeatherMap não respondeu dentro do tempo limite.');
    return new HttpError(504, 'O serviço de previsão do tempo demorou para responder. Tente novamente.');
  }
  if (erro instanceof SyntaxError) {
    console.error('OpenWeatherMap enviou uma resposta que não é JSON.');
    return new HttpError(502, 'O serviço de previsão do tempo enviou dados inválidos.');
  }
  console.error('Falha de rede ao consultar o OpenWeatherMap:', (erro as Error)?.message);
  return new HttpError(502, 'Não foi possível consultar o serviço de previsão do tempo.');
}

// Converte a resposta do OpenWeatherMap (40 intervalos de 3 horas) em um
// resumo por dia, no fuso horário do local consultado.
export function resumirPrevisao(
  dados: unknown,
  latitude: number,
  longitude: number,
  agora: Date,
): Previsao {
  const resposta = dados as RespostaOpenWeather | null;
  if (typeof resposta !== 'object' || resposta === null || !Array.isArray(resposta.list)) {
    console.error('OpenWeatherMap enviou uma resposta sem a lista de previsões.');
    throw new HttpError(502, 'O serviço de previsão do tempo enviou dados inválidos.');
  }

  const fuso = typeof resposta.city?.timezone === 'number' ? resposta.city.timezone : 0;
  const porDia = new Map<string, PeriodoLocal[]>();
  for (const item of resposta.list) {
    if (!periodoValido(item)) continue;
    const local = new Date((item.dt + fuso) * 1000);
    const data = local.toISOString().slice(0, 10);
    const periodo = { ...item, hora: local.getUTCHours(), minuto: local.getUTCMinutes() };
    porDia.set(data, [...(porDia.get(data) ?? []), periodo]);
  }

  const dias = [...porDia.entries()]
    .sort(([a], [b]) => a.localeCompare(b))
    .slice(0, DIAS_PREVISTOS)
    .map(([data, periodos]) => resumirDia(data, periodos));

  return {
    fonte: 'OpenWeatherMap',
    local: resposta.city?.name?.trim() || 'Sua localização',
    latitude,
    longitude,
    atualizadoEm: agora.toISOString(),
    dias,
  };
}

type PeriodoLocal = PeriodoOpenWeather & { hora: number; minuto: number };
function resumirDia(data: string, periodos: PeriodoLocal[]): PrevisaoDia {
  // Descrição e ícone do intervalo mais próximo do meio-dia.
  const referencia = periodos.reduce((melhor, p) =>
    Math.abs(p.hora - 12) < Math.abs(melhor.hora - 12) ? p : melhor,
  );
  const descricao = referencia.weather[0]?.description ?? '';

  return {
    data,
    descricao: descricao.charAt(0).toUpperCase() + descricao.slice(1),
    icone: referencia.weather[0]?.icon ?? '',
    tempMin: arredondar(Math.min(...periodos.map((p) => p.main.temp_min))),
    tempMax: arredondar(Math.max(...periodos.map((p) => p.main.temp_max))),
    umidade: Math.round(media(periodos.map((p) => p.main.humidity))),
    ventoKmh: arredondar(Math.max(...periodos.map(ventoKmh))),
    probChuva: Math.round(Math.max(...periodos.map((p) => (p.pop ?? 0) * 100))),
    chuvaMm: arredondar(periodos.reduce((soma, p) => soma + chuvaMm(p), 0)),
  };
}

function periodoValido(item: unknown): item is PeriodoOpenWeather {
  const p = item as PeriodoOpenWeather | null;
  return (
    typeof p === 'object' && p !== null &&
    typeof p.dt === 'number' &&
    typeof p.main?.temp === 'number' &&
    typeof p.main.temp_min === 'number' &&
    typeof p.main.temp_max === 'number' &&
    typeof p.main.humidity === 'number' &&
    typeof p.wind?.speed === 'number' &&
    Array.isArray(p.weather)
  );
}

const ventoKmh = (p: PeriodoOpenWeather) => p.wind.speed * 3.6;
const chuvaMm = (p: PeriodoOpenWeather) => p.rain?.['3h'] ?? 0;
const media = (valores: number[]) => valores.reduce((a, b) => a + b, 0) / valores.length;
const arredondar = (valor: number) => Math.round(valor * 10) / 10;

function numero(texto: string | undefined): number | undefined {
  if (texto === undefined || texto.trim() === '') return undefined;
  return Number(texto);
}
