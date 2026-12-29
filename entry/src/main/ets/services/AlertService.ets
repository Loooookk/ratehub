import { common } from '@kit.AbilityKit';
import { notificationManager } from '@kit.NotificationKit';
import { preferences } from '@kit.ArkData';
import { PREFS_NAME } from '../common/Constants';
import { getCurrency } from '../model/Currency';

const ALERTS = 'rate_alerts_v2';
const DAY = 86400000;
const LIMIT = 20;

export class AlertItem {
  id: number = 0;
  base: string = '';
  target: string = '';
  rise: boolean = true;
  limit: string = '';
  // The baseline is updated only by strictly newer daily quotes for both legs.
  fromDay: string = '';
  toDay: string = '';
  value: number = 0;
  stamp: number = 0;
  status: string = 'active';
}

function validDay(day: string): boolean {
  if (typeof day !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(day)) {
    return false;
  }
  const time = Date.parse(day + 'T00:00:00Z');
  return Number.isFinite(time) && new Date(time).toISOString().slice(0, 10) === day;
}

export function validThreshold(text: string): boolean {
  return typeof text === 'string' && /^\d{0,9}(\.\d{1,10})?$/.test(text) &&
    text.replace('.', '').replace(/^0+/, '').length <= 15 && Number(text) > 0;
}

export function alertDate(item: AlertItem): string {
  return item.fromDay === item.toDay ? item.fromDay : item.fromDay + ' / ' + item.toDay;
}

function reached(value: number, rise: boolean, limit: string): boolean {
  const threshold = Number(limit);
  const tolerance = Number.EPSILON * 2 * Math.max(value, threshold);
  return rise ? value + tolerance >= threshold : value - tolerance <= threshold;
}

function acceptable(item: AlertItem): boolean {
  return !!item && Number.isSafeInteger(item.id) && item.id > 0 && item.id <= 2147483647 &&
    !!getCurrency(item.base) && !!getCurrency(item.target) && item.base !== item.target &&
    typeof item.rise === 'boolean' && validThreshold(item.limit) && validDay(item.fromDay) &&
    validDay(item.toDay) && item.value > 0 && Number.isFinite(item.value) &&
    Number.isSafeInteger(item.stamp) && item.stamp > 0 &&
    (item.status === 'active' || item.status === 'pending' || item.status === 'sent');
}

function allowed(): boolean {
  return AppStorage.get<boolean>('app_network_allowed') === true &&
    AppStorage.get<boolean>('app_foreground') === true;
}

function live(stamp: number): boolean {
  const now = Date.now();
  const source = AppStorage.get<string>('app_rate_source') ?? '';
  return allowed() && (source === 'frankfurter.dev v2' || source === 'open.er-api.com') &&
    stamp === AppStorage.get<number>('app_rate_ts') && stamp > 0 && stamp <= now && now - stamp <= DAY;
}

function sample(base: string, target: string, rates: Record<string, number>, dates: Record<string, string>,
  stamp: number): AlertItem | null {
  if (!live(stamp) || base === target || !getCurrency(base) || !getCurrency(target) || !rates || !dates) {
    return null;
  }
  const from = base === 'USD' ? 1 : rates[base];
  const to = target === 'USD' ? 1 : rates[target];
  if (!Number.isFinite(from) || !Number.isFinite(to) || from <= 0 || to <= 0 ||
    !Number.isFinite(to / from) || to / from <= 0) {
    return null;
  }
  const item = new AlertItem();
  item.base = base;
  item.target = target;
  item.fromDay = base === 'USD' ? dates[target] : dates[base];
  item.toDay = target === 'USD' ? dates[base] : dates[target];
  const now = Date.now();
  const newest = new Date(now).toISOString().slice(0, 10);
  const oldest = new Date(now - DAY).toISOString().slice(0, 10);
  if (!validDay(item.fromDay) || !validDay(item.toDay) || item.fromDay < oldest || item.toDay < oldest ||
    item.fromDay > newest || item.toDay > newest) {
    return null;
  }
  item.value = to / from;
  item.stamp = stamp;
  return item;
}

