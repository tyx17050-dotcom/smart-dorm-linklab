/**
 * 智宿联动 LinkLab —— 规则引擎（纯函数，无系统依赖，可单元测试）
 *
 * 执行语义：
 * 1. 仅启用（enabled=true）的规则参与匹配；规则内多个条件为 AND 关系。
 * 2. 命中规则按优先级 priority 从高到低排序；优先级相同则规则 ID 较大者先执行。
 * 3. 同一设备属性被多条命中规则控制时，先执行（优先级更高）的规则占用该属性，
 *    后续规则对该属性的动作被跳过并记录为冲突（若请求值不同）。
 * 4. 每个动作尝试都会按顺序写入执行记录，包含执行前后值。
 */

import {
  ActionField,
  ActionOutcome,
  CompareOp,
  Condition,
  ConditionResult,
  ConflictRecord,
  DeviceId,
  DeviceState,
  EnvState,
  ExecutionLog,
  MetricKey,
  Rule,
  RuleAction,
  RuleTrace,
  clampNumber,
  cloneDevices,
  cloneEnv,
  defaultConditionValue,
  fieldMax,
  fieldMin,
  fieldsOf,
  fieldUnit,
  metricMax,
  metricMin
} from './Models';

interface TriggeredEntry {
  rule: Rule;
  trace: RuleTrace;
}

interface ClaimInfo {
  ruleId: string;
  ruleName: string;
  priority: number;
  value: number;
}

export interface RuleConflictHint {
  loserRuleId: string;
  loserRuleName: string;
  loserPriority: number;
  winnerRuleId: string;
  winnerRuleName: string;
  winnerPriority: number;
  deviceId: DeviceId;
  field: ActionField;
}

// ---------------------------------------------------------------------------
// 条件求值
// ---------------------------------------------------------------------------

export function metricValueOf(env: EnvState, metric: MetricKey): number {
  switch (metric) {
    case 'temperature':
      return env.temperature;
    case 'light':
      return env.light;
    case 'aqi':
      return env.aqi;
    default:
      return env.occupied;
  }
}

export function compareValue(actual: number, op: CompareOp, expected: number): boolean {
  switch (op) {
    case '>=':
      return actual >= expected;
    case '<=':
      return actual <= expected;
    case '>':
      return actual > expected;
    case '<':
      return actual < expected;
    case '==':
      return actual === expected;
    default:
      return actual !== expected;
  }
}

export function evaluateCondition(cond: Condition, env: EnvState): ConditionResult {
  const actual: number = metricValueOf(env, cond.metric);
  return {
    metric: cond.metric,
    operator: cond.operator,
    expected: cond.value,
    actual: actual,
    matched: compareValue(actual, cond.operator, cond.value)
  };
}

export function evaluateConditions(conditions: Condition[], env: EnvState): ConditionResult[] {
  const results: ConditionResult[] = [];
  for (const cond of conditions) {
    results.push(evaluateCondition(cond, env));
  }
  return results;
}

export function isRuleMatched(rule: Rule, env: EnvState): boolean {
  if (!rule.enabled || rule.conditions.length === 0) {
    return false;
  }
  for (const cond of rule.conditions) {
    if (!evaluateCondition(cond, env).matched) {
      return false;
    }
  }
  return true;
}

// ---------------------------------------------------------------------------
// 设备属性读写
// ---------------------------------------------------------------------------

export function readDeviceField(device: DeviceState, field: ActionField): number {
  switch (field) {
    case 'power':
      return device.power ? 1 : 0;
    case 'temperature':
      return device.temperature;
    case 'brightness':
      return device.brightness;
    case 'position':
      return device.position;
    default:
      return device.fanLevel;
  }
}

export function writeDeviceField(device: DeviceState, field: ActionField, rawValue: number): void {
  switch (field) {
    case 'power':
      device.power = rawValue !== 0;
      break;
    case 'temperature':
      device.temperature = Math.round(clampNumber(rawValue, fieldMin(device.id, field), fieldMax(device.id, field)));
      break;
    case 'brightness':
      device.brightness = Math.round(clampNumber(rawValue, fieldMin(device.id, field), fieldMax(device.id, field)));
      break;
    case 'position':
      device.position = Math.round(clampNumber(rawValue, fieldMin(device.id, field), fieldMax(device.id, field)));
      break;
    default:
      device.fanLevel = Math.round(clampNumber(rawValue, fieldMin(device.id, field), fieldMax(device.id, field)));
      break;
  }
}

