/**
 * 智宿联动 LinkLab —— 领域模型与默认数据
 * 该文件只包含纯数据定义与格式化函数，不依赖任何系统 Kit，可被本地单元测试直接导入。
 */

export const STATE_VERSION: number = 1;
export const MAX_LOGS: number = 20;

export type MetricKey = 'temperature' | 'light' | 'aqi' | 'occupied';
export type CompareOp = '>=' | '<=' | '>' | '<' | '==' | '!=';
export type DeviceId = 'ac' | 'light' | 'curtain' | 'purifier';
export type ActionField = 'power' | 'temperature' | 'brightness' | 'position' | 'fanLevel';

export interface Condition {
  metric: MetricKey;
  operator: CompareOp;
  value: number;
}

export interface RuleAction {
  deviceId: DeviceId;
  field: ActionField;
  value: number;
}

export interface Rule {
  id: string;
  name: string;
  description: string;
  enabled: boolean;
  priority: number;
  conditions: Condition[];
  actions: RuleAction[];
}

export interface EnvState {
  temperature: number;
  light: number;
  aqi: number;
  occupied: number;
}

export interface DeviceState {
  id: DeviceId;
  name: string;
  room: string;
  power: boolean;
  temperature: number;
  brightness: number;
  position: number;
  fanLevel: number;
}

export interface ScenarioPreset {
  id: string;
  name: string;
  description: string;
  env: EnvState;
}

export interface ConditionResult {
  metric: MetricKey;
  operator: CompareOp;
  expected: number;
  actual: number;
  matched: boolean;
}

export interface RuleTrace {
  ruleId: string;
  ruleName: string;
  priority: number;
  conditions: ConditionResult[];
}

export interface ConflictRecord {
  deviceId: DeviceId;
  field: ActionField;
  winnerRuleId: string;
  winnerRuleName: string;
  winnerPriority: number;
  loserRuleId: string;
  loserRuleName: string;
  loserPriority: number;
  keptValue: number;
  requestedValue: number;
}

export interface ActionOutcome {
  seq: number;
  ruleId: string;
  ruleName: string;
  deviceId: DeviceId;
  field: ActionField;
  value: number;
  applied: boolean;
  changed: boolean;
  beforeValue: number;
  afterValue: number;
  conflictRuleId: string;
}

export interface ExecutionLog {
  id: string;
  timestamp: number;
  scenarioName: string;
  env: EnvState;
  triggeredRuleIds: string[];
  traces: RuleTrace[];
  outcomes: ActionOutcome[];
  conflicts: ConflictRecord[];
  devicesBefore: DeviceState[];
  devicesAfter: DeviceState[];
  summary: string;
}

export interface AppState {
  version: number;
  env: EnvState;
  devices: DeviceState[];
  rules: Rule[];
  logs: ExecutionLog[];
  scenarios: ScenarioPreset[];
}

// ---------------------------------------------------------------------------
// 指标元数据
// ---------------------------------------------------------------------------

export function metricLabel(metric: MetricKey): string {
  switch (metric) {
    case 'temperature':
      return '温度';
    case 'light':
      return '光照';
    case 'aqi':
      return 'AQI';
    default:
      return '室内有人';
  }
}

export function metricUnit(metric: MetricKey): string {
  switch (metric) {
    case 'temperature':
      return '°C';
    case 'light':
      return 'lx';
    case 'aqi':
      return '';
    default:
      return '';
  }
}

export function metricMin(metric: MetricKey): number {
  switch (metric) {
    case 'temperature':
      return 10;
    case 'light':
      return 0;
    case 'aqi':
      return 0;
    default:
      return 0;
  }
}

export function metricMax(metric: MetricKey): number {
  switch (metric) {
    case 'temperature':
      return 40;
    case 'light':
      return 1000;
    case 'aqi':
      return 300;
    default:
      return 1;
  }
}

export function metricStep(metric: MetricKey): number {
  switch (metric) {
    case 'temperature':
      return 1;
    case 'light':
      return 50;
    case 'aqi':
      return 10;
    default:
      return 1;
  }
}

