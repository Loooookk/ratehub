import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
import { util } from '@kit.ArkTS';
import { cryptoFramework } from '@kit.CryptoArchitectureKit';
import { RateService } from './RateService';
import { getCurrency, isValidAmountInput } from '../model/Currency';

const LIMIT = 100;
const INDEX = 'order';
const ENABLED = 'enabled';

export class HistoryQuote {
  code: string = '';
  result: string = '';
  date: string = '';
}

export class HistoryItem {
  id: string = '';
  time: number = 0;
  fetched: number = 0;
  source: string = '';
  input: string = '';
  base: string = '';
  quotes: HistoryQuote[] = [];
}

export class HistoryPage {
  damaged: boolean = false;
  enabled: boolean = false;
  count: number = 0;
  page: number = 0;
  pages: number = 0;
  items: HistoryItem[] = [];
}

function digest(value: string): string {
  try {
    const md = cryptoFramework.createMd('SHA256');
    md.updateSync({ data: new util.TextEncoder().encodeInto(value) });
    const bytes = md.digestSync().data;
    let hex = '';
    for (let i = 0; i < bytes.length; i++) {
      hex += bytes[i].toString(16).padStart(2, '0');
    }
    if (hex.length === 64) {
      return hex;
    }
  } catch {}
  throw new Error('History unavailable');
}

function validDate(text: string): boolean {
  if (!/^\d{4}-\d{2}-\d{2}( – \d{4}-\d{2}-\d{2})?$/.test(text)) {
    return false;
  }
  return text.split(' – ').every((day: string) => {
    const time = Date.parse(day + 'T00:00:00Z');
    return Number.isFinite(time) && new Date(time).toISOString().slice(0, 10) === day;
  });
}

function validAmount(value: string): boolean {
  return typeof value === 'string' && isValidAmountInput(value) && !value.endsWith('.') && Number(value) > 0;
}

function validSource(value: string): boolean {
  return typeof value === 'string' && /^(cache:)?(frankfurter\.dev v2|open\.er-api\.com)$/.test(value);
}

function validQuote(quote: HistoryQuote): boolean {
  return !!quote && !!getCurrency(quote.code) && validDate(quote.date) &&
    typeof quote.result === 'string' && quote.result.length <= 56 && /^<?[0-9,]+\.[0-9]+$/.test(quote.result);
}

function fingerprint(item: HistoryItem): string {
  return digest(item.base + '|' + Number(item.input) + '|' + item.source.replace(/^cache:/, '') +
    '|' + JSON.stringify(item.quotes));
}

function openStore(ctx: common.Context): preferences.Preferences {
  try {
    // This local-only store starts empty. Never merge data from older, separate profiles.
    return preferences.getPreferencesSync(ctx, { name: 'history_local_v1' });
  } catch {
    throw new Error('History storage unavailable');
  }
}

function indexOfStore(store: preferences.Preferences): string[] {
  try {
    const ids = JSON.parse(store.getSync(INDEX, '[]') as string) as string[];
    if (Array.isArray(ids) && ids.length <= LIMIT && new Set<string>(ids).size === ids.length &&
      ids.every((id: string) => typeof id === 'string' && /^[0-9a-f]{64}$/.test(id))) {
      return ids;
    }
  } catch {}
  throw new Error('Invalid history');
}

function failed(): void {
  AppStorage.setOrCreate<boolean>('app_write_failed', true);
}

export class HistoryService {
  private static tail: Promise<void> = Promise.resolve();
  private static generation: number = 0;

  static enabled(ctx: common.Context): boolean {
    try {
      return openStore(ctx).getSync(ENABLED, '') === '1';
    } catch {
      failed();
      return false;
    }
  }

  static token(): number {
    return HistoryService.generation;
  }

  static page(ctx: common.Context, page: number): HistoryPage {
    const view = new HistoryPage();
    try {
      const store = openStore(ctx);
      view.enabled = store.getSync(ENABLED, '') === '1';
      const ids = indexOfStore(store);
      view.count = ids.length;
      view.pages = Math.ceil(ids.length / 5);
      view.page = Math.max(0, Math.min(page, view.pages - 1));
      for (const id of ids.slice(view.page * 5, view.page * 5 + 5)) {
        try {
          const item = JSON.parse(store.getSync(id, '') as string) as HistoryItem;
          if (item && item.id === id && validSource(item.source) && getCurrency(item.base) &&
            validAmount(item.input) && Number.isSafeInteger(item.time) && item.time > 0 &&
            Number.isSafeInteger(item.fetched) && item.fetched > 0 && item.fetched <= item.time &&
            Array.isArray(item.quotes) && item.quotes.length > 0 && item.quotes.every((q: HistoryQuote) =>
              validQuote(q) && q.code !== item.base) && fingerprint(item) === id) {
            view.items.push(item);
          } else {
            view.damaged = true;
          }
        } catch {
          view.damaged = true;
        }
      }
    } catch {
      view.damaged = true;
    }
    if (view.damaged) {
      failed();
    }
    return view;
  }