function findDevice(devices: DeviceState[], id: DeviceId): DeviceState | undefined {
  for (const d of devices) {
    if (d.id === id) {
      return d;
    }
  }
  return undefined;
}

// ---------------------------------------------------------------------------
// 校验
// ---------------------------------------------------------------------------

function isValidMetric(metric: string): boolean {
  return metric === 'temperature' || metric === 'light' || metric === 'aqi' || metric === 'occupied';
}

function isValidOperator(op: string): boolean {
  return op === '>=' || op === '<=' || op === '>' || op === '<' || op === '==' || op === '!=';
}

function isValidDeviceId(id: string): boolean {
  return id === 'ac' || id === 'light' || id === 'curtain' || id === 'purifier';
}

export function validateEnv(env: EnvState): string[] {
  const errors: string[] = [];
  if (!Number.isFinite(env.temperature) || env.temperature < metricMin('temperature') || env.temperature > metricMax('temperature')) {
    errors.push('温度需在 10~40°C 之间');
  }
  if (!Number.isFinite(env.light) || env.light < 0 || env.light > 1000) {
    errors.push('光照需在 0~1000 lx 之间');
  }
  if (!Number.isFinite(env.aqi) || env.aqi < 0 || env.aqi > 300) {
    errors.push('AQI 需在 0~300 之间');
  }
  if (env.occupied !== 0 && env.occupied !== 1) {
    errors.push('有人状态只能为 0 或 1');
  }
  return errors;
}

export function validateRule(rule: Rule): string[] {
  const errors: string[] = [];
  const prefix: string = rule.name.trim().length > 0 ? '规则「' + rule.name + '」' : '规则';
  if (rule.name.trim().length === 0) {
    errors.push('规则名称不能为空');
  } else if (rule.name.trim().length > 20) {
    errors.push(prefix + '名称不能超过 20 个字符');
  }
  if (!Number.isInteger(rule.priority) || rule.priority < 0 || rule.priority > 100) {
    errors.push(prefix + '优先级需为 0~100 的整数');
  }
  if (rule.conditions.length < 1 || rule.conditions.length > 2) {
    errors.push(prefix + '需要 1~2 个触发条件');
  }
  for (let i = 0; i < rule.conditions.length; i++) {
    const cond: Condition = rule.conditions[i];
    if (!isValidMetric(cond.metric)) {
      errors.push(prefix + '第 ' + (i + 1) + ' 个条件指标非法');
      continue;
    }
    if (!isValidOperator(cond.operator)) {
      errors.push(prefix + '第 ' + (i + 1) + ' 个条件运算符非法');
    }
    if (!Number.isFinite(cond.value) || cond.value < metricMin(cond.metric) || cond.value > metricMax(cond.metric)) {
      errors.push(prefix + '第 ' + (i + 1) + ' 个条件数值超出 ' + metricMin(cond.metric) + '~' + metricMax(cond.metric) + ' 范围');
    }
  }
  if (rule.actions.length < 1 || rule.actions.length > 5) {
    errors.push(prefix + '需要 1~5 个设备动作');
  }
  const seenKeys: string[] = [];
  for (let i = 0; i < rule.actions.length; i++) {
    const action: RuleAction = rule.actions[i];
    if (!isValidDeviceId(action.deviceId)) {
      errors.push(prefix + '第 ' + (i + 1) + ' 个动作设备非法');
      continue;
    }
    if (fieldsOf(action.deviceId).indexOf(action.field) < 0) {
      errors.push(prefix + '设备「' + action.deviceId + '」不支持属性「' + action.field + '」');
      continue;
    }
    if (!Number.isInteger(action.value) || action.value < fieldMin(action.deviceId, action.field) || action.value > fieldMax(action.deviceId, action.field)) {
      errors.push(prefix + '动作「' + action.field + '」的目标值需为 ' + fieldMin(action.deviceId, action.field) + '~' + fieldMax(action.deviceId, action.field) + ' 的整数');
    }
    const key: string = action.deviceId + '.' + action.field;
    if (seenKeys.indexOf(key) >= 0) {
      errors.push(prefix + '重复控制同一设备属性（' + key + '）');
    }
    seenKeys.push(key);
  }
  return errors;
}

