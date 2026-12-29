/** 一次换算只使用一个公开来源的美元报价，保留每个币种的实际报价日期。 */
import { http } from '@kit.NetworkKit';
import { common } from '@kit.AbilityKit';
import { AlertService } from './AlertService';
import { SettingsService, AppKeys } from './SettingsService';
import { PrefKeys, RateSources, HTTP_TIMEOUT_MS } from '../common/Constants';
import { CURRENCIES, formatConversion, getCurrency } from '../model/Currency';

const PRIMARY: string = 'frankfurter.dev v2';
const FALLBACK: string = 'open.er-api.com';
const FALLBACK_KEY: string = 'rate_fallback_attempt';
const HOUR: number = 60 * 60 * 1000;
const DAY: number = 24 * HOUR;

export class HistoryData {
  base: string = 'USD';
  dates: string[] = [];
  series: Record<string, number[]> = {};
}

export class RatesData {
  base: string = 'USD';
  /** 所有报价同日时才有共同日期。界面使用 dates 按币对展示。 */
  date: string = '';
  source: string = '';
  /** 本机获取时间，离线读取时不可改写为当前时间。 */
  timestamp: number = 0;
  rates: Record<string, number> = {};
  dates: Record<string, string> = {};
}

function validRate(value: number): boolean {
  return Number.isFinite(value) && value > 0 && Number.isFinite(1 / value);
}

function dayOf(time: number): string {
  return new Date(time).toISOString().slice(0, 10);
}

function validDay(date: string): boolean {
  if (typeof date !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(date)) {
    return false;
  }
  const time = Date.parse(date + 'T00:00:00Z');
  return Number.isFinite(time) && dayOf(time) === date;
}

export class RateService {
  private static pending: Promise<boolean> | null = null;
  private static generation: number = 0;
  private static clients: Set<http.HttpRequest> = new Set<http.HttpRequest>();
  private static lastFallback: number = 0;

  private static allowed(generation: number): boolean {
    return generation === RateService.generation && AppStorage.get<boolean>('app_network_allowed') === true;
  }

  private static close(client: http.HttpRequest): void {
    if (RateService.clients.delete(client)) {
      try {
        client.destroy();
      } catch {
        console.warn('[Rate] Request already closed');
      }
    }
  }

  /** 撤回授权时停止请求。即使立即重新授权，旧请求的结果仍然失效。 */
  static cancelPending(): void {
    RateService.generation++;
    RateService.pending = null;
    RateService.clients.forEach((client: http.HttpRequest) => RateService.close(client));
    AppStorage.setOrCreate<boolean>(AppKeys.REFRESHING, false);
  }

  private static async request(url: string, generation: number): Promise<string | null> {
    if (!RateService.allowed(generation)) {
      return null;
    }
    let client: http.HttpRequest | undefined = undefined;
    try {
      client = http.createHttp();
      RateService.clients.add(client);
      const response = await client.request(url, {
        method: http.RequestMethod.GET,
        usingCache: false,
        connectTimeout: HTTP_TIMEOUT_MS,
        readTimeout: HTTP_TIMEOUT_MS,
        expectDataType: http.HttpDataType.STRING,
      });
      if (RateService.allowed(generation) && response.responseCode === 200 && typeof response.result === 'string') {
        return response.result;
      }
    } catch {
      console.warn('[Rate] Public quote request unavailable');
    } finally {
      if (client) {
        RateService.close(client);
      }
    }
    return null;
  }

