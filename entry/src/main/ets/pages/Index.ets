import { common } from '@kit.AbilityKit';
import {
  ActionField,
  ActionOutcome,
  AppState,
  CompareOp,
  Condition,
  ConflictRecord,
  DeviceId,
  DeviceState,
  EnvState,
  ExecutionLog,
  MetricKey,
  Rule,
  RuleAction,
  RuleTrace,
  ScenarioPreset,
  STATE_VERSION,
  actionText,
  cloneAction,
  cloneActions,
  cloneCondition,
  cloneConditions,
  cloneDevices,
  cloneEnv,
  cloneLogs,
  cloneRule,
  cloneRules,
  cloneScenarios,
  conditionText,
  createDefaultDevices,
  createDefaultEnv,
  createDefaultRules,
  createDefaultScenarios,
  createDefaultState,
  defaultConditionValue,
  defaultFieldOf,
  defaultFieldValue,
  deviceAccent,
  deviceGlyph,
  deviceLabel,
  deviceShortText,
  deviceStateText,
  envSummary,
  fieldLabel,
  fieldMax,
  fieldMin,
  fieldStep,
  fieldsOf,
  formatClock,
  formatDateTime,
  isDeviceActive,
  metricLabel,
  metricMax,
  metricMin,
  metricStep,
  metricUnit,
  operatorSymbol,
  valueDisplay
} from '../domain/Models';
import {
  RuleConflictHint,
  defaultConditionFor,
  fieldValueCaption,
  findRuleConflicts,
  metricValueOf,
  runEngine,
  validateRule
} from '../domain/RuleEngine';
import { LoadResult, StateRepository } from '../data/StateRepository';

const C_BG: string = '#0A1020';
const C_CARD: string = '#141E33';
const C_CARD2: string = '#1B2942';
const C_INPUT: string = '#101B30';
const C_BORDER: string = '#263A5C';
const C_TEXT: string = '#F2F6FF';
const C_MUTED: string = '#8FA3C4';
const C_DIM: string = '#5E7496';
const C_ACCENT: string = '#2EE6B6';
const C_ACCENT_DARK: string = '#06151A';
const C_AMBER: string = '#FFC857';
const C_RED: string = '#FF6B7A';
const C_BLUE: string = '#5AA9FF';
const C_PURPLE: string = '#A78BFA';

@Entry
@Component
struct Index {
  @State activeTab: number = 0;
  @State env: EnvState = createDefaultEnv();
  @State devices: DeviceState[] = createDefaultDevices();
  @State rules: Rule[] = createDefaultRules();
  @State logs: ExecutionLog[] = [];
  @State scenarios: ScenarioPreset[] = createDefaultScenarios();
  @State ready: boolean = false;
  @State restored: boolean = false;
  @State notice: string = '';
  @State noticeKind: string = 'info';
  @State running: boolean = false;

  // 规则编辑器状态
  @State showEditor: boolean = false;
  @State editorRuleId: string = '';
  @State editorNew: boolean = false;
  @State draftName: string = '';
  @State draftDesc: string = '';
  @State draftPriority: number = 50;
  @State draftEnabled: boolean = true;
  @State draftConditions: Condition[] = [];
  @State draftActions: RuleAction[] = [];
  @State draftError: string = '';

  @State newScenarioName: string = '';

  private ctx: common.UIAbilityContext | null = null;

  // -------------------------------------------------------------------------
  // 生命周期 & 持久化
  // -------------------------------------------------------------------------

  aboutToAppear(): void {
    this.bootstrap();
  }

  async bootstrap(): Promise<void> {
    this.ctx = getContext(this) as common.UIAbilityContext;
    const result: LoadResult = await StateRepository.load(this.ctx);
    this.env = result.state.env;
    this.devices = result.state.devices;
    this.rules = result.state.rules;
    this.logs = result.state.logs;
    this.scenarios = result.state.scenarios;
    this.restored = result.restored;
    this.ready = true;
    if (result.warning.length > 0) {
      this.notice = result.warning;
      this.noticeKind = 'warn';
    }
  }

  snapshot(): AppState {
    return {
      version: STATE_VERSION,
      env: cloneEnv(this.env),
      devices: cloneDevices(this.devices),
      rules: cloneRules(this.rules),
      logs: cloneLogs(this.logs),
      scenarios: cloneScenarios(this.scenarios)
    };
  }

  persist(): void {
    if (this.ctx === null) {
      return;
    }
    const context: common.UIAbilityContext = this.ctx;
    const state: AppState = this.snapshot();
    StateRepository.save(context, state).then((ok: boolean) => {
      if (!ok) {
        this.toast('本地存档写入失败');
      }
    });
  }

  toast(message: string): void {
    try {
      this.getUIContext().getPromptAction().showToast({ message: message, duration: 1600 });
    } catch (e) {
      this.notice = message;
      this.noticeKind = 'info';
    }
  }

  // -------------------------------------------------------------------------
  // 环境编辑
  // -------------------------------------------------------------------------

  envMetricValue(metric: MetricKey): number {
    return metricValueOf(this.env, metric);
  }

  updateEnvFromSlider(metric: MetricKey, value: number, mode: SliderChangeMode): void {
    const next: EnvState = cloneEnv(this.env);
    const rounded: number = Math.round(value);
    if (metric === 'temperature') {
      next.temperature = rounded;
    } else if (metric === 'light') {
      next.light = rounded;
    } else if (metric === 'aqi') {
      next.aqi = rounded;
    }
    this.env = next;
    if (mode === SliderChangeMode.End || mode === SliderChangeMode.Click) {
      this.persist();
    }
  }

  setOccupied(isOn: boolean): void {
    const next: EnvState = cloneEnv(this.env);
    next.occupied = isOn ? 1 : 0;
    this.env = next;
    this.persist();
  }

  envValueCaption(metric: MetricKey): string {
    if (metric === 'aqi') {
      return 'AQI ' + this.env.aqi;
    }
    if (metric === 'temperature') {
      return this.env.temperature + '°C';
    }
    return this.env.light + ' lx';
  }

  currentScenarioLabel(): string {
    for (const s of this.scenarios) {
      if (s.env.temperature === this.env.temperature && s.env.light === this.env.light &&
        s.env.aqi === this.env.aqi && s.env.occupied === this.env.occupied) {
        return s.name;
      }
    }
    return '自定义环境';
  }

  // -------------------------------------------------------------------------
  // 规则引擎执行
  // -------------------------------------------------------------------------

  execute(scenarioName: string, envOverride: EnvState | null): void {
    if (this.running) {
      return;
    }
    this.running = true;
    try {
      const targetEnv: EnvState = envOverride === null ? cloneEnv(this.env) : cloneEnv(envOverride);
      this.env = cloneEnv(targetEnv);
      const log: ExecutionLog = runEngine(this.rules, targetEnv, this.devices, scenarioName, Date.now());
      this.devices = log.devicesAfter;
      this.logs = [log].concat(this.logs).slice(0, 20);
      this.notice = log.summary;
      this.noticeKind = log.conflicts.length > 0 ? 'warn' : 'ok';
      this.persist();
      this.toast('演练完成：' + log.summary);
    } catch (e) {
      const err: Error = e as Error;
      this.notice = '执行失败：' + err.message;
      this.noticeKind = 'warn';
      this.toast('执行失败：' + err.message);
    }
    this.running = false;
  }

  // -------------------------------------------------------------------------
  // 规则启停 / 删除 / 编辑
  // -------------------------------------------------------------------------

  toggleRule(ruleId: string, enabled: boolean): void {
    const next: Rule[] = [];
    let targetName: string = '';
    for (const r of this.rules) {
      if (r.id === ruleId) {
        const copy: Rule = cloneRule(r);
        copy.enabled = enabled;
        next.push(copy);
        targetName = copy.name;
      } else {
        next.push(r);
      }
    }
    this.rules = next;
    this.persist();
    this.toast((enabled ? '已启用「' : '已停用「') + targetName + '」');
  }

  confirmDeleteRule(rule: Rule): void {
    AlertDialog.show({
      title: '删除规则',
      message: '确定删除「' + rule.name + '」吗？删除后将立即从规则库移除并写入存档。',
      primaryButton: {
        value: '取消',
        action: () => {
        }
      },
      secondaryButton: {
        value: '删除',
        fontColor: C_RED,
        action: () => {
          this.deleteRule(rule.id);
        }
      }
    });
  }

  deleteRule(ruleId: string): void {
    const next: Rule[] = [];
    for (const r of this.rules) {
      if (r.id !== ruleId) {
        next.push(r);
      }
    }
    this.rules = next;
    this.persist();
    this.toast('规则已删除');
  }

