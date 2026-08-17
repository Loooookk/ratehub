/**
 * 汇率服务：多数据源拉取 + 本地缓存 + 任意货币对换算
 *
 * 数据源可插拔：如需升级为付费分钟级实时源（fixer.io 等），
 * 只需在 fetchLatest() 中替换/新增 URL 与解析逻辑，其余代码零改动。
 */
import { http } from '@kit.NetworkKit';
import { common } from '@kit.AbilityKit';
import { SettingsService, AppKeys } from './SettingsService';
import { PrefKeys, RateSources, HTTP_TIMEOUT_MS } from '../common/Constants';

/** 历史汇率序列（走势图数据） */
export class HistoryData {
  base: string = 'USD';
  /** 日期标签（YYYY-MM-DD） */
  dates: string[] = [];
  /** 每个目标货币的时间序列，与 dates 对齐 */
  series: Record<string, number[]> = {};
}

export class RatesData {
  base: string = 'USD';
  date: string = '';
  source: string = '';
  timestamp: number = 0;
  /** 以 base 为 1 的汇率表（本项目固定以 USD 拉取） */
  rates: Record<string, number> = {};
}

export class RateService {
  /** 拉取最新汇率：主源失败自动降级备源；两者皆失败返回 null */
  static async fetchLatest(): Promise<RatesData | null> {
    const primary = await RateService.request(RateSources.PRIMARY, 'frankfurter.dev v2');
    if (primary) {
      return primary;
    }
    const fallback = await RateService.request(RateSources.FALLBACK, 'open.er-api.com');
    return fallback;
  }

  private static async request(url: string, source: string): Promise<RatesData | null> {
    const client = http.createHttp();
    try {
      const resp = await client.request(url, {
        method: http.RequestMethod.GET,
        connectTimeout: HTTP_TIMEOUT_MS,
        readTimeout: HTTP_TIMEOUT_MS,
        expectDataType: http.HttpDataType.STRING,
      });
      if (resp.responseCode !== 200) {
        console.warn(`[Rate] ${source} HTTP ${resp.responseCode}`);
        return null;
      }
      const body = resp.result as string;
      const data = RateService.parse(body, source);
      if (!data) {
        console.warn(`[Rate] ${source} parse failed`);
      }
      return data;
    } catch (e) {
      console.warn(`[Rate] ${source} request error: ${JSON.stringify(e)}`);
      return null;
    } finally {
      client.destroy();
    }
  }

  /**
   * 解析响应，兼容两种格式：
   *  1. 数组格式（frankfurter.dev v2）：
   *     [ { date, base:'USD', quote:'CNY', rate:6.74 }, ... ]
   *  2. 字典格式：
   *     - open.er-api: { result:'success', base_code, rates:{...}, time_last_update_utc }
   *     - frankfurter v1: { base, date, rates:{...} }
   */
  private static parse(body: string, source: string): RatesData | null {
    try {
      const raw: Object = JSON.parse(body);
      const data = new RatesData();
      data.base = 'USD';
      data.source = source;
      data.timestamp = Date.now();

      // 数组格式：frankfurter.dev v2
      if (Array.isArray(raw)) {
        const arr = raw as Record<string, Object>[];
        for (let i = 0; i < arr.length; i++) {
          const row = arr[i];
          const quote = row['quote'] as string;
          const rate = row['rate'] as number;
          if (i === 0) {
            data.base = (row['base'] as string) ?? 'USD';
            data.date = (row['date'] as string) ?? '';
          }
          if (quote && typeof rate === 'number' && isFinite(rate)) {
            data.rates[quote] = rate;
          }
        }
        return Object.keys(data.rates).length === 0 ? null : data;
      }

      // 字典格式
      const obj = raw as Record<string, Object>;
      const result = obj['result'] as string;
      if (result !== undefined && result !== 'success') {
        return null;
      }
      const ratesObj = obj['rates'] as Record<string, number>;
      if (!ratesObj || typeof ratesObj !== 'object') {
        return null;
      }
      data.base = (obj['base_code'] as string) ?? (obj['base'] as string) ?? 'USD';
      data.date = (obj['time_last_update_utc'] as string) ?? (obj['date'] as string) ?? '';
      const keys: string[] = Object.keys(ratesObj);
      for (let i = 0; i < keys.length; i++) {
        const k = keys[i];
        const v = ratesObj[k];
        if (typeof v === 'number' && isFinite(v)) {
          data.rates[k] = v;
        }
      }
      return data;
    } catch (e) {
      console.error(`[Rate] parse error: ${JSON.stringify(e)}`);
      return null;
    }
  }

