import { DEFAULT_SELECTED, getCurrency } from './Currency';

export class Selection {
  base: string = 'USD';
  codes: string[] = [];

  static restore(json: string, savedBase: string): Selection {
    const result = new Selection();
    try {
      const codes = JSON.parse(json || '[]') as string[];
      if (Array.isArray(codes)) {
        codes.forEach((code: string) => {
          if (typeof code === 'string' && getCurrency(code) && !result.codes.includes(code)) {
            result.codes.push(code);
          }
        });
      }
    } catch {
      result.codes = [];
    }
    if (result.codes.length === 0) {
      result.codes = [...DEFAULT_SELECTED];
    }
    result.base = result.codes.includes(savedBase) ? savedBase : result.codes[0];
    if (result.codes.length === 1) {
      result.codes.push(result.base === 'USD' ? 'CNY' : 'USD');
    }
    return result;
  }
}