  openNewRule(): void {
    this.editorRuleId = '';
    this.editorNew = true;
    this.draftName = '自定义规则' + this.nextRuleId().substring(7);
    this.draftDesc = '';
    this.draftPriority = 50;
    this.draftEnabled = true;
    this.draftConditions = [{ metric: 'temperature', operator: '>=', value: 28 }];
    this.draftActions = [{ deviceId: 'ac', field: 'power', value: 1 }];
    this.draftError = '';
    this.showEditor = true;
  }

  openEditRule(rule: Rule): void {
    this.editorRuleId = rule.id;
    this.editorNew = false;
    this.draftName = rule.name;
    this.draftDesc = rule.description;
    this.draftPriority = rule.priority;
    this.draftEnabled = rule.enabled;
    this.draftConditions = cloneConditions(rule.conditions);
    this.draftActions = cloneActions(rule.actions);
    this.draftError = '';
    this.showEditor = true;
  }

  nextRuleId(): string {
    let max: number = 0;
    for (const r of this.rules) {
      if (r.id.indexOf('custom-') === 0) {
        const n: number = Number(r.id.substring(7));
        if (!Number.isNaN(n) && n > max) {
          max = n;
        }
      }
    }
    const next: number = max + 1;
    const suffix: string = next < 10 ? '00' + next : (next < 100 ? '0' + next : '' + next);
    return 'custom-' + suffix;
  }

  saveDraftRule(): void {
    const trimmedName: string = this.draftName.trim();
    const trimmedDesc: string = this.draftDesc.trim();
    const candidate: Rule = {
      id: this.editorNew ? this.nextRuleId() : this.editorRuleId,
      name: trimmedName,
      description: trimmedDesc.length > 0 ? trimmedDesc : '自定义联动规则',
      enabled: this.draftEnabled,
      priority: this.draftPriority,
      conditions: cloneConditions(this.draftConditions),
      actions: cloneActions(this.draftActions)
    };
    const errors: string[] = validateRule(candidate);
    if (errors.length > 0) {
      this.draftError = errors.join('；');
      return;
    }
    const next: Rule[] = [];
    let replaced: boolean = false;
    for (const r of this.rules) {
      if (r.id === candidate.id) {
        next.push(candidate);
        replaced = true;
      } else {
        next.push(r);
      }
    }
    if (!replaced) {
      next.push(candidate);
    }
    this.rules = next;
    this.showEditor = false;
    this.draftError = '';
    this.persist();
    this.toast(this.editorNew ? '规则已创建并保存' : '规则修改已保存');
  }

  conflictHintFor(ruleId: string): string {
    const hints: RuleConflictHint[] = findRuleConflicts(this.rules);
    let text: string = '';
    for (const h of hints) {
      if (h.loserRuleId === ruleId) {
        if (text.length > 0) {
          text += '；';
        }
        text += '与「' + h.winnerRuleName + '」(P' + h.winnerPriority + ') 在 ' +
          deviceLabel(h.deviceId) + '·' + fieldLabel(h.field) + ' 上冲突，对方优先';
      }
    }
    return text;
  }

  // -------------------------------------------------------------------------
  // 条件草稿编辑
  // -------------------------------------------------------------------------

  metricSelectIndex(metric: MetricKey): number {
    switch (metric) {
      case 'temperature':
        return 0;
      case 'light':
        return 1;
      case 'aqi':
        return 2;
      default:
        return 3;
    }
  }

  metricFromIndex(index: number): MetricKey {
    switch (index) {
      case 0:
        return 'temperature';
      case 1:
        return 'light';
      case 2:
        return 'aqi';
      default:
        return 'occupied';
    }
  }

  operatorSelectIndex(op: CompareOp): number {
    switch (op) {
      case '>=':
        return 0;
      case '<=':
        return 1;
      case '>':
        return 2;
      case '<':
        return 3;
      case '==':
        return 4;
      default:
        return 5;
    }
  }

  operatorFromIndex(index: number): CompareOp {
    switch (index) {
      case 0:
        return '>=';
      case 1:
        return '<=';
      case 2:
        return '>';
      case 3:
        return '<';
      case 4:
        return '==';
      default:
        return '!=';
    }
  }

  conditionKey(cond: Condition): string {
    return cond.metric + '-' + cond.operator + '-' + cond.value;
  }

  updateDraftCondition(index: number, cond: Condition): void {
    const next: Condition[] = [];
    for (let i = 0; i < this.draftConditions.length; i++) {
      next.push(i === index ? cloneCondition(cond) : cloneCondition(this.draftConditions[i]));
    }
    this.draftConditions = next;
  }

  changeDraftConditionMetric(index: number, metric: MetricKey): void {
    if (index < 0 || index >= this.draftConditions.length) {
      return;
    }
    const old: Condition = this.draftConditions[index];
    if (old.metric === metric) {
      return;
    }
    const next: Condition = {
      metric: metric,
      operator: metric === 'occupied' ? '==' : old.operator,
      value: defaultConditionValue(metric)
    };
    this.updateDraftCondition(index, next);
  }

  changeDraftConditionOperator(index: number, op: CompareOp): void {
    if (index < 0 || index >= this.draftConditions.length) {
      return;
    }
    const old: Condition = this.draftConditions[index];
    this.updateDraftCondition(index, { metric: old.metric, operator: op, value: old.value });
  }

  stepDraftCondition(index: number, direction: number): void {
    if (index < 0 || index >= this.draftConditions.length) {
      return;
    }
    const old: Condition = this.draftConditions[index];
    const raw: number = old.value + direction * metricStep(old.metric);
    const nextValue: number = Math.round(Math.max(metricMin(old.metric), Math.min(metricMax(old.metric), raw)));
    this.updateDraftCondition(index, { metric: old.metric, operator: old.operator, value: nextValue });
  }

  addDraftCondition(): void {
    if (this.draftConditions.length >= 2) {
      return;
    }
    this.draftConditions = this.draftConditions.concat([defaultConditionFor('occupied')]);
  }

  removeDraftCondition(index: number): void {
    if (this.draftConditions.length <= 1) {
      return;
    }
    const next: Condition[] = [];
    for (let i = 0; i < this.draftConditions.length; i++) {
      if (i !== index) {
        next.push(cloneCondition(this.draftConditions[i]));
      }
    }
    this.draftConditions = next;
  }

  draftConditionValueText(cond: Condition): string {
    if (cond.metric === 'occupied') {
      return cond.value === 1 ? '有人' : '无人';
    }
    return cond.value + metricUnit(cond.metric);
  }

  // -------------------------------------------------------------------------
  // 动作草稿编辑
  // -------------------------------------------------------------------------

  deviceSelectIndex(id: DeviceId): number {
    switch (id) {
      case 'ac':
        return 0;
      case 'light':
        return 1;
      case 'curtain':
        return 2;
      default:
        return 3;
    }
  }

  deviceFromIndex(index: number): DeviceId {
    switch (index) {
      case 0:
        return 'ac';
      case 1:
        return 'light';
      case 2:
        return 'curtain';
      default:
        return 'purifier';
    }
  }

  fieldOptions(deviceId: DeviceId): SelectOption[] {
    switch (deviceId) {
      case 'ac':
        return [{ value: '电源' }, { value: '目标温度' }];
      case 'light':
        return [{ value: '电源' }, { value: '亮度' }];
      case 'curtain':
        return [{ value: '开合度' }];
      default:
        return [{ value: '电源' }, { value: '档位' }];
    }
  }

  fieldSelectIndex(action: RuleAction): number {
    const fields: ActionField[] = fieldsOf(action.deviceId);
    const idx: number = fields.indexOf(action.field);
    return idx < 0 ? 0 : idx;
  }

  fieldFromIndex(deviceId: DeviceId, index: number): ActionField {
    const fields: ActionField[] = fieldsOf(deviceId);
    if (index < 0 || index >= fields.length) {
      return fields[0];
    }
    return fields[index];
  }

  actionKey(action: RuleAction): string {
    return action.deviceId + '-' + action.field + '-' + action.value;
  }

  updateDraftAction(index: number, action: RuleAction): void {
    const next: RuleAction[] = [];
    for (let i = 0; i < this.draftActions.length; i++) {
      next.push(i === index ? cloneAction(action) : cloneAction(this.draftActions[i]));
    }
    this.draftActions = next;
  }

  changeDraftActionDevice(index: number, deviceId: DeviceId): void {
    if (index < 0 || index >= this.draftActions.length) {
      return;
    }
    const old: RuleAction = this.draftActions[index];
    if (old.deviceId === deviceId) {
      return;
    }
    const field: ActionField = defaultFieldOf(deviceId);
    this.updateDraftAction(index, {
      deviceId: deviceId,
      field: field,
      value: defaultFieldValue(deviceId, field)
    });
  }