export function defaultConditionValue(metric: MetricKey): number {
  switch (metric) {
    case 'temperature':
      return 28;
    case 'light':
      return 150;
    case 'aqi':
      return 100;
    default:
      return 1;
  }
}

export function operatorSymbol(op: CompareOp): string {
  switch (op) {
    case '>=':
      return '≥';
    case '<=':
      return '≤';
    case '>':
      return '>';
    case '<':
      return '<';
    case '==':
      return '=';
    default:
      return '≠';
  }
}

// ---------------------------------------------------------------------------
// 设备元数据
// ---------------------------------------------------------------------------

export function deviceIds(): DeviceId[] {
  return ['ac', 'light', 'curtain', 'purifier'];
}

export function deviceLabel(id: DeviceId): string {
  switch (id) {
    case 'ac':
      return '空调';
    case 'light':
      return '照明灯';
    case 'curtain':
      return '窗帘';
    default:
      return '净化器';
  }
}

export function deviceGlyph(id: DeviceId): string {
  switch (id) {
    case 'ac':
      return '空';
    case 'light':
      return '灯';
    case 'curtain':
      return '帘';
    default:
      return '净';
  }
}

export function deviceAccent(id: DeviceId): string {
  switch (id) {
    case 'ac':
      return '#5AA9FF';
    case 'light':
      return '#FFC857';
    case 'curtain':
      return '#A78BFA';
    default:
      return '#2EE6B6';
  }
}

export function deviceRoom(id: DeviceId): string {
  switch (id) {
    case 'ac':
      return '宿舍主卧';
    case 'light':
      return '宿舍主卧';
    case 'curtain':
      return '南向窗';
    default:
      return '宿舍主卧';
  }
}

export function fieldLabel(field: ActionField): string {
  switch (field) {
    case 'power':
      return '电源';
    case 'temperature':
      return '温度';
    case 'brightness':
      return '亮度';
    case 'position':
      return '开合度';
    default:
      return '档位';
  }
}

export function fieldUnit(field: ActionField): string {
  switch (field) {
    case 'temperature':
      return '°C';
    case 'brightness':
      return '%';
    case 'position':
      return '%';
    case 'fanLevel':
      return '档';
    default:
      return '';
  }
}

export function fieldsOf(deviceId: DeviceId): ActionField[] {
  switch (deviceId) {
    case 'ac':
      return ['power', 'temperature'];
    case 'light':
      return ['power', 'brightness'];
    case 'curtain':
      return ['position'];
    default:
      return ['power', 'fanLevel'];
  }
}

export function defaultFieldOf(deviceId: DeviceId): ActionField {
  return fieldsOf(deviceId)[0];
}

export function fieldMin(deviceId: DeviceId, field: ActionField): number {
  if (field === 'power') {
    return 0;
  }
  if (field === 'temperature') {
    return 16;
  }
  if (field === 'brightness' || field === 'position') {
    return 0;
  }
  return 1;
}

export function fieldMax(deviceId: DeviceId, field: ActionField): number {
  if (field === 'power') {
    return 1;
  }
  if (field === 'temperature') {
    return 30;
  }
  if (field === 'brightness' || field === 'position') {
    return 100;
  }
  return 3;
}

export function fieldStep(deviceId: DeviceId, field: ActionField): number {
  if (field === 'power' || field === 'temperature' || field === 'fanLevel') {
    return 1;
  }
  return 10;
}

export function defaultFieldValue(deviceId: DeviceId, field: ActionField): number {
  if (field === 'power') {
    return 1;
  }
  if (field === 'temperature') {
    return 26;
  }
  if (field === 'brightness') {
    return 60;
  }
  if (field === 'position') {
    return 20;
  }
  return 2;
}

// ---------------------------------------------------------------------------
// 文本格式化
// ---------------------------------------------------------------------------

export function conditionText(cond: Condition): string {
  if (cond.metric === 'occupied') {
    const valText: string = cond.value === 1 ? '有人' : '无人';
    const prefix: string = cond.operator === '!=' ? '非' : '';
    return '室内' + prefix + valText;
  }
  return metricLabel(cond.metric) + ' ' + operatorSymbol(cond.operator) + ' ' + cond.value + metricUnit(cond.metric);
}