export function validateRules(rules: Rule[]): string[] {
  const errors: string[] = [];
  const ids: string[] = [];
  for (const rule of rules) {
    if (rule.id.trim().length === 0) {
      errors.push('规则 ID 不能为空');
    }
    if (ids.indexOf(rule.id) >= 0) {
      errors.push('规则 ID 重复：' + rule.id);
    }
    ids.push(rule.id);
    const ruleErrors: string[] = validateRule(rule);
    for (const err of ruleErrors) {
      errors.push(err);
    }
  }
  return errors;
}

// ---------------------------------------------------------------------------
// 规则执行
// ---------------------------------------------------------------------------

export function compareExecutionOrder(a: Rule, b: Rule): number {
  if (a.priority !== b.priority) {
    return b.priority - a.priority;
  }
  if (a.id === b.id) {
    return 0;
  }
  return a.id > b.id ? -1 : 1;
}

export function runEngine(rules: Rule[], env: EnvState, devices: DeviceState[], scenarioName: string, now: number): ExecutionLog {
  const envErrors: string[] = validateEnv(env);
  if (envErrors.length > 0) {
    throw new Error('环境数据非法：' + envErrors[0]);
  }
  const ruleErrors: string[] = validateRules(rules);
  if (ruleErrors.length > 0) {
    throw new Error('规则校验失败：' + ruleErrors[0]);
  }

  const devicesBefore: DeviceState[] = cloneDevices(devices);
  const working: DeviceState[] = cloneDevices(devices);

  const triggered: TriggeredEntry[] = [];
  for (const rule of rules) {
    if (!rule.enabled) {
      continue;
    }
    const results: ConditionResult[] = evaluateConditions(rule.conditions, env);
    let allMatched: boolean = true;
    for (const r of results) {
      if (!r.matched) {
        allMatched = false;
        break;
      }
    }
    if (allMatched) {
      triggered.push({
        rule: rule,
        trace: {
          ruleId: rule.id,
          ruleName: rule.name,
          priority: rule.priority,
          conditions: results
        }
      });
    }
  }

  triggered.sort((a: TriggeredEntry, b: TriggeredEntry): number => compareExecutionOrder(a.rule, b.rule));

  const claims: Map<string, ClaimInfo> = new Map<string, ClaimInfo>();
  const outcomes: ActionOutcome[] = [];
  const conflicts: ConflictRecord[] = [];
  const traces: RuleTrace[] = [];
  const triggeredRuleIds: string[] = [];
  let seq: number = 0;
  let appliedCount: number = 0;

  for (const entry of triggered) {
    const rule: Rule = entry.rule;
    traces.push(entry.trace);
    triggeredRuleIds.push(rule.id);
    for (const action of rule.actions) {
      seq++;
      const device: DeviceState | undefined = findDevice(working, action.deviceId);
      if (device === undefined) {
        continue;
      }
      const key: string = action.deviceId + '.' + action.field;
      const claim: ClaimInfo | undefined = claims.get(key);
      const beforeValue: number = readDeviceField(device, action.field);
      if (claim !== undefined) {
        // 该属性已被更高优先级（或同优先级下 ID 更大）的规则占用
        outcomes.push({
          seq: seq,
          ruleId: rule.id,
          ruleName: rule.name,
          deviceId: action.deviceId,
          field: action.field,
          value: action.value,
          applied: false,
          changed: false,
          beforeValue: beforeValue,
          afterValue: beforeValue,
          conflictRuleId: claim.ruleId
        });
        if (claim.value !== action.value) {
          conflicts.push({
            deviceId: action.deviceId,
            field: action.field,
            winnerRuleId: claim.ruleId,
            winnerRuleName: claim.ruleName,
            winnerPriority: claim.priority,
            loserRuleId: rule.id,
            loserRuleName: rule.name,
            loserPriority: rule.priority,
            keptValue: claim.value,
            requestedValue: action.value
          });
        }
        continue;
      }
      writeDeviceField(device, action.field, action.value);
      const afterValue: number = readDeviceField(device, action.field);
      claims.set(key, {
        ruleId: rule.id,
        ruleName: rule.name,
        priority: rule.priority,
        value: afterValue
      });
      outcomes.push({
        seq: seq,
        ruleId: rule.id,
        ruleName: rule.name,
        deviceId: action.deviceId,
        field: action.field,
        value: action.value,
        applied: true,
        changed: beforeValue !== afterValue,
        beforeValue: beforeValue,
        afterValue: afterValue,
        conflictRuleId: ''
      });
      appliedCount++;
    }
  }

  let summary: string = '';
  if (triggered.length === 0) {
    summary = '未命中任何规则，设备保持原状';
  } else {
    const conflictPart: string = conflicts.length > 0 ? '仲裁 ' + conflicts.length + ' 处冲突' : '无控制冲突';
    summary = '命中 ' + triggered.length + ' 条规则，执行 ' + appliedCount + ' 个动作，' + conflictPart;
  }

  return {
    id: 'log-' + now + '-' + seq,
    timestamp: now,
    scenarioName: scenarioName,
    env: cloneEnv(env),
    triggeredRuleIds: triggeredRuleIds,
    traces: traces,
    outcomes: outcomes,
    conflicts: conflicts,
    devicesBefore: devicesBefore,
    devicesAfter: cloneDevices(working),
    summary: summary
  };
}

