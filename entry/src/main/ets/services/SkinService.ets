import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';

const DEFAULT_SKIN = 'default';
const SKINS: string[] = [DEFAULT_SKIN, 'glass', 'celadon', 'sunset'];
const KEY = 'selection';

function storeFor(ctx: common.Context): preferences.Preferences {
  try {
    return preferences.getPreferencesSync(ctx, { name: 'ratehub_local_skin_v1' });
  } catch {
    throw new Error('Appearance storage unavailable');
  }
}

function readSkin(store: preferences.Preferences): string {
  try {
    const value = store.getSync(KEY, DEFAULT_SKIN);
    return typeof value === 'string' && SKINS.includes(value) ? value : DEFAULT_SKIN;
  } catch {
    // A read failure must not turn into a write of a guessed previous value.
    throw new Error('Appearance preference unavailable');
  }
}

function writeSkin(store: preferences.Preferences, id: string): void {
  try {
    if (id === DEFAULT_SKIN) {
      store.deleteSync(KEY);
    } else {
      store.putSync(KEY, id);
    }
  } catch {
    throw new Error('Cannot update appearance preference');
  }
}

function applySkin(id: string): void {
  if (AppStorage.get<string>('app_skin') !== id) {
    AppStorage.setOrCreate<string>('app_skin', id);
  }
}

export class SkinService {
  private static saving: boolean = false;
  private static tail: Promise<void> = Promise.resolve();

  static sync(ctx: common.Context): void {
    // A foreground event during flush must not reveal an uncommitted preference.
    if (SkinService.saving) {
      return;
    }
    try {
      applySkin(readSkin(storeFor(ctx)));
    } catch {
      applySkin(DEFAULT_SKIN);
    }
  }

  static select(ctx: common.Context, id: string): Promise<boolean> {
    if (!SKINS.includes(id)) {
      return Promise.resolve(false);
    }
    const operation = SkinService.tail.then(async (): Promise<boolean> => {
      const store = storeFor(ctx);
      const previous = readSkin(store);
      let saved = false;
      SkinService.saving = true;
      try {
        writeSkin(store, id);
        await store.flush();
        saved = true;
      } finally {
        SkinService.saving = false;
        // Restore the in-memory cache if writing the preference failed.
        if (!saved) {
          writeSkin(store, previous);
        }
      }
      applySkin(id);
      return true;
    }).catch((): boolean => {
      AppStorage.setOrCreate<boolean>('app_write_failed', true);
      return false;
    });
    SkinService.tail = operation.then((): void => {});
    return operation;
  }
}