export function actionText(action: RuleAction): string {
  if (action.field === 'power') {
    return deviceLabel(action.deviceId) + ' → ' + (action.value === 1 ? '开启' : '关闭');
  }
  return deviceLabel(action.deviceId) + ' · ' + fieldLabel(action.field) + ' → ' + action.value + fieldUnit(action.field);
}

export function valueDisplay(field: ActionField, value: number): string {
  if (field === 'power') {
    return value === 1 ? '开启' : '关闭';
  }
  return value + fieldUnit(field);
}

export function envSummary(env: EnvState): string {
  return env.temperature + '°C · ' + env.light + ' lx · AQI ' + env.aqi + ' · ' + (env.occupied === 1 ? '有人' : '无人');
}

export function deviceStateText(device: DeviceState): string {
  switch (device.id) {
    case 'ac':
      return device.power ? '开启 · ' + device.temperature + '°C' : '关闭 · 待机';
    case 'light':
      return device.power ? '开启 · 亮度 ' + device.brightness + '%' : '关闭 · 待机';
    case 'curtain':
      return '开合度 ' + device.position + '%';
    default:
      return device.power ? '开启 · ' + device.fanLevel + ' 档' : '关闭 · 待机';
  }
}

export function deviceShortText(device: DeviceState): string {
  switch (device.id) {
    case 'ac':
      return device.power ? '空调 开 ' + device.temperature + '°C' : '空调 关';
    case 'light':
      return device.power ? '照明 开 ' + device.brightness + '%' : '照明 关';
    case 'curtain':
      return '窗帘 ' + device.position + '%';
    default:
      return device.power ? '净化器 开 ' + device.fanLevel + '档' : '净化器 关';
  }
}

export function deviceSummaryLine(devices: DeviceState[]): string {
  const parts: string[] = [];
  for (const d of devices) {
    parts.push(deviceShortText(d));
  }
  return parts.join(' / ');
}

export function isDeviceActive(device: DeviceState): boolean {
  if (device.id === 'curtain') {
    return device.position > 0;
  }
  return device.power;
}

function pad2(n: number): string {
  return n < 10 ? '0' + n : '' + n;
}

export function formatClock(ts: number): string {
  const d: Date = new Date(ts);
  return pad2(d.getHours()) + ':' + pad2(d.getMinutes()) + ':' + pad2(d.getSeconds());
}

export function formatDateTime(ts: number): string {
  const d: Date = new Date(ts);
  return d.getFullYear() + '-' + pad2(d.getMonth() + 1) + '-' + pad2(d.getDate()) + ' ' + formatClock(ts);
}

export function clampNumber(value: number, min: number, max: number): number {
  if (value < min) {
    return min;
  }
  if (value > max) {
    return max;
  }
  return value;
}

// ---------------------------------------------------------------------------
// 深拷贝工具
// ---------------------------------------------------------------------------

export function cloneEnv(env: EnvState): EnvState {
  return {
    temperature: env.temperature,
    light: env.light,
    aqi: env.aqi,
    occupied: env.occupied
  };
}

export function cloneCondition(cond: Condition): Condition {
  return { metric: cond.metric, operator: cond.operator, value: cond.value };
}

export function cloneConditions(conditions: Condition[]): Condition[] {
  const result: Condition[] = [];
  for (const c of conditions) {
    result.push(cloneCondition(c));
  }
  return result;
}

export function cloneAction(action: RuleAction): RuleAction {
  return { deviceId: action.deviceId, field: action.field, value: action.value };
}

export function cloneActions(actions: RuleAction[]): RuleAction[] {
  const result: RuleAction[] = [];
  for (const a of actions) {
    result.push(cloneAction(a));
  }
  return result;
}

export function cloneRule(rule: Rule): Rule {
  return {
    id: rule.id,
    name: rule.name,
    description: rule.description,
    enabled: rule.enabled,
    priority: rule.priority,
    conditions: cloneConditions(rule.conditions),
    actions: cloneActions(rule.actions)
  };
}

