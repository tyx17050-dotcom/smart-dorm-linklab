import { describe, expect, it } from '@ohos/hypium';
import {
  AppState,
  Condition,
  DeviceState,
  EnvState,
  ExecutionLog,
  Rule,
  RuleAction,
  cloneDevices,
  cloneEnv,
  cloneRules,
  createDefaultDevices,
  createDefaultEnv,
  createDefaultRules,
  createDefaultState
} from '../main/ets/domain/Models';
import { findRuleConflicts, runEngine, validateRule, validateRules } from '../main/ets/domain/RuleEngine';
import { parseState, serializeState } from '../main/ets/domain/StateCodec';

const NOW: number = 1700000000000;

function envOf(temperature: number, light: number, aqi: number, occupied: number): EnvState {
  return { temperature: temperature, light: light, aqi: aqi, occupied: occupied };
}

function findDevice(devices: DeviceState[], id: string): DeviceState {
  for (const d of devices) {
    if (d.id === id) {
      return d;
    }
  }
  return devices[0];
}

export default function linkLabTest() {
  describe('RuleEngine', () => {
    it('T01_normal_night_scenario_triggers_and_conflict', 0, () => {
      const rules: Rule[] = createDefaultRules();
      const devices: DeviceState[] = createDefaultDevices();
      const log: ExecutionLog = runEngine(rules, envOf(30, 20, 45, 1), devices, '夏夜自习', NOW);

      expect(log.triggeredRuleIds.join(',')).assertEqual('r-004,r-001,r-002');
      expect(log.conflicts.length).assertEqual(1);
      expect(log.conflicts[0].deviceId).assertEqual('light');
      expect(log.conflicts[0].field).assertEqual('brightness');
      expect(log.conflicts[0].winnerRuleId).assertEqual('r-004');
      expect(log.conflicts[0].loserRuleId).assertEqual('r-002');
      expect(log.conflicts[0].keptValue).assertEqual(20);
      expect(log.conflicts[0].requestedValue).assertEqual(80);
      expect(log.summary.indexOf('命中 3 条规则') >= 0).assertTrue();
      expect(log.summary.indexOf('1 处冲突') >= 0).assertTrue();
      expect(log.outcomes.length).assertEqual(7);

      const ac: DeviceState = findDevice(log.devicesAfter, 'ac');
      const light: DeviceState = findDevice(log.devicesAfter, 'light');
      const curtain: DeviceState = findDevice(log.devicesAfter, 'curtain');
      const purifier: DeviceState = findDevice(log.devicesAfter, 'purifier');
      expect(ac.power).assertTrue();
      expect(ac.temperature).assertEqual(26);
      expect(light.power).assertTrue();
      expect(light.brightness).assertEqual(20);
      expect(curtain.position).assertEqual(20);
      expect(purifier.power).assertFalse();
      // 原始输入设备数组不应被引擎修改
      expect(findDevice(devices, 'ac').power).assertFalse();
      // 动作序号连续递增
      expect(log.outcomes[0].seq).assertEqual(1);
      expect(log.outcomes[6].seq).assertEqual(7);
      expect(log.outcomes[5].applied).assertFalse();
      expect(log.outcomes[5].conflictRuleId).assertEqual('r-004');
    });

    it('T02_normal_no_rule_matched', 0, () => {
      const rules: Rule[] = createDefaultRules();
      const devices: DeviceState[] = createDefaultDevices();
      const log: ExecutionLog = runEngine(rules, envOf(24, 300, 60, 1), devices, '舒适环境', NOW);
      expect(log.triggeredRuleIds.length).assertEqual(0);
      expect(log.outcomes.length).assertEqual(0);
      expect(log.conflicts.length).assertEqual(0);
      expect(log.summary.indexOf('未命中') >= 0).assertTrue();
      expect(findDevice(log.devicesAfter, 'ac').power).assertFalse();
      expect(findDevice(log.devicesAfter, 'purifier').power).assertFalse();
    });

    it('T03_boundary_temperature_threshold_28', 0, () => {
      const highTempRule: Rule[] = [createDefaultRules()[0]];
      const devices: DeviceState[] = createDefaultDevices();

      const hit: ExecutionLog = runEngine(highTempRule, envOf(28, 300, 50, 1), devices, '边界 28', NOW);
      expect(hit.triggeredRuleIds.length).assertEqual(1);
      expect(findDevice(hit.devicesAfter, 'ac').power).assertTrue();
      expect(findDevice(hit.devicesAfter, 'ac').temperature).assertEqual(26);

      const miss: ExecutionLog = runEngine(highTempRule, envOf(27.9, 300, 50, 1), devices, '边界 27.9', NOW);
      expect(miss.triggeredRuleIds.length).assertEqual(0);
      expect(findDevice(miss.devicesAfter, 'ac').power).assertFalse();

      const miss2: ExecutionLog = runEngine(highTempRule, envOf(28.1, 300, 50, 1), devices, '边界 28.1', NOW);
      expect(miss2.triggeredRuleIds.length).assertEqual(1);
    });

    it('T04_boundary_two_condition_and_rule', 0, () => {
      const sleepRule: Rule[] = [createDefaultRules()[3]];
      const devices: DeviceState[] = createDefaultDevices();

      // 两个条件都满足（light 恰为 30）→ 命中
      const hit: ExecutionLog = runEngine(sleepRule, envOf(26, 30, 40, 1), devices, 'AND 命中', NOW);
      expect(hit.triggeredRuleIds.length).assertEqual(1);
      expect(hit.traces[0].conditions.length).assertEqual(2);
      expect(hit.traces[0].conditions[0].matched).assertTrue();
      expect(hit.traces[0].conditions[1].matched).assertTrue();
      expect(findDevice(hit.devicesAfter, 'curtain').position).assertEqual(20);

      // 仅光照满足、无人 → 不命中
      const missOccupied: ExecutionLog = runEngine(sleepRule, envOf(26, 30, 40, 0), devices, 'AND 缺有人', NOW);
      expect(missOccupied.triggeredRuleIds.length).assertEqual(0);

      // 仅有人满足、光照 31 → 不命中
      const missLight: ExecutionLog = runEngine(sleepRule, envOf(26, 31, 40, 1), devices, 'AND 光照超', NOW);
      expect(missLight.triggeredRuleIds.length).assertEqual(0);
      expect(findDevice(missLight.devicesAfter, 'light').power).assertFalse();
    });

    it('T05_conflict_higher_priority_leave_home_overrides', 0, () => {
      const rules: Rule[] = createDefaultRules();
      const devices: DeviceState[] = createDefaultDevices();
      const log: ExecutionLog = runEngine(rules, envOf(31, 650, 150, 0), devices, '午后空寝', NOW);

      expect(log.triggeredRuleIds.join(',')).assertEqual('r-005,r-001,r-003');
      expect(log.conflicts.length).assertEqual(2);
      expect(log.conflicts[0].winnerRuleId).assertEqual('r-005');
      expect(log.conflicts[0].loserRuleId).assertEqual('r-001');
      expect(log.conflicts[0].field).assertEqual('power');
      expect(log.conflicts[1].winnerRuleId).assertEqual('r-005');
      expect(log.conflicts[1].loserRuleId).assertEqual('r-003');

      const ac: DeviceState = findDevice(log.devicesAfter, 'ac');
      const purifier: DeviceState = findDevice(log.devicesAfter, 'purifier');
      const light: DeviceState = findDevice(log.devicesAfter, 'light');
      const curtain: DeviceState = findDevice(log.devicesAfter, 'curtain');
      expect(ac.power).assertFalse();
      expect(purifier.power).assertFalse();
      expect(light.power).assertFalse();
      expect(curtain.position).assertEqual(0);
      // 未被冲突的 subordinate 动作仍然生效
      expect(ac.temperature).assertEqual(26);
      expect(purifier.fanLevel).assertEqual(2);
    });

    it('T06_conflict_same_priority_larger_id_wins', 0, () => {
      const ruleA: Rule = {
        id: 'rule-a',
        name: '规则A',
        description: '同级冲突测试',
        enabled: true,
        priority: 60,
        conditions: [{ metric: 'temperature', operator: '>=', value: 20 }],
        actions: [{ deviceId: 'light', field: 'brightness', value: 30 }]
      };
      const ruleB: Rule = {
        id: 'rule-b',
        name: '规则B',
        description: '同级冲突测试',
        enabled: true,
        priority: 60,
        conditions: [{ metric: 'temperature', operator: '>=', value: 20 }],
        actions: [{ deviceId: 'light', field: 'brightness', value: 70 }]
      };
      const log: ExecutionLog = runEngine([ruleB, ruleA], envOf(25, 300, 50, 1), createDefaultDevices(), '同级仲裁', NOW);
      expect(log.triggeredRuleIds.join(',')).assertEqual('rule-b,rule-a');
      expect(log.conflicts.length).assertEqual(1);
      expect(log.conflicts[0].winnerRuleId).assertEqual('rule-b');
      expect(findDevice(log.devicesAfter, 'light').brightness).assertEqual(70);
      // 静态冲突分析结果与执行裁决保持一致
      const hints = findRuleConflicts([ruleB, ruleA]);
      expect(hints.length).assertEqual(1);
      expect(hints[0].winnerRuleId).assertEqual('rule-b');
      expect(hints[0].loserRuleId).assertEqual('rule-a');
    });

    it('T07_boundary_disabled_rule_is_skipped', 0, () => {
      const rules: Rule[] = cloneRules(createDefaultRules());
      rules[0].enabled = false; // 禁用 r-001 高温制冷
      const log: ExecutionLog = runEngine(rules, envOf(30, 20, 45, 1), createDefaultDevices(), '禁用规则', NOW);
      expect(log.triggeredRuleIds.indexOf('r-001')).assertEqual(-1);
      expect(log.triggeredRuleIds.join(',')).assertEqual('r-004,r-002');
      expect(findDevice(log.devicesAfter, 'ac').power).assertFalse();
      expect(log.summary.indexOf('命中 2 条规则') >= 0).assertTrue();
    });

    it('T08_exception_env_out_of_range', 0, () => {
      let message: string = '';
      try {
        runEngine(createDefaultRules(), envOf(45, 300, 50, 1), createDefaultDevices(), '非法温度', NOW);
      } catch (e) {
        message = (e as Error).message;
      }
      expect(message.indexOf('温度需在') >= 0).assertTrue();

      let message2: string = '';
      try {
        runEngine(createDefaultRules(), envOf(26, 300, 50, 2), createDefaultDevices(), '非法有人值', NOW);
      } catch (e) {
        message2 = (e as Error).message;
      }
      expect(message2.indexOf('有人状态') >= 0).assertTrue();
    });

    it('T09_exception_rule_validation', 0, () => {
      const badConditions: Condition[] = [];
      const badActions: RuleAction[] = [
        { deviceId: 'light', field: 'temperature', value: 26 }
      ];
      const badRule: Rule = {
        id: 'bad-1',
        name: '',
        description: '非法规则',
        enabled: true,
        priority: 120,
        conditions: badConditions,
        actions: badActions
      };
      const errors: string[] = validateRule(badRule);
      expect(errors.length >= 4).assertTrue();
      let joined: string = '';
      for (const err of errors) {
        joined += err + '|';
      }
      expect(joined.indexOf('名称不能为空') >= 0).assertTrue();
      expect(joined.indexOf('优先级') >= 0).assertTrue();
      expect(joined.indexOf('1~2 个触发条件') >= 0).assertTrue();
      expect(joined.indexOf('不支持属性') >= 0).assertTrue();

      let message: string = '';
      try {
        runEngine([badRule], envOf(26, 300, 50, 1), createDefaultDevices(), '非法规则', NOW);
      } catch (e) {
        message = (e as Error).message;
      }
      expect(message.indexOf('规则校验失败') >= 0).assertTrue();
    });

    it('T10_exception_duplicate_rule_ids', 0, () => {
      const base: Rule = createDefaultRules()[0];
      const copy: Rule = cloneRules([base])[0];
      const errors: string[] = validateRules([base, copy]);
      let joined: string = '';
      for (const err of errors) {
        joined += err + '|';
      }
      expect(joined.indexOf('规则 ID 重复') >= 0).assertTrue();

      let message: string = '';
      try {
        runEngine([base, copy], envOf(30, 20, 45, 1), createDefaultDevices(), '重复ID', NOW);
      } catch (e) {
        message = (e as Error).message;
      }
      expect(message.indexOf('规则校验失败') >= 0).assertTrue();
    });
  });

  describe('StateCodec', () => {
    it('T11_normal_state_roundtrip', 0, () => {
      const state: AppState = createDefaultState();
      const log: ExecutionLog = runEngine(state.rules, envOf(31, 650, 150, 0), state.devices, '午后空寝', NOW);
      state.env = cloneEnv(envOf(31, 650, 150, 0));
      state.devices = cloneDevices(log.devicesAfter);
      state.logs = [log];

      const raw: string = serializeState(state);
      const parsed = parseState(raw);
      expect(parsed.ok).assertTrue();
      expect(parsed.restored).assertTrue();
      expect(parsed.warning).assertEqual('');
      expect(parsed.state.env.temperature).assertEqual(31);
      expect(parsed.state.env.occupied).assertEqual(0);
      expect(parsed.state.rules.length).assertEqual(5);
      expect(parsed.state.logs.length).assertEqual(1);
      expect(parsed.state.logs[0].outcomes.length).assertEqual(log.outcomes.length);
      expect(parsed.state.logs[0].conflicts.length).assertEqual(2);
      expect(findDevice(parsed.state.devices, 'curtain').position).assertEqual(0);
      expect(parsed.state.scenarios.length).assertEqual(3);
    });

    it('T12_boundary_empty_storage_returns_defaults', 0, () => {
      const parsed = parseState('');
      expect(parsed.ok).assertTrue();
      expect(parsed.restored).assertFalse();
      expect(parsed.warning).assertEqual('');
      expect(parsed.state.env.temperature).assertEqual(30);
      expect(parsed.state.rules.length).assertEqual(5);
      expect(parsed.state.logs.length).assertEqual(0);
    });

    it('T13_exception_corrupt_json_falls_back', 0, () => {
      const parsed = parseState('{bad json!!');
      expect(parsed.ok).assertFalse();
      expect(parsed.restored).assertFalse();
      expect(parsed.warning.indexOf('解析失败') >= 0).assertTrue();
      expect(parsed.state.env.temperature).assertEqual(30);
      expect(parsed.state.rules.length).assertEqual(5);
    });

    it('T14_exception_invalid_saved_data_falls_back', 0, () => {
      const badState: AppState = createDefaultState();
      badState.env.temperature = 999;
      const parsed = parseState(serializeState(badState));
      expect(parsed.ok).assertFalse();
      expect(parsed.restored).assertFalse();
      expect(parsed.warning.indexOf('校验失败') >= 0).assertTrue();
      expect(parsed.state.env.temperature).assertEqual(30);

      const parsedVersion = parseState('{"version":99}');
      expect(parsedVersion.ok).assertFalse();
      expect(parsedVersion.warning.indexOf('版本不兼容') >= 0).assertTrue();

      const badRules: AppState = createDefaultState();
      badRules.rules[0].priority = 500;
      const parsedRules = parseState(serializeState(badRules));
      expect(parsedRules.ok).assertFalse();
      expect(parsedRules.warning.indexOf('优先级') >= 0).assertTrue();
    });
  });
}