  changeDraftActionField(index: number, field: ActionField): void {
    if (index < 0 || index >= this.draftActions.length) {
      return;
    }
    const old: RuleAction = this.draftActions[index];
    if (old.field === field) {
      return;
    }
    this.updateDraftAction(index, {
      deviceId: old.deviceId,
      field: field,
      value: defaultFieldValue(old.deviceId, field)
    });
  }

  changeDraftActionValue(index: number, value: number): void {
    if (index < 0 || index >= this.draftActions.length) {
      return;
    }
    const old: RuleAction = this.draftActions[index];
    const clamped: number = Math.round(Math.max(fieldMin(old.deviceId, old.field), Math.min(fieldMax(old.deviceId, old.field), value)));
    this.updateDraftAction(index, { deviceId: old.deviceId, field: old.field, value: clamped });
  }

  stepDraftAction(index: number, direction: number): void {
    if (index < 0 || index >= this.draftActions.length) {
      return;
    }
    const old: RuleAction = this.draftActions[index];
    this.changeDraftActionValue(index, old.value + direction * fieldStep(old.deviceId, old.field));
  }

  addDraftAction(): void {
    if (this.draftActions.length >= 5) {
      return;
    }
    this.draftActions = this.draftActions.concat([{ deviceId: 'light', field: 'power', value: 1 }]);
  }

  removeDraftAction(index: number): void {
    if (this.draftActions.length <= 1) {
      return;
    }
    const next: RuleAction[] = [];
    for (let i = 0; i < this.draftActions.length; i++) {
      if (i !== index) {
        next.push(cloneAction(this.draftActions[i]));
      }
    }
    this.draftActions = next;
  }

  draftActionValueText(action: RuleAction): string {
    return valueDisplay(action.field, action.value);
  }

  // -------------------------------------------------------------------------
  // 场景管理
  // -------------------------------------------------------------------------

  applyScenario(scenario: ScenarioPreset): void {
    this.execute('场景 · ' + scenario.name, cloneEnv(scenario.env));
    this.activeTab = 0;
  }

  saveCurrentAsScenario(): void {
    const name: string = this.newScenarioName.trim();
    if (name.length === 0) {
      this.toast('请先输入场景名称');
      return;
    }
    if (name.length > 12) {
      this.toast('场景名称不超过 12 个字符');
      return;
    }
    for (const s of this.scenarios) {
      if (s.name === name) {
        this.toast('已存在同名场景');
        return;
      }
    }
    if (this.scenarios.length >= 8) {
      this.toast('最多保存 8 个场景');
      return;
    }
    const preset: ScenarioPreset = {
      id: 'custom-' + Date.now(),
      name: name,
      description: '由当前模拟环境保存的自定义场景',
      env: cloneEnv(this.env)
    };
    this.scenarios = this.scenarios.concat([preset]);
    this.newScenarioName = '';
    this.persist();
    this.toast('场景「' + name + '」已保存');
  }

  isCustomScenario(scenario: ScenarioPreset): boolean {
    return scenario.id.indexOf('custom-') === 0;
  }

  deleteScenario(scenario: ScenarioPreset): void {
    if (!this.isCustomScenario(scenario)) {
      return;
    }
    const next: ScenarioPreset[] = [];
    for (const s of this.scenarios) {
      if (s.id !== scenario.id) {
        next.push(s);
      }
    }
    this.scenarios = next;
    this.persist();
    this.toast('场景已删除');
  }

  confirmClearLogs(): void {
    AlertDialog.show({
      title: '清空执行记录',
      message: '将删除全部历史演练记录，当前环境与设备状态不受影响。',
      primaryButton: {
        value: '取消',
        action: () => {
        }
      },
      secondaryButton: {
        value: '清空',
        fontColor: C_RED,
        action: () => {
          this.logs = [];
          this.persist();
          this.toast('执行记录已清空');
        }
      }
    });
  }

  confirmResetAll(): void {
    AlertDialog.show({
      title: '恢复默认数据',
      message: '将重置环境、设备、规则库、场景与执行记录，并覆盖本地存档。',
      primaryButton: {
        value: '取消',
        action: () => {
        }
      },
      secondaryButton: {
        value: '恢复默认',
        fontColor: C_RED,
        action: () => {
          this.resetAll();
        }
      }
    });
  }

  resetAll(): void {
    const def: AppState = createDefaultState();
    this.env = def.env;
    this.devices = def.devices;
    this.rules = def.rules;
    this.logs = def.logs;
    this.scenarios = def.scenarios;
    this.restored = false;
    this.notice = '已恢复默认数据与规则库';
    this.noticeKind = 'info';
    this.persist();
    this.toast('已恢复默认数据');
  }

  // -------------------------------------------------------------------------
  // 日志辅助
  // -------------------------------------------------------------------------

  outcomeLine(o: ActionOutcome): string {
    const target: string = deviceLabel(o.deviceId) + '·' + fieldLabel(o.field);
    if (!o.applied) {
      return target + ' ' + fieldValueCaption(o.field, o.value) + '，被高优先级规则跳过';
    }
    if (!o.changed) {
      return target + ' ' + fieldValueCaption(o.field, o.value) + '（保持原值）';
    }
    return target + ' ' + fieldValueCaption(o.field, o.beforeValue) + ' → ' + fieldValueCaption(o.field, o.afterValue);
  }

  conflictLine(c: ConflictRecord): string {
    return deviceLabel(c.deviceId) + '·' + fieldLabel(c.field) + '：「' + c.winnerRuleName + '」(P' + c.winnerPriority +
      ') 保留 ' + fieldValueCaption(c.field, c.keptValue) + '，覆盖「' + c.loserRuleName + '」(P' + c.loserPriority +
      ') 请求的 ' + fieldValueCaption(c.field, c.requestedValue);
  }

  enabledRuleCount(): number {
    let count: number = 0;
    for (const r of this.rules) {
      if (r.enabled) {
        count++;
      }
    }
    return count;
  }

  noticeBg(): string {
    if (this.noticeKind === 'ok') {
      return '#0E3A30';
    }
    if (this.noticeKind === 'warn') {
      return '#3A2A12';
    }
    return C_CARD2;
  }

  noticeBorder(): string {
    if (this.noticeKind === 'ok') {
      return '#1E6B57';
    }
    if (this.noticeKind === 'warn') {
      return '#7A5A1E';
    }
    return C_BORDER;
  }

  noticeColor(): string {
    if (this.noticeKind === 'ok') {
      return C_ACCENT;
    }
    if (this.noticeKind === 'warn') {
      return C_AMBER;
    }
    return C_TEXT;
  }

  noticeTag(): string {
    if (this.noticeKind === 'ok') {
      return '执行完成';
    }
    if (this.noticeKind === 'warn') {
      return '注意';
    }
    return '提示';
  }

  // -------------------------------------------------------------------------
  // 页面结构
  // -------------------------------------------------------------------------