export function cloneRules(rules: Rule[]): Rule[] {
  const result: Rule[] = [];
  for (const r of rules) {
    result.push(cloneRule(r));
  }
  return result;
}

export function cloneDevice(device: DeviceState): DeviceState {
  return {
    id: device.id,
    name: device.name,
    room: device.room,
    power: device.power,
    temperature: device.temperature,
    brightness: device.brightness,
    position: device.position,
    fanLevel: device.fanLevel
  };
}

export function cloneDevices(devices: DeviceState[]): DeviceState[] {
  const result: DeviceState[] = [];
  for (const d of devices) {
    result.push(cloneDevice(d));
  }
  return result;
}

export function cloneScenario(scenario: ScenarioPreset): ScenarioPreset {
  return {
    id: scenario.id,
    name: scenario.name,
    description: scenario.description,
    env: cloneEnv(scenario.env)
  };
}

export function cloneScenarios(scenarios: ScenarioPreset[]): ScenarioPreset[] {
  const result: ScenarioPreset[] = [];
  for (const s of scenarios) {
    result.push(cloneScenario(s));
  }
  return result;
}

export function cloneLog(log: ExecutionLog): ExecutionLog {
  const traces: RuleTrace[] = [];
  for (const t of log.traces) {
    const conds: ConditionResult[] = [];
    for (const c of t.conditions) {
      conds.push({
        metric: c.metric,
        operator: c.operator,
        expected: c.expected,
        actual: c.actual,
        matched: c.matched
      });
    }
    traces.push({
      ruleId: t.ruleId,
      ruleName: t.ruleName,
      priority: t.priority,
      conditions: conds
    });
  }
  const outcomes: ActionOutcome[] = [];
  for (const o of log.outcomes) {
    outcomes.push({
      seq: o.seq,
      ruleId: o.ruleId,
      ruleName: o.ruleName,
      deviceId: o.deviceId,
      field: o.field,
      value: o.value,
      applied: o.applied,
      changed: o.changed,
      beforeValue: o.beforeValue,
      afterValue: o.afterValue,
      conflictRuleId: o.conflictRuleId
    });
  }
  const conflicts: ConflictRecord[] = [];
  for (const c of log.conflicts) {
    conflicts.push({
      deviceId: c.deviceId,
      field: c.field,
      winnerRuleId: c.winnerRuleId,
      winnerRuleName: c.winnerRuleName,
      winnerPriority: c.winnerPriority,
      loserRuleId: c.loserRuleId,
      loserRuleName: c.loserRuleName,
      loserPriority: c.loserPriority,
      keptValue: c.keptValue,
      requestedValue: c.requestedValue
    });
  }
  return {
    id: log.id,
    timestamp: log.timestamp,
    scenarioName: log.scenarioName,
    env: cloneEnv(log.env),
    triggeredRuleIds: log.triggeredRuleIds.slice(),
    traces: traces,
    outcomes: outcomes,
    conflicts: conflicts,
    devicesBefore: cloneDevices(log.devicesBefore),
    devicesAfter: cloneDevices(log.devicesAfter),
    summary: log.summary
  };
}

export function cloneLogs(logs: ExecutionLog[]): ExecutionLog[] {
  const result: ExecutionLog[] = [];
  for (const l of logs) {
    result.push(cloneLog(l));
  }
  return result;
}

export function prependLog(logs: ExecutionLog[], log: ExecutionLog): ExecutionLog[] {
  const result: ExecutionLog[] = [log];
  const limit: number = logs.length < MAX_LOGS - 1 ? logs.length : MAX_LOGS - 1;
  for (let i = 0; i < limit; i++) {
    result.push(logs[i]);
  }
  return result;
}

// ---------------------------------------------------------------------------
// 默认数据
// ---------------------------------------------------------------------------

export function createDefaultEnv(): EnvState {
  return { temperature: 30, light: 20, aqi: 45, occupied: 1 };
}