  // Serialize modifications. A failed flush must not turn an opt-in on in memory.
  private static enqueue(job: () => Promise<boolean>): Promise<boolean> {
    const op = HistoryService.tail.then(job).catch((): boolean => {
      failed();
      return false;
    });
    HistoryService.tail = op.then((ok: boolean): void => {
      if (ok) {
        const revision = AppStorage.get<number>('app_history_revision') ?? 0;
        AppStorage.setOrCreate<number>('app_history_revision', revision + 1);
      }
    });
    return op;
  }

  private static async write(store: preferences.Preferences, changes: Map<string, string>): Promise<boolean> {
    const before = new Map<string, string>();
    try {
      changes.forEach((value: string, key: string) => {
        before.set(key, store.getSync(key, '') as string);
        if (value === '') {
          store.deleteSync(key);
        } else {
          store.putSync(key, value);
        }
      });
      await store.flush();
      return true;
    } catch {
      before.forEach((value: string, key: string) => {
        try {
          if (value === '') {
            store.deleteSync(key);
          } else {
            store.putSync(key, value);
          }
        } catch {}
      });
      failed();
      return false;
    }
  }

  static setEnabled(ctx: common.Context, on: boolean): Promise<boolean> {
    HistoryService.generation++;
    return HistoryService.enqueue(async (): Promise<boolean> => {
      const changes = new Map<string, string>();
      changes.set(ENABLED, on ? '1' : '');
      return HistoryService.write(openStore(ctx), changes);
    });
  }

  // Input has settled. Keep the same quote, date and displayed precision as the conversion card.
  static record(ctx: common.Context, token: number, input: string, base: string, codes: string[],
    ratesJson: string, datesJson: string, source: string, fetched: number): Promise<boolean> {
    return HistoryService.enqueue(async (): Promise<boolean> => {
      const time = Date.now();
      if (token !== HistoryService.generation || !HistoryService.enabled(ctx) || !validAmount(input) ||
        !getCurrency(base) || !codes.includes(base) || !validSource(source) || !Number.isSafeInteger(fetched) ||
        fetched <= 0 || fetched > time) {
        return false;
      }
      const item = new HistoryItem();
      item.base = base;
      item.input = input;
      item.source = source;
      item.fetched = fetched;
      item.time = time;
      try {
        const rates = JSON.parse(ratesJson) as Record<string, number>;
        const dates = JSON.parse(datesJson) as Record<string, string>;
        if (!rates || !dates) {
          return false;
        }
        for (const code of codes) {
          if (code === base || !getCurrency(code) || item.quotes.some((row: HistoryQuote) => row.code === code)) {
            continue;
          }
          const quote = new HistoryQuote();
          quote.code = code;
          quote.date = RateService.quoteDate(base, code, dates);
          quote.result = RateService.convertText(input, base, code, rates);
          if (validQuote(quote)) {
            item.quotes.push(quote);
          }
        }
      } catch {
        return false;
      }
      if (!item.quotes.length) {
        return false;
      }
      item.id = fingerprint(item);
      const store = openStore(ctx);
      const ids = indexOfStore(store);
      if (ids[0] === item.id) {
        return false;
      }
      // 100 SHA-256 keys take 6701 bytes. Each conversion is stored under its own key.
      const next = [item.id].concat(ids.filter((id: string) => id !== item.id));
      const raw = JSON.stringify(item);
      if (new util.TextEncoder().encodeInto(raw).length > 8192) {
        return false;
      }
      const changes = new Map<string, string>();
      if (next.length > LIMIT) {
        changes.set(next[LIMIT], '');
      }
      changes.set(item.id, raw);
      changes.set(INDEX, JSON.stringify(next.slice(0, LIMIT)));
      return HistoryService.write(store, changes);
    });
  }

  static remove(ctx: common.Context, id: string): Promise<boolean> {
    HistoryService.generation++;
    return HistoryService.enqueue(async (): Promise<boolean> => {
      const store = openStore(ctx);
      const ids = indexOfStore(store);
      if (!ids.includes(id)) {
        return false;
      }
      const changes = new Map<string, string>();
      changes.set(id, '');
      changes.set(INDEX, JSON.stringify(ids.filter((key: string) => key !== id)));
      return HistoryService.write(store, changes);
    });
  }

  static clear(ctx: common.Context): Promise<boolean> {
    HistoryService.generation++;
    return HistoryService.enqueue(async (): Promise<boolean> => {
      const store = openStore(ctx);
      const changes = new Map<string, string>();
      try {
        Object.keys(store.getAllSync()).forEach((key: string) => {
          if (key !== ENABLED) {
            changes.set(key, '');
          }
        });
      } catch {
        failed();
        return false;
      }
      return HistoryService.write(store, changes);
    });
  }
}