  build() {
    Stack() {
      Column() {
        this.header()
        if (this.activeTab === 0) {
          this.dashboard()
        } else if (this.activeTab === 1) {
          this.rulesTab()
        } else if (this.activeTab === 2) {
          this.logsTab()
        } else {
          this.scenariosTab()
        }
        this.tabBar()
      }
      .width('100%')
      .height('100%')
      .backgroundColor(C_BG)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(C_BG)
    .bindSheet($$this.showEditor, this.ruleEditorSheet(), {
      height: 690,
      dragBar: true,
      showClose: false,
      backgroundColor: '#101A2E',
      maskColor: '#AA000000'
    })
  }

  @Builder
  header() {
    Row() {
      Column({ space: 2 }) {
        Text('智宿联动')
          .fontSize(24)
          .fontWeight(FontWeight.Bold)
          .fontColor(C_TEXT)
        Text('LINKLAB · 智能宿舍规则实验室')
          .fontSize(10)
          .letterSpacing(1.1)
          .fontColor(C_MUTED)
      }
      .alignItems(HorizontalAlign.Start)

      Blank()

      if (this.restored) {
        Row({ space: 4 }) {
          Text('●')
            .fontSize(8)
            .fontColor(C_ACCENT)
          Text('已恢复存档')
            .fontSize(10)
            .fontColor(C_ACCENT)
        }
        .padding({ left: 9, right: 9, top: 6, bottom: 6 })
        .backgroundColor('#12352F')
        .borderRadius(12)
      } else {
        Text('v1.0 · MOCK')
          .fontSize(10)
          .fontColor(C_MUTED)
          .padding({ left: 9, right: 9, top: 6, bottom: 6 })
          .backgroundColor(C_CARD)
          .borderRadius(12)
      }
    }
    .width('100%')
    .padding({ left: 18, right: 18, top: 10, bottom: 8 })
  }

  // ---------------------------- 控制台 ------------------------------------

  @Builder
  dashboard() {
    Scroll() {
      Column({ space: 12 }) {
        this.heroCard()
        if (this.notice.length > 0) {
          this.noticeBar()
        }
        this.envCard()
        this.deviceSection()
        if (this.logs.length > 0) {
          this.latestCard()
        }
        Blank().height(10)
      }
      .width('100%')
      .padding({ left: 16, right: 16 })
    }
    .layoutWeight(1)
    .width('100%')
    .scrollBar(BarState.Off)
    .edgeEffect(EdgeEffect.Spring)
  }

  @Builder
  heroCard() {
    Column({ space: 12 }) {
      Row() {
        Column({ space: 3 }) {
          Text('MOCK ENVIRONMENT')
            .fontSize(9)
            .letterSpacing(1.4)
            .fontColor('#8FE9D2')
          Text(this.currentScenarioLabel())
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor(C_TEXT)
        }
        .alignItems(HorizontalAlign.Start)

        Blank()

        Row({ space: 5 }) {
          Text(this.running ? 'RUNNING' : 'READY')
            .fontSize(9)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.running ? C_AMBER : C_ACCENT)
          Text('●')
            .fontSize(7)
            .fontColor(this.running ? C_AMBER : C_ACCENT)
        }
        .padding({ left: 8, right: 8, top: 5, bottom: 5 })
        .backgroundColor('#1A2C3E')
        .borderRadius(10)
      }
      .width('100%')

      Row() {
        Column({ space: 0 }) {
          Row({ space: 2 }) {
            Text('' + this.env.temperature)
              .fontSize(44)
              .fontWeight(FontWeight.Bold)
              .fontColor(C_TEXT)
            Text('°C')
              .fontSize(16)
              .fontColor('#A9C7E8')
              .margin({ top: 8 })
          }
          .alignItems(VerticalAlign.Top)

          Text('室内温度')
            .fontSize(10)
            .fontColor('#9DB6D6')
        }
        .alignItems(HorizontalAlign.Start)

        Blank()

        Column({ space: 6 }) {
          Text('光照 ' + this.env.light + ' lx')
            .fontSize(12)
            .fontColor('#D7E6FA')
          Text('AQI ' + this.env.aqi)
            .fontSize(12)
            .fontColor('#D7E6FA')
          Row({ space: 5 }) {
            Text('●')
              .fontSize(7)
              .fontColor(this.env.occupied === 1 ? C_ACCENT : '#7E93B5')
            Text(this.env.occupied === 1 ? '检测到有人' : '判定为无人')
              .fontSize(12)
              .fontColor('#D7E6FA')
          }
        }
        .alignItems(HorizontalAlign.End)
      }
      .width('100%')

      Button({ type: ButtonType.Normal, stateEffect: true }) {
        Row({ space: 8 }) {
          Text('▸')
            .fontSize(11)
            .fontColor(C_ACCENT_DARK)
          Text('运行联动引擎')
            .fontSize(15)
            .fontWeight(FontWeight.Bold)
            .fontColor(C_ACCENT_DARK)
          Text('EVALUATE')
            .fontSize(9)
            .letterSpacing(1)
            .fontColor('#0B4A3C')
        }
        .justifyContent(FlexAlign.Center)
      }
      .width('100%')
      .height(46)
      .backgroundColor(C_ACCENT)
      .borderRadius(13)
      .enabled(!this.running)
      .onClick(() => {
        this.execute(this.currentScenarioLabel(), null);
      })
    }
    .width('100%')
    .padding(16)
    .borderRadius(20)
    .linearGradient({
      angle: 135,
      colors: [['#17414C', 0.0], ['#14243C', 0.55], ['#141E33', 1.0]]
    })
    .border({ width: 1, color: '#2A4C62' })
  }

