/** 仅收录主源和备用源均可查询的流通货币。走势图按实际返回的有效采样判断。 */

export interface CurrencyDef {
  code: string;      // ISO 4217 代码
  zh: string;        // 中文名
  en: string;        // 英文名
  symbol: string;    // 货币符号
}

export const CURRENCIES: CurrencyDef[] = [
  { code: 'USD', zh: '美元', en: 'US Dollar', symbol: '$' },
  { code: 'EUR', zh: '欧元', en: 'Euro', symbol: '€' },
  { code: 'CNY', zh: '人民币', en: 'Chinese Yuan', symbol: '¥' },
  { code: 'JPY', zh: '日元', en: 'Japanese Yen', symbol: '¥' },
  { code: 'KRW', zh: '韩元', en: 'South Korean Won', symbol: '₩' },
  { code: 'GBP', zh: '英镑', en: 'British Pound', symbol: '£' },
  { code: 'HKD', zh: '港币', en: 'Hong Kong Dollar', symbol: 'HK$' },
  { code: 'TWD', zh: '新台币', en: 'New Taiwan Dollar', symbol: 'NT$' },
  { code: 'MOP', zh: '澳门元', en: 'Macanese Pataca', symbol: 'MOP$' },
  { code: 'SGD', zh: '新加坡元', en: 'Singapore Dollar', symbol: 'S$' },
  { code: 'MYR', zh: '马来西亚林吉特', en: 'Malaysian Ringgit', symbol: 'RM' },
  { code: 'THB', zh: '泰铢', en: 'Thai Baht', symbol: '฿' },
  { code: 'VND', zh: '越南盾', en: 'Vietnamese Dong', symbol: '₫' },
  { code: 'IDR', zh: '印尼盾', en: 'Indonesian Rupiah', symbol: 'Rp' },
  { code: 'PHP', zh: '菲律宾比索', en: 'Philippine Peso', symbol: '₱' },
  { code: 'INR', zh: '印度卢比', en: 'Indian Rupee', symbol: '₹' },
  { code: 'PKR', zh: '巴基斯坦卢比', en: 'Pakistani Rupee', symbol: '₨' },
  { code: 'BDT', zh: '孟加拉塔卡', en: 'Bangladeshi Taka', symbol: '৳' },
  { code: 'LKR', zh: '斯里兰卡卢比', en: 'Sri Lankan Rupee', symbol: 'Rs' },
  { code: 'NPR', zh: '尼泊尔卢比', en: 'Nepalese Rupee', symbol: 'Rs' },
  { code: 'KZT', zh: '哈萨克斯坦坚戈', en: 'Kazakhstani Tenge', symbol: '₸' },
  { code: 'UAH', zh: '乌克兰格里夫纳', en: 'Ukrainian Hryvnia', symbol: '₴' },
  { code: 'AUD', zh: '澳大利亚元', en: 'Australian Dollar', symbol: 'A$' },
  { code: 'NZD', zh: '新西兰元', en: 'New Zealand Dollar', symbol: 'NZ$' },
  { code: 'CAD', zh: '加拿大元', en: 'Canadian Dollar', symbol: 'C$' },
  { code: 'CHF', zh: '瑞士法郎', en: 'Swiss Franc', symbol: 'Fr' },
  { code: 'SEK', zh: '瑞典克朗', en: 'Swedish Krona', symbol: 'kr' },
  { code: 'NOK', zh: '挪威克朗', en: 'Norwegian Krone', symbol: 'kr' },
  { code: 'DKK', zh: '丹麦克朗', en: 'Danish Krone', symbol: 'kr' },
  { code: 'ISK', zh: '冰岛克朗', en: 'Icelandic Krona', symbol: 'kr' },
  { code: 'PLN', zh: '波兰兹罗提', en: 'Polish Zloty', symbol: 'zł' },
  { code: 'CZK', zh: '捷克克朗', en: 'Czech Koruna', symbol: 'Kč' },
  { code: 'HUF', zh: '匈牙利福林', en: 'Hungarian Forint', symbol: 'Ft' },
  { code: 'RON', zh: '罗马尼亚列伊', en: 'Romanian Leu', symbol: 'lei' },

  { code: 'RUB', zh: '俄罗斯卢布', en: 'Russian Ruble', symbol: '₽' },
  { code: 'TRY', zh: '土耳其里拉', en: 'Turkish Lira', symbol: '₺' },
  { code: 'ILS', zh: '以色列新谢克尔', en: 'Israeli New Shekel', symbol: '₪' },
  { code: 'AED', zh: '阿联酋迪拉姆', en: 'UAE Dirham', symbol: 'د.إ' },
  { code: 'SAR', zh: '沙特里亚尔', en: 'Saudi Riyal', symbol: '﷼' },
  { code: 'KWD', zh: '科威特第纳尔', en: 'Kuwaiti Dinar', symbol: 'د.ك' },
  { code: 'QAR', zh: '卡塔尔里亚尔', en: 'Qatari Riyal', symbol: 'ر.ق' },
  { code: 'ZAR', zh: '南非兰特', en: 'South African Rand', symbol: 'R' },
  { code: 'MXN', zh: '墨西哥比索', en: 'Mexican Peso', symbol: 'Mex$' },
  { code: 'BRL', zh: '巴西雷亚尔', en: 'Brazilian Real', symbol: 'R$' },
  { code: 'ARS', zh: '阿根廷比索', en: 'Argentine Peso', symbol: 'ARS$' },
  { code: 'CLP', zh: '智利比索', en: 'Chilean Peso', symbol: 'CLP$' },
  { code: 'COP', zh: '哥伦比亚比索', en: 'Colombian Peso', symbol: 'COP$' },
  { code: 'PEN', zh: '秘鲁索尔', en: 'Peruvian Sol', symbol: 'S/' },
  { code: 'EGP', zh: '埃及镑', en: 'Egyptian Pound', symbol: 'E£' },
  { code: 'NGN', zh: '尼日利亚奈拉', en: 'Nigerian Naira', symbol: '₦' },
  { code: 'MNT', zh: '蒙古图格里克', en: 'Mongolian Tugrik', symbol: '₮' },
  { code: 'GEL', zh: '格鲁吉亚拉里', en: 'Georgian Lari', symbol: '₾' },
];