export class AlertService {
  // One serialized queue for edits and deliveries. A later edit must not undo a check.
  private static tail: Promise<void> = Promise.resolve();

  private static run(job: () => Promise<string>): Promise<string> {
    const op = AlertService.tail.then(job).catch((): string => {
      AppStorage.setOrCreate<boolean>('app_write_failed', true);
      return 'error';
    });
    AlertService.tail = op.then((): void => {});
    return op;
  }

  private static read(ctx: common.Context): AlertItem[] {
    let raw: string;
    try {
      const pref = preferences.getPreferencesSync(ctx, { name: PREFS_NAME });
      raw = pref.getSync(ALERTS, '[]') as string;
    } catch {
      throw new Error('Cannot read alerts');
    }
    const data = JSON.parse(raw) as AlertItem[];
    if (!Array.isArray(data) || data.length > LIMIT) {
      throw new Error('Invalid alert list');
    }
    return data.filter((item: AlertItem) => acceptable(item));
  }

  static list(ctx: common.Context): AlertItem[] {
    try {
      return AlertService.read(ctx);
    } catch {
      AppStorage.setOrCreate<boolean>('app_write_failed', true);
      return [];
    }
  }

  private static async save(ctx: common.Context, items: AlertItem[]): Promise<void> {
    let pref: preferences.Preferences;
    let before: string;
    try {
      pref = preferences.getPreferencesSync(ctx, { name: PREFS_NAME });
      before = pref.getSync(ALERTS, '[]') as string;
    } catch {
      throw new Error('Cannot read alerts');
    }
    try {
      pref.putSync(ALERTS, JSON.stringify(items));
      await pref.flush();
    } catch {
      // Other calls read the same in-memory cache even when a disk write fails.
      try {
        pref.putSync(ALERTS, before);
      } catch {
        throw new Error('Cannot restore previous alerts');
      }
      throw new Error('Alert storage unavailable');
    }
    const revision = AppStorage.get<number>('app_alert_revision') ?? 0;
    AppStorage.setOrCreate<number>('app_alert_revision', revision + 1);
  }

  static baseline(base: string, target: string): AlertItem | null {
    try {
      return sample(base, target, JSON.parse(AppStorage.get<string>('app_rates_json') ?? '{}') as Record<string, number>,
        JSON.parse(AppStorage.get<string>('app_rate_dates') ?? '{}') as Record<string, string>,
        AppStorage.get<number>('app_rate_ts') ?? 0);
    } catch {
      return null;
    }
  }

  // Never call this from the refresh path. Only creation and manual retry ask for permission.
  private static async authorize(ctx: common.UIAbilityContext): Promise<boolean> {
    if (!allowed()) {
      return false;
    }
    try {
      if (!await notificationManager.isNotificationEnabled()) {
        await notificationManager.requestEnableNotification(ctx);
      }
      return await notificationManager.isNotificationEnabled();
    } catch {
      return false;
    }
  }

  static async add(ctx: common.UIAbilityContext, base: string, target: string,
    rise: boolean, limit: string): Promise<string> {
    if (!validThreshold(limit) || !getCurrency(base) || !getCurrency(target) || base === target) {
      return 'invalid';
    }
    const before = AlertService.baseline(base, target);
    if (!before) {
      return 'refresh';
    }
    if (reached(before.value, rise, limit)) {
      return 'reached';
    }
    if (!await AlertService.authorize(ctx)) {
      return 'denied';
    }
    return AlertService.run(async (): Promise<string> => {
      const items = AlertService.read(ctx);
      if (items.length >= LIMIT) {
        return 'full';
      }
      if (items.some((r: AlertItem) => r.status === 'active' && r.base === base && r.target === target &&
        r.rise === rise && Number(r.limit) === Number(limit))) {
        return 'exists';
      }
      const item = AlertService.baseline(base, target);
      if (!item) {
        return 'refresh';
      }
      if (reached(item.value, rise, limit)) {
        return 'reached';
      }
      item.id = 1 + (Date.now() % 2000000000);
      while (items.some((r: AlertItem) => r.id === item.id)) {
        item.id++;
      }
      item.rise = rise;
      item.limit = limit;
      item.stamp = Date.now();
      items.unshift(item);
      await AlertService.save(ctx, items);
      return 'ok';
    });
  }