// ---------------------------------------------------------------------------
// 规则库静态冲突分析（用于规则列表提示，不执行规则）
// ---------------------------------------------------------------------------

export function findRuleConflicts(rules: Rule[]): RuleConflictHint[] {
  const hints: RuleConflictHint[] = [];
  const enabled: Rule[] = [];
  for (const rule of rules) {
    if (rule.enabled) {
      enabled.push(rule);
    }
  }
  for (let i = 0; i < enabled.length; i++) {
    for (let j = i + 1; j < enabled.length; j++) {
      const a: Rule = enabled[i];
      const b: Rule = enabled[j];
      for (const actA of a.actions) {
        for (const actB of b.actions) {
          if (actA.deviceId !== actB.deviceId || actA.field !== actB.field) {
            continue;
          }
          // compareExecutionOrder < 0 表示 a 先执行（优先级更高，或同优先级 ID 更大）
          const aFirst: boolean = compareExecutionOrder(a, b) < 0;
          const winner: Rule = aFirst ? a : b;
          const loser: Rule = aFirst ? b : a;
          const hint: RuleConflictHint = {
            loserRuleId: loser.id,
            loserRuleName: loser.name,
            loserPriority: loser.priority,
            winnerRuleId: winner.id,
            winnerRuleName: winner.name,
            winnerPriority: winner.priority,
            deviceId: actA.deviceId,
            field: actA.field
          };
          let replaced: boolean = false;
          for (let k = 0; k < hints.length; k++) {
            const old: RuleConflictHint = hints[k];
            if (old.loserRuleId === hint.loserRuleId && old.deviceId === hint.deviceId && old.field === hint.field) {
              if (hint.winnerPriority > old.winnerPriority ||
                (hint.winnerPriority === old.winnerPriority && hint.winnerRuleId > old.winnerRuleId)) {
                hints[k] = hint;
              }
              replaced = true;
              break;
            }
          }
          if (!replaced) {
            hints.push(hint);
          }
        }
      }
    }
  }
  return hints;
}

export function defaultConditionFor(metric: MetricKey): Condition {
  return {
    metric: metric,
    operator: metric === 'occupied' ? '==' : '<=',
    value: defaultConditionValue(metric)
  };
}

export function fieldValueCaption(field: ActionField, value: number): string {
  if (field === 'power') {
    return value === 1 ? '开启' : '关闭';
  }
  return value + fieldUnit(field);
}