  @Builder
  noticeBar() {
    Row({ space: 8 }) {
      Text(this.noticeTag())
        .fontSize(9)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.noticeColor())
        .padding({ left: 6, right: 6, top: 3, bottom: 3 })
        .backgroundColor('#1A2C3E')
        .borderRadius(6)
      Text(this.notice)
        .fontSize(11)
        .fontColor(this.noticeColor())
        .layoutWeight(1)
    }
    .width('100%')
    .padding({ left: 12, right: 12, top: 9, bottom: 9 })
    .backgroundColor(this.noticeBg())
    .borderRadius(11)
    .border({ width: 1, color: this.noticeBorder() })
  }

  @Builder
  envCard() {
    Column({ space: 4 }) {
      Row() {
        Text('模拟环境调参')
          .fontSize(14)
          .fontWeight(FontWeight.Bold)
          .fontColor(C_TEXT)
        Blank()
        Text('拖动即时更新 Mock 数据')
          .fontSize(10)
          .fontColor(C_MUTED)
      }
      .width('100%')

      this.sliderRow('temperature', '温度', C_BLUE)
      this.sliderRow('light', '光照', C_AMBER)
      this.sliderRow('aqi', '空气质量 AQI', C_PURPLE)

      Row() {
        Column({ space: 2 }) {
          Text('室内有人')
            .fontSize(13)
            .fontColor(C_TEXT)
          Text(this.env.occupied === 1 ? '人体传感器：检测到活动，判定为有人' : '人体传感器：未检测到活动，判定为无人')
            .fontSize(10)
            .fontColor(C_MUTED)
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        Toggle({ type: ToggleType.Switch, isOn: this.env.occupied === 1 })
          .selectedColor(C_ACCENT)
          .switchPointColor('#FFFFFF')
          .onChange((isOn: boolean) => {
            this.setOccupied(isOn);
          })
      }
      .width('100%')
      .padding({ top: 6 })
    }
    .width('100%')
    .padding(14)
    .backgroundColor(C_CARD)
    .borderRadius(16)
    .border({ width: 1, color: C_BORDER })
  }

  @Builder
  sliderRow(metric: MetricKey, title: string, accent: string) {
    Column({ space: 2 }) {
      Row() {
        Text(title)
          .fontSize(12)
          .fontColor(C_TEXT)
        Blank()
        Text(this.envValueCaption(metric))
          .fontSize(12)
          .fontWeight(FontWeight.Bold)
          .fontColor(accent)
      }
      .width('100%')

      Slider({
        value: this.envMetricValue(metric),
        min: metricMin(metric),
        max: metricMax(metric),
        step: metricStep(metric),
        style: SliderStyle.OutSet
      })
        .width('100%')
        .trackColor('#22314F')
        .selectedColor(accent)
        .blockColor('#FFFFFF')
        .onChange((value: number, mode: SliderChangeMode) => {
          this.updateEnvFromSlider(metric, value, mode);
        })
    }
    .width('100%')
  }

  @Builder
  deviceSection() {
    Column({ space: 8 }) {
      Row() {
        Text('设备状态')
          .fontSize(14)
          .fontWeight(FontWeight.Bold)
          .fontColor(C_TEXT)
        Blank()
        Text('OUTPUT · 由规则引擎驱动')
          .fontSize(10)
          .fontColor(C_MUTED)
      }
      .width('100%')

      Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.SpaceBetween }) {
        ForEach(this.devices, (d: DeviceState) => {
          Column({ space: 8 }) {
            Row() {
              Text(deviceGlyph(d.id))
                .fontSize(14)
                .fontWeight(FontWeight.Bold)
                .fontColor(deviceAccent(d.id))
                .width(34)
                .height(34)
                .textAlign(TextAlign.Center)
                .backgroundColor(isDeviceActive(d) ? '#1B3550' : '#1A2740')
                .borderRadius(10)
              Blank()
              Row({ space: 4 }) {
                Text(isDeviceActive(d) ? '●' : '○')
                  .fontSize(8)
                  .fontColor(isDeviceActive(d) ? deviceAccent(d.id) : C_DIM)
                Text(isDeviceActive(d) ? '运行中' : '待机')
                  .fontSize(9)
                  .fontColor(isDeviceActive(d) ? deviceAccent(d.id) : C_DIM)
              }
            }
            .width('100%')

            Column({ space: 2 }) {
              Text(d.name)
                .fontSize(14)
                .fontWeight(FontWeight.Bold)
                .fontColor(C_TEXT)
              Text(deviceStateText(d))
                .fontSize(10)
                .fontColor(isDeviceActive(d) ? '#C9E6FF' : C_MUTED)
            }
            .alignItems(HorizontalAlign.Start)
            .width('100%')
          }
          .width('48.5%')
          .padding(12)
          .margin({ bottom: 10 })
          .backgroundColor(C_CARD)
          .borderRadius(14)
          .border({ width: 1, color: isDeviceActive(d) ? '#2E5A72' : C_BORDER })
          .animation({ duration: 240, curve: Curve.EaseOut })
        }, (d: DeviceState) => d.id + '-' + deviceShortText(d))
      }
      .width('100%')
    }
    .width('100%')
  }

  @Builder
  latestCard() {
    Row() {
      Column({ space: 3 }) {
        Text('上次执行 · ' + formatClock(this.logs[0].timestamp) + ' · ' + this.logs[0].scenarioName)
          .fontSize(10)
          .fontColor(C_MUTED)
        Text(this.logs[0].summary)
          .fontSize(12)
          .fontColor(C_TEXT)
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      Text('查看记录 ›')
        .fontSize(11)
        .fontColor(C_ACCENT)
    }
    .width('100%')
    .padding(12)
    .backgroundColor(C_CARD)
    .borderRadius(12)
    .border({ width: 1, color: C_BORDER })
    .onClick(() => {
      this.activeTab = 2;
    })
  }

  // ---------------------------- 规则页 ------------------------------------

  @Builder
  rulesTab() {
    Column({ space: 10 }) {
      Row() {
        Column({ space: 2 }) {
          Text('规则库')
            .fontSize(18)
            .fontWeight(FontWeight.Bold)
            .fontColor(C_TEXT)
          Text('共 ' + this.rules.length + ' 条 · 启用 ' + this.enabledRuleCount() + ' 条 · 高优先级先执行')
            .fontSize(10)
            .fontColor(C_MUTED)
        }
        .alignItems(HorizontalAlign.Start)

        Blank()

        Button('＋ 新建规则', { type: ButtonType.Normal })
          .height(34)
          .fontSize(12)
          .fontWeight(FontWeight.Medium)
          .fontColor(C_ACCENT_DARK)
          .backgroundColor(C_ACCENT)
          .borderRadius(10)
          .onClick(() => {
            this.openNewRule();
          })
      }
      .width('100%')
      .padding({ left: 18, right: 18, top: 6 })

      if (this.rules.length === 0) {
        Column({ space: 12 }) {
          Text('规则库为空')
            .fontSize(16)
            .fontWeight(FontWeight.Bold)
            .fontColor(C_TEXT)
          Text('新建一条规则，或恢复默认规则库开始演练。')
            .fontSize(12)
            .fontColor(C_MUTED)
          Button('恢复默认规则库', { type: ButtonType.Normal })
            .height(38)
            .fontSize(13)
            .fontColor(C_ACCENT_DARK)
            .backgroundColor(C_ACCENT)
            .borderRadius(10)
            .onClick(() => {
              const def: AppState = createDefaultState();
              this.rules = def.rules;
              this.persist();
              this.toast('已恢复默认规则库');
            })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else {
        List({ space: 10 }) {
          ForEach(this.rules, (rule: Rule) => {
            ListItem() {
              this.ruleCard(rule)
            }
          }, (rule: Rule) => rule.id + '-' + (rule.enabled ? '1' : '0') + '-' + rule.priority + '-' + rule.conditions.length + '-' + rule.actions.length + rule.name)
        }
        .layoutWeight(1)
        .width('100%')
        .padding({ left: 16, right: 16 })
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring)

        Text('裁决规则：优先级高者先执行并占用设备属性；同优先级时规则编号较大者优先；被跳过的动作会记入冲突日志。')
          .fontSize(10)
          .fontColor(C_MUTED)
          .padding({ left: 18, right: 18, bottom: 8 })
      }
    }
    .layoutWeight(1)
    .width('100%')
  }

  @Builder
  ruleCard(rule: Rule) {
    Column({ space: 8 }) {
      Row() {
        Column({ space: 4 }) {
          Row({ space: 6 }) {
            Text('P' + rule.priority)
              .fontSize(10)
              .fontWeight(FontWeight.Bold)
              .fontColor(rule.priority >= 80 ? C_AMBER : C_ACCENT)
              .padding({ left: 6, right: 6, top: 2, bottom: 2 })
              .backgroundColor('#20304D')
              .borderRadius(6)
            Text(rule.name)
              .fontSize(15)
              .fontWeight(FontWeight.Bold)
              .fontColor(rule.enabled ? C_TEXT : C_MUTED)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }
          Text(rule.description)
            .fontSize(10)
            .fontColor(C_MUTED)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        Toggle({ type: ToggleType.Switch, isOn: rule.enabled })
          .selectedColor(C_ACCENT)
          .onChange((isOn: boolean) => {
            this.toggleRule(rule.id, isOn);
          })
      }
      .width('100%')
      .alignItems(VerticalAlign.Top)

      Row({ space: 6 }) {
        Text('当')
          .fontSize(10)
          .fontColor(C_MUTED)
          .margin({ top: 4 })
        Flex({ wrap: FlexWrap.Wrap }) {
          ForEach(rule.conditions, (cond: Condition, index: number) => {
            Text(conditionText(cond))
              .fontSize(11)
              .fontColor('#BEEBFF')
              .padding({ left: 7, right: 7, top: 3, bottom: 3 })
              .backgroundColor('#16324A')
              .borderRadius(6)
              .margin({ right: 5, bottom: 4 })
          }, (cond: Condition, index: number) => rule.id + '-c' + index + conditionText(cond))
        }
        .layoutWeight(1)
      }
      .width('100%')
      .alignItems(VerticalAlign.Top)

      Row({ space: 6 }) {
        Text('则')
          .fontSize(10)
          .fontColor(C_MUTED)
          .margin({ top: 4 })
        Flex({ wrap: FlexWrap.Wrap }) {
          ForEach(rule.actions, (action: RuleAction, index: number) => {
            Text(actionText(action))
              .fontSize(11)
              .fontColor('#D7F7EA')
              .padding({ left: 7, right: 7, top: 3, bottom: 3 })
              .backgroundColor('#13392F')
              .borderRadius(6)
              .margin({ right: 5, bottom: 4 })
          }, (action: RuleAction, index: number) => rule.id + '-a' + index + actionText(action))
        }
        .layoutWeight(1)
      }
      .width('100%')
      .alignItems(VerticalAlign.Top)

      if (this.conflictHintFor(rule.id).length > 0) {
        Row({ space: 5 }) {
          Text('冲突')
            .fontSize(9)
            .fontWeight(FontWeight.Bold)
            .fontColor(C_AMBER)
            .padding({ left: 5, right: 5, top: 2, bottom: 2 })
            .backgroundColor('#3A2A12')
            .borderRadius(5)
          Text(this.conflictHintFor(rule.id))
            .fontSize(10)
            .fontColor(C_AMBER)
            .layoutWeight(1)
        }
        .width('100%')
        .alignItems(VerticalAlign.Top)
      }

      if (!rule.enabled) {
        Text('已停用 · 规则引擎执行时跳过此规则')
          .fontSize(10)
          .fontColor(C_DIM)
      }

      Divider()
        .color('#22314F')

      Row() {
        Text(rule.id)
          .fontSize(10)
          .fontColor(C_DIM)
        Blank()
        Text('编辑')
          .fontSize(12)
          .fontColor(C_ACCENT)
          .padding({ left: 12, right: 12, top: 5, bottom: 5 })
          .onClick(() => {
            this.openEditRule(rule);
          })
        Text('删除')
          .fontSize(12)
          .fontColor(C_RED)
          .padding({ left: 10, right: 4, top: 5, bottom: 5 })
          .onClick(() => {
            this.confirmDeleteRule(rule);
          })
      }
      .width('100%')
    }
    .width('100%')
    .padding(12)
    .backgroundColor(C_CARD)
    .borderRadius(14)
    .border({ width: 1, color: rule.enabled ? C_BORDER : '#1B2942' })
    .opacity(rule.enabled ? 1 : 0.72)
  }

  // ---------------------------- 记录页 ------------------------------------

  @Builder
  logsTab() {
    Column({ space: 8 }) {
      Row() {
        Column({ space: 2 }) {
          Text('执行记录')
            .fontSize(18)
            .fontWeight(FontWeight.Bold)
            .fontColor(C_TEXT)
          Text('记录每次演练的命中条件、动作顺序与冲突裁决')
            .fontSize(10)
            .fontColor(C_MUTED)
        }
        .alignItems(HorizontalAlign.Start)

        Blank()

        if (this.logs.length > 0) {
          Text('清空')
            .fontSize(12)
            .fontColor(C_RED)
            .padding({ left: 10, right: 6, top: 6, bottom: 6 })
            .onClick(() => {
              this.confirmClearLogs();
            })
        }
      }
      .width('100%')
      .padding({ left: 18, right: 18, top: 6 })

      if (this.logs.length === 0) {
        Column({ space: 10 }) {
          Text('◷')
            .fontSize(34)
            .fontColor(C_DIM)
          Text('还没有执行记录')
            .fontSize(15)
            .fontWeight(FontWeight.Bold)
            .fontColor(C_TEXT)
          Text('回到控制台调整 Mock 环境，点击“运行联动引擎”后，这里会记录完整执行过程。')
            .fontSize(11)
            .fontColor(C_MUTED)
            .textAlign(TextAlign.Center)
            .padding({ left: 30, right: 30 })
          Button('去控制台', { type: ButtonType.Normal })
            .height(36)
            .fontSize(12)
            .fontColor(C_ACCENT_DARK)
            .backgroundColor(C_ACCENT)
            .borderRadius(10)
            .onClick(() => {
              this.activeTab = 0;
            })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else {
        List({ space: 10 }) {
          ForEach(this.logs, (log: ExecutionLog) => {
            ListItem() {
              this.logCard(log)
            }
          }, (log: ExecutionLog) => log.id)
        }
        .layoutWeight(1)
        .width('100%')
        .padding({ left: 16, right: 16 })
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring)
      }
    }
    .layoutWeight(1)
    .width('100%')
  }

  @Builder
  logCard(log: ExecutionLog) {
    Column({ space: 8 }) {
      Row() {
        Column({ space: 2 }) {
          Text(formatClock(log.timestamp))
            .fontSize(17)
            .fontWeight(FontWeight.Bold)
            .fontColor(C_TEXT)
          Text(formatDateTime(log.timestamp))
            .fontSize(9)
            .fontColor(C_DIM)
        }
        .alignItems(HorizontalAlign.Start)

        Blank()

        Text(log.scenarioName)
          .fontSize(10)
          .fontColor(C_ACCENT)
          .padding({ left: 8, right: 8, top: 4, bottom: 4 })
          .backgroundColor('#12352F')
          .borderRadius(10)
      }
      .width('100%')

      Text(log.summary)
        .fontSize(12)
        .fontWeight(FontWeight.Medium)
        .fontColor(C_TEXT)

      Text('环境快照 · ' + envSummary(log.env))
        .fontSize(10)
        .fontColor(C_MUTED)

      Column({ space: 4 }) {
        Text('命中规则（执行顺序）')
          .fontSize(9)
          .fontColor(C_DIM)
        if (log.traces.length === 0) {
          Text('无规则命中，全部设备保持原状态')
            .fontSize(11)
            .fontColor(C_MUTED)
        } else {
          ForEach(log.traces, (trace: RuleTrace, index: number) => {
            Column({ space: 2 }) {
              Text((index + 1) + '. ' + trace.ruleName + ' · P' + trace.priority)
                .fontSize(11)
                .fontWeight(FontWeight.Medium)
                .fontColor('#DCE9FF')
              Text(this.traceConditionLine(trace))
                .fontSize(10)
                .fontColor(C_MUTED)
            }
            .alignItems(HorizontalAlign.Start)
            .width('100%')
          }, (trace: RuleTrace, index: number) => log.id + '-t' + index + trace.ruleId)
        }
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .padding(9)
      .backgroundColor(C_INPUT)
      .borderRadius(9)

      Column({ space: 4 }) {
        Text('动作执行明细')
          .fontSize(9)
          .fontColor(C_DIM)
        if (log.outcomes.length === 0) {
          Text('没有需要执行的动作')
            .fontSize(11)
            .fontColor(C_MUTED)
        } else {
          ForEach(log.outcomes, (outcome: ActionOutcome, index: number) => {
            Row({ space: 6 }) {
              Text('#' + outcome.seq)
                .fontSize(9)
                .fontColor(C_DIM)
                .width(20)
              Text(outcome.ruleName + ' · ' + this.outcomeLine(outcome))
                .fontSize(10)
                .fontColor(outcome.applied ? '#DCE9FF' : C_AMBER)
                .layoutWeight(1)
              Text(outcome.applied ? (outcome.changed ? '生效' : '保持') : '跳过')
                .fontSize(9)
                .fontColor(outcome.applied ? C_ACCENT : C_AMBER)
                .padding({ left: 5, right: 5, top: 2, bottom: 2 })
                .backgroundColor(outcome.applied ? '#12352F' : '#3A2A12')
                .borderRadius(5)
            }
            .width('100%')
            .alignItems(VerticalAlign.Top)
          }, (outcome: ActionOutcome, index: number) => log.id + '-o' + outcome.seq)
        }
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .padding(9)
      .backgroundColor(C_INPUT)
      .borderRadius(9)

      if (log.conflicts.length > 0) {
        Column({ space: 4 }) {
          Text('冲突裁决（' + log.conflicts.length + ' 处）')
            .fontSize(9)
            .fontWeight(FontWeight.Bold)
            .fontColor(C_AMBER)
          ForEach(log.conflicts, (conflict: ConflictRecord, index: number) => {
            Text('· ' + this.conflictLine(conflict))
              .fontSize(10)
              .fontColor('#FFD58A')
              .width('100%')
          }, (conflict: ConflictRecord, index: number) => log.id + '-x' + index)
        }
        .width('100%')
        .padding(9)
        .backgroundColor('#2E2412')
        .borderRadius(9)
        .alignItems(HorizontalAlign.Start)
      }

      Column({ space: 4 }) {
        Text('执行后设备状态')
          .fontSize(9)
          .fontColor(C_DIM)
        Text(this.deviceSummaryText(log.devicesAfter))
          .fontSize(10)
          .fontColor(C_MUTED)
          .width('100%')
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .padding(13)
    .backgroundColor(C_CARD)
    .borderRadius(14)
    .border({ width: 1, color: log.conflicts.length > 0 ? '#4A3A1E' : C_BORDER })
  }

  traceConditionLine(trace: RuleTrace): string {
    let text: string = '';
    for (let i = 0; i < trace.conditions.length; i++) {
      const c = trace.conditions[i];
      if (i > 0) {
        text += ' 且 ';
      }
      if (c.metric === 'occupied') {
        text += '室内' + (c.actual === 1 ? '有人' : '无人') + (c.matched ? ' ✓' : ' ✗');
      } else {
        text += metricLabel(c.metric) + ' 实测 ' + c.actual + metricUnit(c.metric) + ' ' +
          (c.matched ? '满足 ✓' : '不满足 ✗');
      }
    }
    return text;
  }

  deviceSummaryText(devices: DeviceState[]): string {
    let text: string = '';
    for (let i = 0; i < devices.length; i++) {
      if (i > 0) {
        text += ' / ';
      }
      text += deviceShortText(devices[i]);
    }
    return text;
  }

  // ---------------------------- 场景页 ------------------------------------

  @Builder
  scenariosTab() {
    Column({ space: 10 }) {
      Row() {
        Column({ space: 2 }) {
          Text('演练场景')
            .fontSize(18)
            .fontWeight(FontWeight.Bold)
            .fontColor(C_TEXT)
          Text('一键载入环境并运行规则引擎，观察设备联动与冲突裁决')
            .fontSize(10)
            .fontColor(C_MUTED)
        }
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      .padding({ left: 18, right: 18, top: 6 })

      List({ space: 10 }) {
        ForEach(this.scenarios, (scenario: ScenarioPreset) => {
          ListItem() {
            this.scenarioCard(scenario)
          }
        }, (scenario: ScenarioPreset) => scenario.id + scenario.name + scenario.env.temperature + '-' + scenario.env.light)

        ListItem() {
          this.saveScenarioCard()
        }

        ListItem() {
          this.dataCard()
        }
      }
      .layoutWeight(1)
      .width('100%')
      .padding({ left: 16, right: 16, bottom: 8 })
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)
    }
    .layoutWeight(1)
    .width('100%')
  }

  @Builder
  scenarioCard(scenario: ScenarioPreset) {
    Column({ space: 8 }) {
      Row() {
        Column({ space: 3 }) {
          Row({ space: 6 }) {
            Text(scenario.name)
              .fontSize(15)
              .fontWeight(FontWeight.Bold)
              .fontColor(C_TEXT)
            if (this.isCustomScenario(scenario)) {
              Text('自定义')
                .fontSize(9)
                .fontColor(C_BLUE)
                .padding({ left: 5, right: 5, top: 2, bottom: 2 })
                .backgroundColor('#16324A')
                .borderRadius(5)
            } else {
              Text('预设')
                .fontSize(9)
                .fontColor(C_ACCENT)
                .padding({ left: 5, right: 5, top: 2, bottom: 2 })
                .backgroundColor('#12352F')
                .borderRadius(5)
            }
          }
          Text(scenario.description)
            .fontSize(10)
            .fontColor(C_MUTED)
            .width('100%')
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        if (this.isCustomScenario(scenario)) {
          Text('删除')
            .fontSize(10)
            .fontColor(C_RED)
            .padding({ left: 8, right: 2, top: 4, bottom: 4 })
            .onClick(() => {
              this.deleteScenario(scenario);
            })
        }
      }
      .width('100%')
      .alignItems(VerticalAlign.Top)

      Flex({ wrap: FlexWrap.Wrap }) {
        Text('温度 ' + scenario.env.temperature + '°C')
          .fontSize(10)
          .fontColor('#C9E6FF')
          .padding({ left: 7, right: 7, top: 3, bottom: 3 })
          .backgroundColor('#16324A')
          .borderRadius(6)
          .margin({ right: 5, bottom: 4 })
        Text('光照 ' + scenario.env.light + ' lx')
          .fontSize(10)
          .fontColor('#C9E6FF')
          .padding({ left: 7, right: 7, top: 3, bottom: 3 })
          .backgroundColor('#16324A')
          .borderRadius(6)
          .margin({ right: 5, bottom: 4 })
        Text('AQI ' + scenario.env.aqi)
          .fontSize(10)
          .fontColor('#C9E6FF')
          .padding({ left: 7, right: 7, top: 3, bottom: 3 })
          .backgroundColor('#16324A')
          .borderRadius(6)
          .margin({ right: 5, bottom: 4 })
        Text(scenario.env.occupied === 1 ? '有人' : '无人')
          .fontSize(10)
          .fontColor(scenario.env.occupied === 1 ? C_ACCENT : '#C9E6FF')
          .padding({ left: 7, right: 7, top: 3, bottom: 3 })
          .backgroundColor(scenario.env.occupied === 1 ? '#12352F' : '#16324A')
          .borderRadius(6)
          .margin({ right: 5, bottom: 4 })
      }
      .width('100%')

      Button('载入并运行  ▸', { type: ButtonType.Normal })
        .width('100%')
        .height(38)
        .fontSize(12)
        .fontWeight(FontWeight.Bold)
        .fontColor(C_ACCENT_DARK)
        .backgroundColor(C_ACCENT)
        .borderRadius(10)
        .onClick(() => {
          this.applyScenario(scenario);
        })
    }
    .width('100%')
    .padding(13)
    .backgroundColor(C_CARD)
    .borderRadius(14)
    .border({ width: 1, color: C_BORDER })
  }

  @Builder
  saveScenarioCard() {
    Column({ space: 8 }) {
      Text('保存当前环境为场景')
        .fontSize(13)
        .fontWeight(FontWeight.Bold)
        .fontColor(C_TEXT)
      Text('当前环境：' + envSummary(this.env))
        .fontSize(10)
        .fontColor(C_MUTED)
      Row({ space: 8 }) {
        TextInput({ text: this.newScenarioName, placeholder: '输入场景名称，如：周末观影' })
          .layoutWeight(1)
          .height(40)
          .fontSize(12)
          .fontColor(C_TEXT)
          .placeholderColor(C_DIM)
          .backgroundColor(C_CARD2)
          .borderRadius(10)
          .onChange((value: string) => {
            this.newScenarioName = value;
          })
        Button('保存', { type: ButtonType.Normal })
          .height(40)
          .fontSize(12)
          .fontWeight(FontWeight.Bold)
          .fontColor(C_ACCENT)
          .backgroundColor('#12352F')
          .borderRadius(10)
          .onClick(() => {
            this.saveCurrentAsScenario();
          })
      }
      .width('100%')
    }
    .width('100%')
    .padding(13)
    .backgroundColor(C_CARD)
    .borderRadius(14)
    .border({ width: 1, color: C_BORDER })
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  dataCard() {
    Column({ space: 8 }) {
      Text('数据与存储')
        .fontSize(13)
        .fontWeight(FontWeight.Bold)
        .fontColor(C_TEXT)
      Text('存储方式：Preferences（linklab_store / app_state_v1）')
        .fontSize(10)
        .fontColor(C_MUTED)
      Text('自动保存：模拟环境、设备状态、规则库、自定义场景与最近 20 条执行记录；关闭应用进程后重新打开即可恢复。')
        .fontSize(10)
        .fontColor(C_MUTED)
        .lineHeight(15)
      Row() {
        Text('当前存档：' + (this.restored ? '已从本地恢复' : '本次为默认/新存档'))
          .fontSize(10)
          .fontColor(this.restored ? C_ACCENT : C_MUTED)
        Blank()
        Button('恢复默认数据', { type: ButtonType.Normal })
          .height(32)
          .fontSize(11)
          .fontColor(C_RED)
          .backgroundColor('#2E1B22')
          .borderRadius(9)
          .onClick(() => {
            this.confirmResetAll();
          })
      }
      .width('100%')
    }
    .width('100%')
    .padding(13)
    .backgroundColor(C_CARD)
    .borderRadius(14)
    .border({ width: 1, color: C_BORDER })
    .alignItems(HorizontalAlign.Start)
  }

  // ---------------------------- 底部导航 ----------------------------------

  @Builder
  tabBar() {
    Row() {
      this.tabItem(0, '◉', '控制台')
      this.tabItem(1, '☰', '规则')
      this.tabItem(2, '◷', '记录')
      this.tabItem(3, '◇', '场景')
    }
    .width('100%')
    .height(62)
    .backgroundColor('#0D1628')
    .border({ width: { top: 1 }, color: '#1B2A45' })
    .padding({ left: 6, right: 6 })
  }

  @Builder
  tabItem(index: number, glyph: string, label: string) {
    Column({ space: 3 }) {
      Text(glyph)
        .fontSize(17)
        .fontColor(this.activeTab === index ? C_ACCENT : '#6C82A6')
      Text(label)
        .fontSize(10)
        .fontWeight(this.activeTab === index ? FontWeight.Bold : FontWeight.Normal)
        .fontColor(this.activeTab === index ? C_ACCENT : '#6C82A6')
      Row()
        .width(14)
        .height(2)
        .borderRadius(1)
        .backgroundColor(this.activeTab === index ? C_ACCENT : '#00000000')
    }
    .layoutWeight(1)
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .onClick(() => {
      this.activeTab = index;
    })
  }

  // ---------------------------- 规则编辑 Sheet ----------------------------

  @Builder
  ruleEditorSheet() {
    Column() {
      Row() {
        Text(this.editorNew ? '新建联动规则' : '编辑联动规则')
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor(C_TEXT)
        Blank()
        Text('保存后立即生效并写入存档')
          .fontSize(10)
          .fontColor(C_MUTED)
      }
      .width('100%')
      .padding({ left: 18, right: 18, top: 4, bottom: 10 })

      Scroll() {
        Column({ space: 12 }) {
          Column({ space: 6 }) {
            Text('规则名称')
              .fontSize(11)
              .fontColor(C_MUTED)
            TextInput({ text: this.draftName, placeholder: '例如：午休自动拉帘' })
              .height(42)
              .fontSize(14)
              .fontColor(C_TEXT)
              .placeholderColor(C_DIM)
              .backgroundColor(C_CARD2)
              .borderRadius(10)
              .onChange((value: string) => {
                this.draftName = value;
              })
            Text('规则说明（可选）')
              .fontSize(11)
              .fontColor(C_MUTED)
              .margin({ top: 4 })
            TextInput({ text: this.draftDesc, placeholder: '一句话描述这条规则的用途' })
              .height(42)
              .fontSize(13)
              .fontColor(C_TEXT)
              .placeholderColor(C_DIM)
              .backgroundColor(C_CARD2)
              .borderRadius(10)
              .onChange((value: string) => {
                this.draftDesc = value;
              })
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)

          Column({ space: 4 }) {
            Row() {
              Text('优先级')
                .fontSize(12)
                .fontColor(C_TEXT)
              Text('数字越大越优先（0-100）')
                .fontSize(10)
                .fontColor(C_MUTED)
                .margin({ left: 6 })
              Blank()
              Text('P' + this.draftPriority)
                .fontSize(12)
                .fontWeight(FontWeight.Bold)
                .fontColor(C_AMBER)
            }
            .width('100%')

            Slider({
              value: this.draftPriority,
              min: 0,
              max: 100,
              step: 5,
              style: SliderStyle.OutSet
            })
              .width('100%')
              .trackColor('#22314F')
              .selectedColor(C_AMBER)
              .blockColor('#FFFFFF')
              .onChange((value: number, mode: SliderChangeMode) => {
                this.draftPriority = Math.round(value);
              })

            Row() {
              Text('启用规则')
                .fontSize(12)
                .fontColor(C_TEXT)
              Blank()
              Toggle({ type: ToggleType.Switch, isOn: this.draftEnabled })
                .selectedColor(C_ACCENT)
                .onChange((isOn: boolean) => {
                  this.draftEnabled = isOn;
                })
            }
            .width('100%')
          }
          .width('100%')

          Row() {
            Text('触发条件（全部满足才触发）')
              .fontSize(12)
              .fontWeight(FontWeight.Bold)
              .fontColor(C_TEXT)
            Blank()
            Text('最多 2 个')
              .fontSize(10)
              .fontColor(C_MUTED)
          }
          .width('100%')

          ForEach(this.draftConditions, (cond: Condition, index: number) => {
            this.conditionEditorRow(cond, index)
          }, (cond: Condition, index: number) => 'dc-' + index + '-' + this.conditionKey(cond))

          if (this.draftConditions.length < 2) {
            Button('＋ 添加条件（双条件 AND）', { type: ButtonType.Normal })
              .height(34)
              .fontSize(12)
              .fontColor(C_ACCENT)
              .backgroundColor('#12352F')
              .borderRadius(9)
              .onClick(() => {
                this.addDraftCondition();
              })
          }

          Row() {
            Text('设备动作')
              .fontSize(12)
              .fontWeight(FontWeight.Bold)
              .fontColor(C_TEXT)
            Blank()
            Text('最多 5 个')
              .fontSize(10)
              .fontColor(C_MUTED)
          }
          .width('100%')
          .margin({ top: 4 })

          ForEach(this.draftActions, (action: RuleAction, index: number) => {
            this.actionEditorRow(action, index)
          }, (action: RuleAction, index: number) => 'da-' + index + '-' + this.actionKey(action))

          if (this.draftActions.length < 5) {
            Button('＋ 添加动作', { type: ButtonType.Normal })
              .height(34)
              .fontSize(12)
              .fontColor(C_ACCENT)
              .backgroundColor('#12352F')
              .borderRadius(9)
              .onClick(() => {
                this.addDraftAction();
              })
          }

        }
        .width('100%')
        .padding({ left: 18, right: 18, bottom: 14 })
      }
      .layoutWeight(1)
      .width('100%')
      .scrollBar(BarState.Off)

      if (this.draftError.length > 0) {
        Row({ space: 6 }) {
          Text('!')
            .fontSize(12)
            .fontWeight(FontWeight.Bold)
            .fontColor(C_RED)
          Text(this.draftError)
            .fontSize(11)
            .fontColor(C_RED)
            .layoutWeight(1)
        }
        .width('100%')
        .padding({ left: 18, right: 18, top: 8 })
      }

      Row({ space: 10 }) {
        Button('取消', { type: ButtonType.Normal })
          .layoutWeight(1)
          .height(44)
          .fontSize(14)
          .fontColor(C_TEXT)
          .backgroundColor(C_CARD2)
          .borderRadius(12)
          .onClick(() => {
            this.showEditor = false;
          })
        Button('保存规则', { type: ButtonType.Normal })
          .layoutWeight(1.4)
          .height(44)
          .fontSize(14)
          .fontWeight(FontWeight.Bold)
          .fontColor(C_ACCENT_DARK)
          .backgroundColor(C_ACCENT)
          .borderRadius(12)
          .onClick(() => {
            this.saveDraftRule();
          })
      }
      .width('100%')
      .padding({ left: 18, right: 18, top: 10, bottom: 18 })
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  conditionEditorRow(cond: Condition, index: number) {
    Column({ space: 8 }) {
      Row() {
        Text('条件 ' + (index + 1))
          .fontSize(10)
          .fontColor(C_MUTED)
        Blank()
        if (this.draftConditions.length > 1) {
          Text('移除')
            .fontSize(10)
            .fontColor(C_RED)
            .onClick(() => {
              this.removeDraftCondition(index);
            })
        }
      }
      .width('100%')

      Row({ space: 6 }) {
        Select([{ value: '温度' }, { value: '光照' }, { value: 'AQI' }, { value: '有人' }])
          .selected(this.metricSelectIndex(cond.metric))
          .value(metricLabel(cond.metric))
          .font({ size: 12 })
          .fontColor(C_TEXT)
          .backgroundColor(C_CARD2)
          .borderRadius(8)
          .height(36)
          .layoutWeight(1)
          .onSelect((index2: number, value: string) => {
            this.changeDraftConditionMetric(index, this.metricFromIndex(index2));
          })

        Select([{ value: '≥' }, { value: '≤' }, { value: '>' }, { value: '<' }, { value: '=' }, { value: '≠' }])
          .selected(this.operatorSelectIndex(cond.operator))
          .value(operatorSymbol(cond.operator))
          .font({ size: 12 })
          .fontColor(C_TEXT)
          .backgroundColor(C_CARD2)
          .borderRadius(8)
          .height(36)
          .width(54)
          .onSelect((index2: number, value: string) => {
            this.changeDraftConditionOperator(index, this.operatorFromIndex(index2));
          })

        Row({ space: 0 }) {
          Text('−')
            .fontSize(18)
            .fontColor(C_TEXT)
            .width(28)
            .height(36)
            .textAlign(TextAlign.Center)
            .backgroundColor('#22314F')
            .borderRadius({ topLeft: 8, bottomLeft: 8 })
            .onClick(() => {
              this.stepDraftCondition(index, -1);
            })
          Text(this.draftConditionValueText(cond))
            .fontSize(12)
            .fontColor(C_TEXT)
            .width(56)
            .height(36)
            .textAlign(TextAlign.Center)
            .backgroundColor(C_CARD2)
          Text('＋')
            .fontSize(15)
            .fontColor(C_TEXT)
            .width(28)
            .height(36)
            .textAlign(TextAlign.Center)
            .backgroundColor('#22314F')
            .borderRadius({ topRight: 8, bottomRight: 8 })
            .onClick(() => {
              this.stepDraftCondition(index, 1);
            })
        }
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
    }
    .width('100%')
    .padding(10)
    .backgroundColor(C_INPUT)
    .borderRadius(10)
  }

  @Builder
  actionEditorRow(action: RuleAction, index: number) {
    Column({ space: 8 }) {
      Row() {
        Text('动作 ' + (index + 1))
          .fontSize(10)
          .fontColor(C_MUTED)
        Blank()
        if (this.draftActions.length > 1) {
          Text('移除')
            .fontSize(10)
            .fontColor(C_RED)
            .onClick(() => {
              this.removeDraftAction(index);
            })
        }
      }
      .width('100%')

      Row({ space: 6 }) {
        Select([{ value: '空调' }, { value: '照明灯' }, { value: '窗帘' }, { value: '净化器' }])
          .selected(this.deviceSelectIndex(action.deviceId))
          .value(deviceLabel(action.deviceId))
          .font({ size: 12 })
          .fontColor(C_TEXT)
          .backgroundColor(C_CARD2)
          .borderRadius(8)
          .height(36)
          .layoutWeight(1)
          .onSelect((index2: number, value: string) => {
            this.changeDraftActionDevice(index, this.deviceFromIndex(index2));
          })

        Select(this.fieldOptions(action.deviceId))
          .selected(this.fieldSelectIndex(action))
          .value(fieldLabel(action.field))
          .font({ size: 12 })
          .fontColor(C_TEXT)
          .backgroundColor(C_CARD2)
          .borderRadius(8)
          .height(36)
          .layoutWeight(1)
          .onSelect((index2: number, value: string) => {
            this.changeDraftActionField(index, this.fieldFromIndex(action.deviceId, index2));
          })
      }
      .width('100%')

      if (action.field === 'power') {
        Row({ space: 8 }) {
          Button('开启', { type: ButtonType.Normal })
            .layoutWeight(1)
            .height(34)
            .fontSize(12)
            .fontColor(action.value === 1 ? C_ACCENT_DARK : C_TEXT)
            .backgroundColor(action.value === 1 ? C_ACCENT : C_CARD2)
            .borderRadius(8)
            .onClick(() => {
              this.changeDraftActionValue(index, 1);
            })
          Button('关闭', { type: ButtonType.Normal })
            .layoutWeight(1)
            .height(34)
            .fontSize(12)
            .fontColor(action.value === 0 ? C_RED : C_TEXT)
            .backgroundColor(action.value === 0 ? '#3A1E26' : C_CARD2)
            .borderRadius(8)
            .onClick(() => {
              this.changeDraftActionValue(index, 0);
            })
        }
        .width('100%')
      } else {
        Row({ space: 0 }) {
          Text('−')
            .fontSize(18)
            .fontColor(C_TEXT)
            .width(36)
            .height(36)
            .textAlign(TextAlign.Center)
            .backgroundColor('#22314F')
            .borderRadius({ topLeft: 8, bottomLeft: 8 })
            .onClick(() => {
              this.stepDraftAction(index, -1);
            })
          Text(this.draftActionValueText(action))
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor(C_TEXT)
            .layoutWeight(1)
            .height(36)
            .textAlign(TextAlign.Center)
            .backgroundColor(C_CARD2)
          Text('＋')
            .fontSize(15)
            .fontColor(C_TEXT)
            .width(36)
            .height(36)
            .textAlign(TextAlign.Center)
            .backgroundColor('#22314F')
            .borderRadius({ topRight: 8, bottomRight: 8 })
            .onClick(() => {
              this.stepDraftAction(index, 1);
            })
        }
        .width('100%')
      }
    }
    .width('100%')
    .padding(10)
    .backgroundColor(C_INPUT)
    .borderRadius(10)
  }
}
