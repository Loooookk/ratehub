/**
 * 汇率通 · 货币数据模型
 * 覆盖约 50 种常用货币；core=true 表示属于 ECB 核心货币集（frankfurter 可覆盖），
 * 其余货币由 open.er-api 提供。
 */

export interface CurrencyDef {
  code: string;      // ISO 4217 代码
  zh: string;        // 中文名
  en: string;        // 英文名
  flag: string;      // 旗帜 emoji
  symbol: string;    // 货币符号
  core: boolean;     // 是否 ECB 核心货币
}

export const CURRENCIES: CurrencyDef[] = [
  { code: 'USD', zh: '美元', en: 'US Dollar', flag: '🇺🇸', symbol: '$', core: true },
  { code: 'EUR', zh: '欧元', en: 'Euro', flag: '🇪🇺', symbol: '€', core: true },
  { code: 'CNY', zh: '人民币', en: 'Chinese Yuan', flag: '🇨🇳', symbol: '¥', core: true },
  { code: 'JPY', zh: '日元', en: 'Japanese Yen', flag: '🇯🇵', symbol: '¥', core: true },
  { code: 'KRW', zh: '韩元', en: 'South Korean Won', flag: '🇰🇷', symbol: '₩', core: true },
  { code: 'GBP', zh: '英镑', en: 'British Pound', flag: '🇬🇧', symbol: '£', core: true },
  { code: 'HKD', zh: '港币', en: 'Hong Kong Dollar', flag: '🇭🇰', symbol: 'HK$', core: true },
  { code: 'TWD', zh: '新台币', en: 'New Taiwan Dollar', flag: '🇹🇼', symbol: 'NT$', core: false },
  { code: 'MOP', zh: '澳门元', en: 'Macanese Pataca', flag: '🇲🇴', symbol: 'MOP$', core: false },
  { code: 'SGD', zh: '新加坡元', en: 'Singapore Dollar', flag: '🇸🇬', symbol: 'S$', core: true },
  { code: 'MYR', zh: '马来西亚林吉特', en: 'Malaysian Ringgit', flag: '🇲🇾', symbol: 'RM', core: true },
  { code: 'THB', zh: '泰铢', en: 'Thai Baht', flag: '🇹🇭', symbol: '฿', core: true },
  { code: 'VND', zh: '越南盾', en: 'Vietnamese Dong', flag: '🇻🇳', symbol: '₫', core: false },
  { code: 'IDR', zh: '印尼盾', en: 'Indonesian Rupiah', flag: '🇮🇩', symbol: 'Rp', core: true },
  { code: 'PHP', zh: '菲律宾比索', en: 'Philippine Peso', flag: '🇵🇭', symbol: '₱', core: true },
  { code: 'INR', zh: '印度卢比', en: 'Indian Rupee', flag: '🇮🇳', symbol: '₹', core: true },
  { code: 'PKR', zh: '巴基斯坦卢比', en: 'Pakistani Rupee', flag: '🇵🇰', symbol: '₨', core: false },
  { code: 'BDT', zh: '孟加拉塔卡', en: 'Bangladeshi Taka', flag: '🇧🇩', symbol: '৳', core: false },
  { code: 'LKR', zh: '斯里兰卡卢比', en: 'Sri Lankan Rupee', flag: '🇱🇰', symbol: 'Rs', core: false },
  { code: 'NPR', zh: '尼泊尔卢比', en: 'Nepalese Rupee', flag: '🇳🇵', symbol: 'Rs', core: false },
  { code: 'KZT', zh: '哈萨克斯坦坚戈', en: 'Kazakhstani Tenge', flag: '🇰🇿', symbol: '₸', core: false },
  { code: 'UAH', zh: '乌克兰格里夫纳', en: 'Ukrainian Hryvnia', flag: '🇺🇦', symbol: '₴', core: false },
  { code: 'AUD', zh: '澳大利亚元', en: 'Australian Dollar', flag: '🇦🇺', symbol: 'A$', core: true },
  { code: 'NZD', zh: '新西兰元', en: 'New Zealand Dollar', flag: '🇳🇿', symbol: 'NZ$', core: true },
  { code: 'CAD', zh: '加拿大元', en: 'Canadian Dollar', flag: '🇨🇦', symbol: 'C$', core: true },
  { code: 'CHF', zh: '瑞士法郎', en: 'Swiss Franc', flag: '🇨🇭', symbol: 'Fr', core: true },
  { code: 'SEK', zh: '瑞典克朗', en: 'Swedish Krona', flag: '🇸🇪', symbol: 'kr', core: true },
  { code: 'NOK', zh: '挪威克朗', en: 'Norwegian Krone', flag: '🇳🇴', symbol: 'kr', core: true },
  { code: 'DKK', zh: '丹麦克朗', en: 'Danish Krone', flag: '🇩🇰', symbol: 'kr', core: true },
  { code: 'ISK', zh: '冰岛克朗', en: 'Icelandic Krona', flag: '🇮🇸', symbol: 'kr', core: true },
  { code: 'PLN', zh: '波兰兹罗提', en: 'Polish Zloty', flag: '🇵🇱', symbol: 'zł', core: true },
  { code: 'CZK', zh: '捷克克朗', en: 'Czech Koruna', flag: '🇨🇿', symbol: 'Kč', core: true },
  { code: 'HUF', zh: '匈牙利福林', en: 'Hungarian Forint', flag: '🇭🇺', symbol: 'Ft', core: true },
  { code: 'RON', zh: '罗马尼亚列伊', en: 'Romanian Leu', flag: '🇷🇴', symbol: 'lei', core: true },
  { code: 'BGN', zh: '保加利亚列弗', en: 'Bulgarian Lev', flag: '🇧🇬', symbol: 'лв', core: true },
  { code: 'RUB', zh: '俄罗斯卢布', en: 'Russian Ruble', flag: '🇷🇺', symbol: '₽', core: true },
  { code: 'TRY', zh: '土耳其里拉', en: 'Turkish Lira', flag: '🇹🇷', symbol: '₺', core: true },
  { code: 'ILS', zh: '以色列新谢克尔', en: 'Israeli New Shekel', flag: '🇮🇱', symbol: '₪', core: true },
  { code: 'AED', zh: '阿联酋迪拉姆', en: 'UAE Dirham', flag: '🇦🇪', symbol: 'د.إ', core: false },
  { code: 'SAR', zh: '沙特里亚尔', en: 'Saudi Riyal', flag: '🇸🇦', symbol: '﷼', core: false },
  { code: 'KWD', zh: '科威特第纳尔', en: 'Kuwaiti Dinar', flag: '🇰🇼', symbol: 'د.ك', core: false },
  { code: 'QAR', zh: '卡塔尔里亚尔', en: 'Qatari Riyal', flag: '🇶🇦', symbol: 'ر.ق', core: false },
  { code: 'ZAR', zh: '南非兰特', en: 'South African Rand', flag: '🇿🇦', symbol: 'R', core: true },
  { code: 'MXN', zh: '墨西哥比索', en: 'Mexican Peso', flag: '🇲🇽', symbol: 'Mex$', core: true },
  { code: 'BRL', zh: '巴西雷亚尔', en: 'Brazilian Real', flag: '🇧🇷', symbol: 'R$', core: true },
  { code: 'ARS', zh: '阿根廷比索', en: 'Argentine Peso', flag: '🇦🇷', symbol: 'ARS$', core: false },
  { code: 'CLP', zh: '智利比索', en: 'Chilean Peso', flag: '🇨🇱', symbol: 'CLP$', core: false },
  { code: 'COP', zh: '哥伦比亚比索', en: 'Colombian Peso', flag: '🇨🇴', symbol: 'COP$', core: false },
  { code: 'PEN', zh: '秘鲁索尔', en: 'Peruvian Sol', flag: '🇵🇪', symbol: 'S/', core: false },
  { code: 'EGP', zh: '埃及镑', en: 'Egyptian Pound', flag: '🇪🇬', symbol: 'E£', core: false },
  { code: 'NGN', zh: '尼日利亚奈拉', en: 'Nigerian Naira', flag: '🇳🇬', symbol: '₦', core: false },
  { code: 'MNT', zh: '蒙古图格里克', en: 'Mongolian Tugrik', flag: '🇲🇳', symbol: '₮', core: false },
  { code: 'GEL', zh: '格鲁吉亚拉里', en: 'Georgian Lari', flag: '🇬🇪', symbol: '₾', core: false },
];