  /** 过滤非本应用币种、无效值、过期报价和冲突的重复行。 */
  private static parse(body: string | null, source: string): RatesData | null {
    if (!body) {
      return null;
    }
    try {
      const raw: Object = JSON.parse(body);
      const data = new RatesData();
      data.source = source;
      data.timestamp = Date.now();
      const oldest = dayOf(data.timestamp - 30 * DAY);
      const newest = dayOf(data.timestamp + DAY);
      if (source === PRIMARY && Array.isArray(raw)) {
        const rows = raw as Record<string, Object>[];
        const latest: Record<string, number> = {};
        const dates: Record<string, string> = {};
        for (let i = 0; i < rows.length; i++) {
          const row = rows[i];
          if (!row || row['base'] !== 'USD') {
            continue;
          }
          const code = row['quote'] as string;
          const value = row['rate'] as number;
          const date = row['date'] as string;
          if (code === 'USD' || !getCurrency(code) || !validRate(value) ||
            !validDay(date) || date < oldest || date > newest) {
            continue;
          }
          if (dates[code] && (dates[code] !== date || latest[code] !== value)) {
            latest[code] = NaN;
          } else {
            dates[code] = date;
            latest[code] = value;
          }
        }
        Object.keys(latest).forEach((code: string) => {
          if (validRate(latest[code])) {
            data.rates[code] = latest[code];
            data.dates[code] = dates[code];
          }
        });
      } else if (source === FALLBACK && raw && !Array.isArray(raw)) {
        const obj = raw as Record<string, Object>;
        const rates = obj['rates'] as Record<string, number>;
        const seconds = obj['time_last_update_unix'] as number;
        if (obj['result'] !== 'success' || obj['base_code'] !== 'USD' || !rates || rates['USD'] !== 1 ||
          !Number.isInteger(seconds) || seconds <= 0 || seconds * 1000 > data.timestamp + DAY) {
          return null;
        }
        data.date = dayOf(seconds * 1000);
        if (data.date < oldest) {
          return null;
        }
        for (let i = 0; i < CURRENCIES.length; i++) {
          const code = CURRENCIES[i].code;
          if (code !== 'USD' && validRate(rates[code])) {
            data.rates[code] = rates[code];
            data.dates[code] = data.date;
          }
        }
      }
      return Object.keys(data.rates).length > 0 ? data : null;
    } catch {
      return null;
    }
  }

  /** 对备源的失败请求也限频，避免离线或限流时反复尝试。 */
  private static async allowFallback(context: common.Context | undefined, generation: number): Promise<boolean> {
    const saved = context ? await SettingsService.getNumber(context, FALLBACK_KEY, 0) : 0;
    const now = Date.now();
    const previous = Math.max(RateService.lastFallback, saved);
    if (!RateService.allowed(generation) || (previous > 0 && now >= previous && now - previous < HOUR)) {
      return false;
    }
    RateService.lastFallback = now;
    if (context) {
      await SettingsService.putNumber(context, FALLBACK_KEY, now);
    }
    return RateService.allowed(generation);
  }

  /** 优先保障当前能换算的币对数，数量相同时再看其余可用币种数。 */
  private static coverage(data: RatesData | null): number {
    if (!data) {
      return 0;
    }
    const base = AppStorage.get<string>(AppKeys.BASE) ?? 'USD';
    const selected = AppStorage.get<string[]>(AppKeys.SELECTED) ?? [];
    const count = Object.keys(data.rates).length;
    if (selected.length < 2) {
      return count;
    }
    if (base !== 'USD' && !validRate(data.rates[base])) {
      return 0;
    }
    const targets = selected.filter((code: string) =>
      code !== base && (code === 'USD' || validRate(data.rates[code])));
    return targets.length > 0 ? targets.length * CURRENCIES.length + count : 0;
  }

  static async fetchLatest(context?: common.Context): Promise<RatesData | null> {
    const generation = RateService.generation;
    if (!RateService.allowed(generation)) {
      return null;
    }
    const primary = RateService.parse(await RateService.request(RateSources.PRIMARY, generation), PRIMARY);
    let fallback: RatesData | null = null;
    if ((!primary || Object.keys(primary.rates).length < CURRENCIES.length - 1) &&
      await RateService.allowFallback(context, generation)) {
      fallback = RateService.parse(await RateService.request(RateSources.FALLBACK, generation), FALLBACK);
    }
    if (!RateService.allowed(generation)) {
      return null;
    }
    const primaryScore = RateService.coverage(primary);
    if (RateService.coverage(fallback) > primaryScore) {
      return fallback;
    }
    return primaryScore > 0 ? primary : null;
  }

