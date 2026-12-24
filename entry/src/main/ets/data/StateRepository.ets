/**
 * 智宿联动 LinkLab —— Preferences 持久化仓库
 * 业务数据统一以 JSON 字符串保存到 Preferences（linklab_store / app_state_v1），
 * 每次状态变更后 put + flush，应用重启时在 Index.aboutToAppear 中 load 恢复。
 */

import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
import { AppState, createDefaultState } from '../domain/Models';
import { parseState, serializeState } from '../domain/StateCodec';

const STORE_NAME: string = 'linklab_store';
const STATE_KEY: string = 'app_state_v1';

export interface LoadResult {
  state: AppState;
  restored: boolean;
  warning: string;
}

export class StateRepository {
  static async load(context: common.UIAbilityContext): Promise<LoadResult> {
    try {
      const store: preferences.Preferences = await preferences.getPreferences(context, { name: STORE_NAME });
      const value: preferences.ValueType = await store.get(STATE_KEY, '');
      const raw: string = typeof value === 'string' ? value : '';
      const parsed = parseState(raw);
      return {
        state: parsed.state,
        restored: parsed.restored,
        warning: parsed.warning
      };
    } catch (e) {
      return {
        state: createDefaultState(),
        restored: false,
        warning: '读取本地存档失败，已使用默认数据'
      };
    }
  }

  static async save(context: common.UIAbilityContext, state: AppState): Promise<boolean> {
    try {
      const store: preferences.Preferences = await preferences.getPreferences(context, { name: STORE_NAME });
      await store.put(STATE_KEY, serializeState(state));
      await store.flush();
      return true;
    } catch (e) {
      return false;
    }
  }

  static async clear(context: common.UIAbilityContext): Promise<boolean> {
    try {
      const store: preferences.Preferences = await preferences.getPreferences(context, { name: STORE_NAME });
      await store.delete(STATE_KEY);
      await store.flush();
      return true;
    } catch (e) {
      return false;
    }
  }
}
