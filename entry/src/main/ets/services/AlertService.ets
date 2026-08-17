/**
 * 汇率提醒服务（高级功能 · 到价提醒）
 *
 * 说明：
 *  - 提醒数据仅存本地（preferences），一对一触发后自动删除。
 *  - 触发方式：应用前台运行时，随「汇率刷新/每分钟检查」校验当前汇率是否到达目标价，
 *    命中后发本地通知 + 弹提示。（后台推送需企业资质的 Push Kit，预留 TODO）
 */
import { common } from '@kit.AbilityKit';
import { notificationManager } from '@kit.NotificationKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { SettingsService } from './SettingsService';
import { PrefKeys } from '../common/Constants';

/** 单条到价提醒 */
export class AlertItem {
  base: string = 'USD';      // 基准货币
  target: string = 'CNY';    // 目标货币
  rate: number = 0;          // 目标汇率（1 base = rate target）
  direction: string = 'above'; // 'above' 涨到（当前价 >= 目标价）/ 'below' 跌到（当前价 <= 目标价）
}

export class AlertService {
  /** 读取全部提醒 */
  static async list(context: common.Context): Promise<AlertItem[]> {
    const json = await SettingsService.getString(context, PrefKeys.ALERTS, '[]');
    try {
      const arr = JSON.parse(json) as Record<string, Object>[];
      const result: AlertItem[] = [];
      for (let i = 0; i < arr.length; i++) {
        const item = new AlertItem();
        item.base = (arr[i]['base'] as string) ?? 'USD';
        item.target = (arr[i]['target'] as string) ?? 'CNY';
        item.rate = (arr[i]['rate'] as number) ?? 0;
        item.direction = (arr[i]['direction'] as string) ?? 'above';
        if (item.target && item.rate > 0) {
          result.push(item);
        }
      }
      return result;
    } catch (e) {
      console.error(`[Alert] list parse failed: ${JSON.stringify(e)}`);
      return [];
    }
  }

  /** 新增提醒 */
  static async add(context: common.Context, item: AlertItem): Promise<void> {
    const list = await AlertService.list(context);
    list.push(item);
    const arr: Record<string, Object>[] = [];
    for (let i = 0; i < list.length; i++) {
      arr.push({
        'base': list[i].base,
        'target': list[i].target,
        'rate': list[i].rate,
        'direction': list[i].direction,
      });
    }
    await SettingsService.putString(context, PrefKeys.ALERTS, JSON.stringify(arr));
  }

  /** 删除提醒（按索引） */
  static async removeAt(context: common.Context, index: number): Promise<void> {
    const list = await AlertService.list(context);
    if (index >= 0 && index < list.length) {
      list.splice(index, 1);
    }
    const arr: Record<string, Object>[] = [];
    for (let i = 0; i < list.length; i++) {
      arr.push({
        'base': list[i].base,
        'target': list[i].target,
        'rate': list[i].rate,
        'direction': list[i].direction,
      });
    }
    await SettingsService.putString(context, PrefKeys.ALERTS, JSON.stringify(arr));
  }

  /**
   * 检查当前汇率是否触发提醒（应用前台时调用，随刷新/定时器运行）。
   * 返回触发的提醒列表（已触发项会从存储中删除）。
   */
  static async check(context: common.Context, rates: Record<string, number>): Promise<AlertItem[]> {
    if (!rates || Object.keys(rates).length === 0) {
      return [];
    }
    const list = await AlertService.list(context);
    const triggered: AlertItem[] = [];
    const remain: AlertItem[] = [];
    for (let i = 0; i < list.length; i++) {
      const item = list[i];
      const rFrom = item.base === 'USD' ? 1 : rates[item.base];
      const rTo = item.target === 'USD' ? 1 : rates[item.target];
      if (!rFrom || !rTo) {
        remain.push(item);
        continue;
      }
      const current = rTo / rFrom;
      const hit = item.direction === 'above' ? current >= item.rate : current <= item.rate;
      if (hit) {
        triggered.push(item);
      } else {
        remain.push(item);
      }
    }
    // 落盘剩余项
    const arr: Record<string, Object>[] = [];
    for (let i = 0; i < remain.length; i++) {
      arr.push({
        'base': remain[i].base,
        'target': remain[i].target,
        'rate': remain[i].rate,
        'direction': remain[i].direction,
      });
    }
    await SettingsService.putString(context, PrefKeys.ALERTS, JSON.stringify(arr));

    // 触发的提醒发本地通知
    for (let i = 0; i < triggered.length; i++) {
      AlertService.notify(context, triggered[i]);
    }
    return triggered;
  }

  private static notify(context: common.Context, item: AlertItem): void {
    try {
      notificationManager.requestEnableNotification().then(() => {
        const request: notificationManager.NotificationRequest = {
          id: 1000 + Math.floor(Math.random() * 9000),
          content: {
            notificationContentType: notificationManager.ContentType.NOTIFICATION_CONTENT_BASIC_TEXT,
            normal: {
              title: '汇率提醒',
              text: `1 ${item.base} 已达到目标价 ${item.rate} ${item.target}`,
            },
          },
        };
        notificationManager.publish(request).catch((err: BusinessError) => {
          console.warn(`[Alert] publish failed: ${JSON.stringify(err)}`);
        });
      }).catch((err: BusinessError) => {
        console.warn(`[Alert] notification permission denied: ${JSON.stringify(err)}`);
      });
    } catch (e) {
      console.warn(`[Alert] notify failed: ${JSON.stringify(e)}`);
    }
  }
}