  static remove(ctx: common.Context, id: number): Promise<string> {
    return AlertService.run(async (): Promise<string> => {
      const items = AlertService.read(ctx);
      const rest = items.filter((r: AlertItem) => r.id !== id);
      if (rest.length !== items.length) {
        await AlertService.save(ctx, rest);
      }
      return 'ok';
    });
  }

  private static async publish(item: AlertItem): Promise<boolean> {
    try {
      if (item.status !== 'pending' || !allowed() || !await notificationManager.isNotificationEnabled() || !allowed()) {
        return false;
      }
      const english = AppStorage.get<boolean>('app_use_english') === true;
      const direction = item.rise ? ' ≥ ' : ' ≤ ';
      const quote = item.base + '/' + item.target + '  ' + Number(item.value.toPrecision(15)).toString();
      const request: notificationManager.NotificationRequest = {
        id: item.id,
        label: 'ratehub',
        isAlertOnce: true,
        notificationSlotType: notificationManager.SlotType.SERVICE_INFORMATION,
        distributedOption: { isDistributed: false },
        content: {
          notificationContentType: notificationManager.ContentType.NOTIFICATION_CONTENT_BASIC_TEXT,
          normal: {
            title: english ? 'Reference rate alert' : '参考汇率到价提醒',
            text: quote + direction + item.limit + '  ·  ' + alertDate(item)
          }
        }
      };
      await notificationManager.publish(request);
      return true;
    } catch {
      return false;
    }
  }

  static async retry(ctx: common.UIAbilityContext, id: number): Promise<string> {
    if (!await AlertService.authorize(ctx)) {
      return 'denied';
    }
    return AlertService.run(async (): Promise<string> => {
      const rows = AlertService.read(ctx);
      const item = rows.find((r: AlertItem) => r.id === id);
      if (!item || item.status !== 'pending' || !await AlertService.publish(item)) {
        return 'pending';
      }
      item.status = 'sent';
      await AlertService.save(ctx, rows);
      return 'ok';
    });
  }

  /** Called immediately after publishing a successful, consented network response to AppStorage. */
  static async check(ctx: common.Context, rates: Record<string, number>, dates: Record<string, string>,
    timestamp: number): Promise<void> {
    if (!live(timestamp)) {
      return;
    }
    await AlertService.run(async (): Promise<string> => {
      const items = AlertService.read(ctx);
      const hits: AlertItem[] = [];
      let changed = false;
      for (const item of items) {
        if (item.status !== 'active' || timestamp <= item.stamp) {
          continue;
        }
        const next = sample(item.base, item.target, rates, dates, timestamp);
        if (!next || next.fromDay <= item.fromDay || next.toDay <= item.toDay) {
          continue;
        }
        if (!reached(item.value, item.rise, item.limit) && reached(next.value, item.rise, item.limit)) {
          item.status = 'pending';
          hits.push(item);
        }
        item.stamp = next.stamp;
        item.fromDay = next.fromDay;
        item.toDay = next.toDay;
        item.value = next.value;
        changed = true;
      }
      if (!changed || !live(timestamp)) {
        return 'ok';
      }
      // Write a visible record before calling the OS. Never auto-resend an ambiguous delivery after a crash.
      await AlertService.save(ctx, items);
      for (const item of hits) {
        if (live(timestamp) && await AlertService.publish(item)) {
          item.status = 'sent';
          await AlertService.save(ctx, items);
        }
      }
      return 'ok';
    });
  }
}