export function createDefaultDevices(): DeviceState[] {
  return [
    {
      id: 'ac',
      name: '空调',
      room: '宿舍主卧',
      power: false,
      temperature: 26,
      brightness: 80,
      position: 100,
      fanLevel: 2
    },
    {
      id: 'light',
      name: '照明灯',
      room: '宿舍主卧',
      power: false,
      temperature: 26,
      brightness: 80,
      position: 100,
      fanLevel: 2
    },
    {
      id: 'curtain',
      name: '窗帘',
      room: '南向窗',
      power: true,
      temperature: 26,
      brightness: 80,
      position: 100,
      fanLevel: 2
    },
    {
      id: 'purifier',
      name: '净化器',
      room: '宿舍主卧',
      power: false,
      temperature: 26,
      brightness: 80,
      position: 100,
      fanLevel: 2
    }
  ];
}

export function createDefaultRules(): Rule[] {
  return [
    {
      id: 'r-001',
      name: '高温制冷',
      description: '室温达到 28°C 时开启空调并设为 26°C',
      enabled: true,
      priority: 70,
      conditions: [{ metric: 'temperature', operator: '>=', value: 28 }],
      actions: [
        { deviceId: 'ac', field: 'power', value: 1 },
        { deviceId: 'ac', field: 'temperature', value: 26 }
      ]
    },
    {
      id: 'r-002',
      name: '昏暗补光',
      description: '光线不足且有人在宿舍时打开照明灯',
      enabled: true,
      priority: 60,
      conditions: [
        { metric: 'light', operator: '<=', value: 120 },
        { metric: 'occupied', operator: '==', value: 1 }
      ],
      actions: [
        { deviceId: 'light', field: 'power', value: 1 },
        { deviceId: 'light', field: 'brightness', value: 80 }
      ]
    },
    {
      id: 'r-003',
      name: '空气净化',
      description: 'AQI 超过 100 时开启净化器并调至 2 档',
      enabled: true,
      priority: 50,
      conditions: [{ metric: 'aqi', operator: '>=', value: 100 }],
      actions: [
        { deviceId: 'purifier', field: 'power', value: 1 },
        { deviceId: 'purifier', field: 'fanLevel', value: 2 }
      ]
    },
    {
      id: 'r-004',
      name: '夜间助眠',
      description: '深夜且室内有人时调暗照明并拉上窗帘',
      enabled: true,
      priority: 80,
      conditions: [
        { metric: 'light', operator: '<=', value: 30 },
        { metric: 'occupied', operator: '==', value: 1 }
      ],
      actions: [
        { deviceId: 'light', field: 'power', value: 1 },
        { deviceId: 'light', field: 'brightness', value: 20 },
        { deviceId: 'curtain', field: 'position', value: 20 }
      ]
    },
    {
      id: 'r-005',
      name: '离家节能',
      description: '宿舍无人时关闭全部设备并拉合窗帘',
      enabled: true,
      priority: 100,
      conditions: [{ metric: 'occupied', operator: '==', value: 0 }],
      actions: [
        { deviceId: 'ac', field: 'power', value: 0 },
        { deviceId: 'light', field: 'power', value: 0 },
        { deviceId: 'purifier', field: 'power', value: 0 },
        { deviceId: 'curtain', field: 'position', value: 0 }
      ]
    }
  ];
}

export function createDefaultScenarios(): ScenarioPreset[] {
  return [
    {
      id: 's-night',
      name: '夏夜自习',
      description: '高温 + 昏暗 + 有人，验证双条件规则与亮度冲突裁决',
      env: { temperature: 30, light: 20, aqi: 45, occupied: 1 }
    },
    {
      id: 's-empty',
      name: '午后空寝',
      description: '高温 + 强光 + 无人，验证离家节能的最高优先级覆盖',
      env: { temperature: 31, light: 650, aqi: 150, occupied: 0 }
    },
    {
      id: 's-rainy',
      name: '闷热归寝',
      description: '闷热 + 空气超标，两条规则同时命中且互不冲突',
      env: { temperature: 29, light: 320, aqi: 130, occupied: 1 }
    }
  ];
}

export function createDefaultState(): AppState {
  return {
    version: STATE_VERSION,
    env: createDefaultEnv(),
    devices: createDefaultDevices(),
    rules: createDefaultRules(),
    logs: [],
    scenarios: createDefaultScenarios()
  };
}