  /** 读取本地缓存 */
  static async loadFromCache(context: common.Context): Promise<RatesData | null> {
    try {
      const json = await SettingsService.getString(context, PrefKeys.RATE_CACHE, '');
      if (!json) {
        return null;
      }
      const obj = JSON.parse(json) as Record<string, Object>;
      const data = new RatesData();
      data.base = (obj['base'] as string) ?? 'USD';
      data.date = (obj['date'] as string) ?? '';
      data.source = (obj['source'] as string) ?? 'cache';
      data.timestamp = (obj['timestamp'] as number) ?? 0;
      const ratesObj = obj['rates'] as Record<string, number>;
      if (ratesObj) {
        const keys: string[] = Object.keys(ratesObj);
        for (let i = 0; i < keys.length; i++) {
          const k = keys[i];
          const v = ratesObj[k];
          if (typeof v === 'number' && isFinite(v)) {
            data.rates[k] = v;
          }
        }
      }
      return data;
    } catch (e) {
      console.error(`[Rate] load cache error: ${JSON.stringify(e)}`);
      return null;
    }
  }

  /** 写入本地缓存 */
  static async saveCache(context: common.Context, data: RatesData): Promise<void> {
    try {
      const obj: Record<string, Object> = {
        'base': data.base,
        'date': data.date,
        'source': data.source,
        'timestamp': data.timestamp,
        'rates': data.rates as Object,
      };
      await SettingsService.putString(context, PrefKeys.RATE_CACHE, JSON.stringify(obj));
    } catch (e) {
      console.error(`[Rate] save cache error: ${JSON.stringify(e)}`);
    }
  }

  /**
   * 拉取历史汇率时间序列（走势图，frankfurter v1，工作日数据，
   * 仅支持约 30 种 ECB 核心货币）。失败返回 null。
   */
  static async fetchHistory(base: string, codes: string[], days: number): Promise<HistoryData | null> {
    const end = new Date();
    const start = new Date(end.getTime() - days * 24 * 60 * 60 * 1000);
    const fmt = (d: Date): string => {
      const pad = (n: number): string => (n < 10 ? `0${n}` : `${n}`);
      return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}`;
    };
    const symbols = codes.join(',');
    const url = `${RateSources.HISTORY_PREFIX}${fmt(start)}..${fmt(end)}?from=${base}&symbols=${symbols}`;
    const client = http.createHttp();
    try {
      const resp = await client.request(url, {
        method: http.RequestMethod.GET,
        connectTimeout: HTTP_TIMEOUT_MS,
        readTimeout: HTTP_TIMEOUT_MS,
        expectDataType: http.HttpDataType.STRING,
      });
      if (resp.responseCode !== 200) {
        return null;
      }
      const obj = JSON.parse(resp.result as string) as Record<string, Object>;
      const ratesObj = obj['rates'] as Record<string, Object>;
      if (!ratesObj) {
        return null;
      }
      const data = new HistoryData();
      data.base = (obj['base'] as string) ?? base;
      const dates: string[] = Object.keys(ratesObj).sort();
      data.dates = dates;
      for (let i = 0; i < codes.length; i++) {
        data.series[codes[i]] = [];
      }
      for (let i = 0; i < dates.length; i++) {
        const day = ratesObj[dates[i]] as Record<string, number>;
        if (day) {
          for (let j = 0; j < codes.length; j++) {
            const v = day[codes[j]];
            data.series[codes[j]].push(typeof v === 'number' && isFinite(v) ? v : 0);
          }
        }
      }
      return data.dates.length > 0 ? data : null;
    } catch (e) {
      console.warn(`[Rate] fetchHistory failed: ${JSON.stringify(e)}`);
      return null;
    } finally {
      client.destroy();
    }
  }

  /** 任意货币对换算（汇率表以 USD 为 1） */
  static convert(amount: number, from: string, to: string, rates: Record<string, number>): number {
    if (from === to) {
      return amount;
    }
    const rFrom = from === 'USD' ? 1 : rates[from];
    const rTo = to === 'USD' ? 1 : rates[to];
    if (!rFrom || !rTo || !isFinite(rFrom) || !isFinite(rTo) || rFrom <= 0 || rTo <= 0) {
      return NaN;
    }
    return amount * rTo / rFrom;
  }

  /** 将汇率数据推送到 AppStorage，驱动全界面刷新 */
  static pushToUI(data: RatesData | null, fromCache: boolean): void {
    if (!data || Object.keys(data.rates).length === 0) {
      return;
    }
    AppStorage.setOrCreate<string>(AppKeys.RATES, JSON.stringify(data.rates));
    AppStorage.setOrCreate<number>(AppKeys.RATE_TS, data.timestamp);
    const tag = fromCache ? `cache:${data.source}` : data.source;
    AppStorage.setOrCreate<string>(AppKeys.RATE_SOURCE, tag);
  }

  /** 主动刷新：拉取→缓存→推送；失败则回退缓存。返回是否拿到了数据 */
  static async refresh(context: common.Context): Promise<boolean> {
    AppStorage.setOrCreate<boolean>(AppKeys.REFRESHING, true);
    let ok = false;
    const fresh = await RateService.fetchLatest();
    if (fresh && Object.keys(fresh.rates).length > 0) {
      await RateService.saveCache(context, fresh);
      RateService.pushToUI(fresh, false);
      ok = true;
    } else {
      const cached = await RateService.loadFromCache(context);
      if (cached && Object.keys(cached.rates).length > 0) {
        RateService.pushToUI(cached, true);
        ok = true;
      }
    }
    AppStorage.setOrCreate<boolean>(AppKeys.REFRESHING, false);
    return ok;
  }
}