/** 默认已选货币（与需求示例一致：美元 → 同时看人民币、韩元等） */
export const DEFAULT_SELECTED: string[] = ['USD', 'CNY', 'KRW', 'JPY', 'EUR', 'GBP', 'HKD', 'SGD'];

export function getCurrency(code: string): CurrencyDef | undefined {
  return CURRENCIES.find(c => c.code === code);
}

/**
 * 金额格式化：自适应小数位 + 千分位
 * >= 1000 → 2 位小数；>= 1 → 2 位；>= 0.01 → 4 位；更小 → 6 位
 */
export function formatAmount(v: number): string {
  if (!isFinite(v)) {
    return '--';
  }
  const abs = Math.abs(v);
  let digits = 2;
  if (abs > 0 && abs < 0.01) {
    digits = 6;
  } else if (abs < 1) {
    digits = 4;
  }
  const fixed = v.toFixed(digits);
  const parts = fixed.split('.');
  parts[0] = parts[0].replace(/\B(?=(\d{3})+(?!\d))/g, ',');
  return parts.join('.');
}

/** 更新时间显示：今天显示 HH:MM，更早显示 MM-DD HH:MM */
export function formatUpdateTime(ts: number): string {
  if (!ts || ts <= 0) {
    return '--';
  }
  const d = new Date(ts);
  const pad = (n: number): string => (n < 10 ? `0${n}` : `${n}`);
  const now = new Date();
  const sameDay = d.getFullYear() === now.getFullYear() &&
    d.getMonth() === now.getMonth() && d.getDate() === now.getDate();
  if (sameDay) {
    return `${pad(d.getHours())}:${pad(d.getMinutes())}`;
  }
  return `${pad(d.getMonth() + 1)}-${pad(d.getDate())} ${pad(d.getHours())}:${pad(d.getMinutes())}`;
}

/** 汇率数字展示：>=100 → 2 位小数，其余 4 位 */
export function formatRate(v: number): string {
  if (!isFinite(v)) {
    return '--';
  }
  return v >= 100 ? v.toFixed(2) : v.toFixed(4);
}