  static async loadFromCache(context: common.Context): Promise<RatesData | null> {
    try {
      const json = await SettingsService.getString(context, PrefKeys.RATE_CACHE, '');
      if (!json) {
        return null;
      }
      const obj = JSON.parse(json) as Record<string, Object>;
      const source = obj['source'] as string;
      const timestamp = obj['timestamp'] as number;
      const rates = obj['rates'] as Record<string, number>;
      const dates = obj['dates'] as Record<string, string>;
      if (obj['base'] !== 'USD' || (source !== PRIMARY && source !== FALLBACK) ||
        !Number.isInteger(timestamp) || timestamp <= 0 || timestamp > Date.now() + 60000 ||
        !rates || (rates['USD'] !== undefined && rates['USD'] !== 1)) {
        return null;
      }
      const data = new RatesData();
      data.source = source;
      data.timestamp = timestamp;
      const newest = dayOf(timestamp + DAY);
      for (let i = 0; i < CURRENCIES.length; i++) {
        const code = CURRENCIES[i].code;
        if (code !== 'USD' && validRate(rates[code])) {
          data.rates[code] = rates[code];
          // 旧版缓存只有第一行的日期，不能据此推断其他币种的日期。
          if (dates && validDay(dates[code]) && dates[code] <= newest) {
            data.dates[code] = dates[code];
          }
        }
      }
      if (source === FALLBACK && validDay(obj['date'] as string)) {
        data.date = obj['date'] as string;
      }
      return Object.keys(data.rates).length > 0 ? data : null;
    } catch {
      return null;
    }
  }

  static async saveCache(context: common.Context, data: RatesData): Promise<void> {
    await SettingsService.putString(context, PrefKeys.RATE_CACHE, JSON.stringify(data));
  }

  /** 显示参与换算的报价日期。USD 只作基准，不参与日期判断。 */
  static quoteDate(from: string, to: string, dates: Record<string, string>): string {
    const first = from === 'USD' ? dates[to] : dates[from];
    const second = to === 'USD' ? dates[from] : dates[to];
    if (!first || !second) {
      return '';
    }
    if (first === second) {
      return first;
    }
    return first < second ? first + ' – ' + second : second + ' – ' + first;
  }

  /** v2 历史接口按日返回行。多币种仅保留同日均有有效报价的交集。 */
  static async fetchHistory(base: string, codes: string[], days: number): Promise<HistoryData | null> {
    const generation = RateService.generation;
    if (!RateService.allowed(generation) || !getCurrency(base) || !Number.isInteger(days) ||
      days < 2 || days > 366 || codes.length === 0 || codes.length > CURRENCIES.length - 1) {
      return null;
    }
    const requested = new Set<string>();
    for (let i = 0; i < codes.length; i++) {
      const code = codes[i];
      if (code === base || !getCurrency(code) || requested.has(code)) {
        return null;
      }
      requested.add(code);
    }
    const today = new Date();
    const midnight = Date.UTC(today.getFullYear(), today.getMonth(), today.getDate());
    const start = dayOf(midnight - (days - 1) * DAY);
    const end = dayOf(midnight);
    const url = RateSources.HISTORY_PREFIX + '?base=' + base + '&quotes=' + codes.join(',') +
      '&from=' + start + '&to=' + end;
    const body = await RateService.request(url, generation);
    if (!body || !RateService.allowed(generation)) {
      return null;
    }
    try {
      const rows = JSON.parse(body) as Record<string, Object>[];
      if (!Array.isArray(rows)) {
        return null;
      }
      const table: Record<string, Record<string, number>> = {};
      for (let i = 0; i < rows.length; i++) {
        const row = rows[i];
        if (!row || row['base'] !== base) {
          continue;
        }
        const date = row['date'] as string;
        const code = row['quote'] as string;
        const rate = row['rate'] as number;
        if (!requested.has(code) || !validDay(date) || date < start || date > end || !validRate(rate)) {
          continue;
        }
        if (!table[date]) {
          table[date] = {};
        }
        const previous = table[date][code];
        table[date][code] = previous !== undefined && previous !== rate ? NaN : rate;
      }
      const data = new HistoryData();
      data.base = base;
      const selected = Array.from(requested);
      selected.forEach((code: string) => {
        data.series[code] = [];
      });
      const dates = Object.keys(table).sort();
      for (let i = 0; i < dates.length; i++) {
        const day = table[dates[i]];
        if (selected.every((code: string) => validRate(day[code]))) {
          data.dates.push(dates[i]);
          selected.forEach((code: string) => {
            data.series[code].push(day[code]);
          });
        }
      }
      return data.dates.length >= 2 ? data : null;
    } catch {
      return null;
    }
  }

