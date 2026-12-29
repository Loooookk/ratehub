export const PREFS_NAME: string = 'ratehub_prefs';

export class PrefKeys {
  static readonly THEME: string = 'theme_mode';
  static readonly SELECTED: string = 'selected_currencies';
  static readonly BASE: string = 'base_currency';
  static readonly RATE_CACHE: string = 'rate_cache';
  static readonly REFRESH_INTERVAL: string = 'refresh_interval_min';
  static readonly AUTO_REFRESH: string = 'auto_refresh';
  // Network access requires an explicit choice for quotes.
  static readonly NETWORK_CHOICE: string = 'quotes_consent_v1';
  static readonly LANG: string = 'lang_mode';
}

export class ThemeMode {
  static readonly SYSTEM: string = 'system';
  static readonly LIGHT: string = 'light';
  static readonly DARK: string = 'dark';
}

export class LangMode {
  static readonly SYSTEM: string = 'system';
  static readonly ZH: string = 'zh';
  static readonly EN: string = 'en';
}

export class RateSources {
  static readonly PRIMARY: string = 'https://api.frankfurter.dev/v2/rates?base=USD';
  static readonly FALLBACK: string = 'https://open.er-api.com/v6/latest/USD';
  static readonly HISTORY_PREFIX: string = 'https://api.frankfurter.dev/v2/rates';
}

export const HTTP_TIMEOUT_MS: number = 8000;
export const DEFAULT_REFRESH_MIN: number = 360;
export const REFRESH_OPTIONS: number[] = [60, 180, 360, 720, 1440];
export const APP_VERSION: string = '1.0.0';
// Only display a verified filing number. Leave empty for internal builds.
export const FILING_NUMBER: string = '';