/** 默认已选货币 */
export const DEFAULT_SELECTED: string[] = ['USD', 'CNY', 'KRW', 'JPY', 'EUR', 'GBP', 'HKD', 'SGD'];

export function getCurrency(code: string): CurrencyDef | undefined {
  return CURRENCIES.find(c => c.code === code);
}

/** 允许输入过程中的空串、单独小数点和末尾小数点。不得自动截短金额。 */
export function isValidAmountInput(value: string): boolean {
  if (!/^\d{0,12}(?:\.\d{0,6})?$/.test(value)) {
    return false;
  }
  return value.replace('.', '').replace(/^0+/, '').length <= 15;
}

/** 十进制系数和小数位。将 API 的数值按最短十进制字符串读取，支持指数形式。 */
class Decimal {
  coefficient: bigint;
  scale: number;

  constructor(value: string) {
    const parts = value.split('e');
    const mantissa = parts[0].split('.');
    const fraction = mantissa.length > 1 ? mantissa[1] : '';
    this.coefficient = BigInt(mantissa[0] + fraction);
    this.scale = fraction.length - (parts.length > 1 ? Number(parts[1]) : 0);
  }
}

function powerOfTen(n: number): bigint {
  return BigInt('1' + '0'.repeat(n));
}

/** 先按十进制将金额和两条报价写成整数比，最后一次性四舍五入到显示位数。 */
function decimalAmount(amount: string, from: number, to: number): string {
  const input = new Decimal(amount);
  const base = new Decimal(from.toString());
  const target = new Decimal(to.toString());
  const shift = base.scale - input.scale - target.scale;
  const numerator = input.coefficient * target.coefficient * powerOfTen(Math.max(0, shift));
  const denominator = base.coefficient * powerOfTen(Math.max(0, -shift));

  // 金额满 1 时保留两位小数，小于 1 时保留四位有效数字。
  let digits = 2;
  if (numerator > 0n && numerator < denominator) {
    digits = 4;
    let scaled = numerator * 10n;
    while (scaled < denominator && digits < 16) {
      scaled *= 10n;
      digits++;
    }
  }
  const rounded = (numerator * powerOfTen(digits) + denominator / 2n) / denominator;
  if (rounded === 0n && numerator > 0n) {
    return '<0.0000000000000001';
  }
  const roundedText = rounded.toString().padStart(digits + 1, '0');
  const integer = roundedText.slice(0, -digits).replace(/\B(?=(\d{3})+(?!\d))/g, ',');
  return integer + '.' + roundedText.slice(-digits);
}

export function formatConversion(amount: string, from: number, to: number): string {
  if (!isValidAmountInput(amount) || amount === '' || amount === '.' ||
    !Number.isFinite(from) || !Number.isFinite(to) || from <= 0 || to <= 0) {
    return '--';
  }
  return decimalAmount(amount, from, to);
}

export function formatAmount(v: number): string {
  if (!Number.isFinite(v)) {
    return '--';
  }
  return (v < 0 ? '-' : '') + decimalAmount(Math.abs(v).toString(), 1, 1);
}

/** 更新时间显示：今天显示 HH:MM，更早显示日期与时间，跨年显示年份 */
export function formatUpdateTime(ts: number): string {
  if (!Number.isFinite(ts) || ts <= 0 || ts > 8640000000000000) {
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
  const year = d.getFullYear() === now.getFullYear() ? '' : `${d.getFullYear()}-`;
  return `${year}${pad(d.getMonth() + 1)}-${pad(d.getDate())} ${pad(d.getHours())}:${pad(d.getMinutes())}`;
}

/** 小额单价按有效位显示，避免汇率被显示为零。 */
export function formatRate(v: number): string {
  if (!Number.isFinite(v) || v <= 0) {
    return '--';
  }
  if (v < 1) {
    return v.toPrecision(5);
  }
  return v >= 100 ? v.toFixed(2) : v.toFixed(4);
}