  static convert(amount: number, from: string, to: string, rates: Record<string, number>): number {
    if (!Number.isFinite(amount) || amount < 0 || !getCurrency(from) || !getCurrency(to)) {
      return NaN;
    }
    if (from === to) {
      return amount;
    }
    const base = from === 'USD' ? 1 : rates[from];
    const target = to === 'USD' ? 1 : rates[to];
    if (!validRate(base) || !validRate(target)) {
      return NaN;
    }
    const result = amount * target / base;
    return Number.isFinite(result) ? result : NaN;
  }

  /** 金额直接按输入文本和报价的十进制整数比换算，避免大数先转浮点丢失末位。 */
  static convertText(amount: string, from: string, to: string, rates: Record<string, number>): string {
    if (!getCurrency(from) || !getCurrency(to)) {
      return '--';
    }
    const base = from === 'USD' || from === to ? 1 : rates[from];
    const target = to === 'USD' || from === to ? 1 : rates[to];
    return formatConversion(amount, base, target);
  }

  static pushToUI(data: RatesData | null, fromCache: boolean): void {
    if (!data || Object.keys(data.rates).length === 0) {
      return;
    }
    const current = AppStorage.get<number>(AppKeys.RATE_TS) ?? 0;
    if (fromCache && current > data.timestamp) {
      return;
    }
    AppStorage.setOrCreate<string>(AppKeys.RATES, JSON.stringify(data.rates));
    AppStorage.setOrCreate<string>(AppKeys.RATE_DATES, JSON.stringify(data.dates));
    AppStorage.setOrCreate<number>(AppKeys.RATE_TS, data.timestamp);
    AppStorage.setOrCreate<string>(AppKeys.RATE_SOURCE, (fromCache ? 'cache:' : '') + data.source);
  }

  private static async runRefresh(context: common.Context, generation: number): Promise<boolean> {
    const fresh = await RateService.fetchLatest(context);
    if (!RateService.allowed(generation)) {
      return false;
    }
    if (fresh) {
      RateService.pushToUI(fresh, false);
      await RateService.saveCache(context, fresh);
      try {
        if (RateService.allowed(generation)) {
          await AlertService.check(context, fresh.rates, fresh.dates, fresh.timestamp);
        }
      } catch {
        console.warn('Local alert evaluation unavailable');
      }
      return RateService.allowed(generation);
    }
    // 优先保留内存中最新的一份，尤其是上次写磁盘失败的情形。
    const source = AppStorage.get<string>(AppKeys.RATE_SOURCE) ?? '';
    if (source) {
      if (!source.startsWith('cache:')) {
        AppStorage.setOrCreate<string>(AppKeys.RATE_SOURCE, 'cache:' + source);
      }
    } else {
      const cached = await RateService.loadFromCache(context);
      if (RateService.allowed(generation)) {
        RateService.pushToUI(cached, true);
      }
    }
    return false;
  }

  /** 合并自动和手动刷新。仅当网络返回有效报价时返回 true。 */
  static async refresh(context: common.Context): Promise<boolean> {
    const generation = RateService.generation;
    if (!RateService.allowed(generation)) {
      return false;
    }
    if (RateService.pending) {
      return RateService.pending;
    }
    AppStorage.setOrCreate<boolean>(AppKeys.REFRESHING, true);
    const task = RateService.runRefresh(context, generation);
    RateService.pending = task;
    try {
      return await task;
    } finally {
      if (generation === RateService.generation) {
        RateService.pending = null;
        AppStorage.setOrCreate<boolean>(AppKeys.REFRESHING, false);
      }
    }
  }
}
