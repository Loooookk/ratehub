import { isValidAmountInput } from './Currency';

/** Only accept a complete number. Never strip arbitrary non-digits or round the pasted amount. */
export function pastedAmount(text: string): string {
  const value = text.trim();
  if (!value || value === '.') {
    return '';
  }
  if (value.includes(',') && !/^[0-9]{1,3}(,[0-9]{3})+(\.[0-9]*)?$/.test(value)) {
    return '';
  }
  const digits = value.replace(/,/g, '');
  return isValidAmountInput(digits) ? digits : '';
}
