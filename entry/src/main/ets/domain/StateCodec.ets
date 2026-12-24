/**
 * 智宿联动 LinkLab —— 存档编解码与校验（纯函数，可单元测试）
 * 负责把 AppState 序列化为 JSON，并在读取时执行结构/范围校验，
 * 校验失败时回退默认数据并携带可展示的告警信息。
 */

import {
  AppState,
  STATE_VERSION,
  cloneDevices,
  cloneEnv,
  cloneLogs,
  cloneRules,
  cloneScenarios,
  createDefaultState
} from './Models';
import { validateEnv, validateRules } from './RuleEngine';

export interface ParseResult {
  ok: boolean;
  restored: boolean;
  state: AppState;
  warning: string;
}

export function serializeState(state: AppState): string {
  return JSON.stringify(state);
}

function checkStateShape(data: AppState): string[] {
  const errors: string[] = [];
  if (data === null || data === undefined) {
    errors.push('存档内容为空');
    return errors;
  }
  if (data.version !== STATE_VERSION) {
    errors.push('存档版本不兼容（期望 v' + STATE_VERSION + '）');
    return errors;
  }
  if (data.env === null || data.env === undefined) {
    errors.push('缺少环境数据');
    return errors;
  }
  for (const err of validateEnv(data.env)) {
    errors.push('环境数据非法：' + err);
  }
  if (!Array.isArray(data.rules)) {
    errors.push('缺少规则列表');
    return errors;
  }
  if (!Array.isArray(data.devices)) {
    errors.push('缺少设备列表');
    return errors;
  }
  if (data.devices.length !== 4) {
    errors.push('设备数量应为 4');
  } else {
    const ids: string[] = [];
    for (const d of data.devices) {
      if (d === null || d === undefined || d.id === undefined) {
        errors.push('设备数据不完整');
        continue;
      }
      ids.push(d.id);
    }
    const required: string[] = ['ac', 'light', 'curtain', 'purifier'];
    for (const id of required) {
      if (ids.indexOf(id) < 0) {
        errors.push('缺少设备：' + id);
      }
    }
  }
  for (const err of validateRules(data.rules)) {
    errors.push(err);
  }
  if (!Array.isArray(data.scenarios)) {
    errors.push('缺少场景列表');
  } else {
    for (const s of data.scenarios) {
      if (s === null || s === undefined || s.env === null || s.env === undefined) {
        errors.push('场景数据不完整');
        continue;
      }
      for (const err of validateEnv(s.env)) {
        errors.push('场景「' + s.name + '」环境非法：' + err);
      }
    }
  }
  if (!Array.isArray(data.logs)) {
    errors.push('缺少执行记录列表');
  }
  return errors;
}

function normalizeState(data: AppState): AppState {
  return {
    version: STATE_VERSION,
    env: cloneEnv(data.env),
    devices: cloneDevices(data.devices),
    rules: cloneRules(data.rules),
    logs: cloneLogs(data.logs),
    scenarios: cloneScenarios(data.scenarios)
  };
}

/**
 * 解析本地存档。
 * - raw 为空字符串：视为首次安装，返回默认数据（restored=false，无告警）
 * - 解析或校验失败：返回默认数据（ok=false，warning 说明原因）
 * - 成功：返回归一化后的状态（restored=true）
 */
export function parseState(raw: string): ParseResult {
  if (raw === null || raw === undefined || raw.length === 0) {
    return {
      ok: true,
      restored: false,
      state: createDefaultState(),
      warning: ''
    };
  }
  try {
    const data: AppState = JSON.parse(raw) as AppState;
    const errors: string[] = checkStateShape(data);
    if (errors.length > 0) {
      return {
        ok: false,
        restored: false,
        state: createDefaultState(),
        warning: '本地存档校验失败，已恢复默认数据（' + errors[0] + '）'
      };
    }
    return {
      ok: true,
      restored: true,
      state: normalizeState(data),
      warning: ''
    };
  } catch (e) {
    return {
      ok: false,
      restored: false,
      state: createDefaultState(),
      warning: '本地存档解析失败，已恢复默认数据'
    };
  }
}
