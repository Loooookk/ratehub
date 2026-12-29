/** Values in vp, measured after system bars, keyboard, navigation and fold zones. */
export function useColumns(width: number): boolean {
  return width >= 680;
}

export function leftColumn(width: number): number {
  if (!useColumns(width)) {
    return 0;
  }
  return Math.min(480, Math.max(304, Math.round(width * 0.42)));
}

export function useShortHeader(height: number): boolean {
  return height > 0 && height < 420;
}

/** Match the top list item when the input card moves out of or into the list. */
export function resultAnchor(first: number, fromColumns: boolean, toColumns: boolean, currencies: number): number {
  if (first <= 0 || currencies < 2) {
    return 0;
  }
  const delta = fromColumns === toColumns ? 0 : (toColumns ? -1 : 1);
  const last = currencies - (toColumns ? 1 : 0);
  return Math.max(0, Math.min(last, first + delta));
}

export function plotHeight(available: number): number {
  return Math.max(88, Math.min(240, Math.round(available * 0.34)));
}
