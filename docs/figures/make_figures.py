# -*- coding: utf-8 -*-
"""Generate report figures for LinkLab (architecture + business flow) with Pillow."""
import math
import os
from PIL import Image, ImageDraw, ImageFont

REG = "C:/Windows/Fonts/msyh.ttc"
BOLD = "C:/Windows/Fonts/msyhbd.ttc"
OUT = os.path.dirname(os.path.abspath(__file__))
WARN = []


def F(size, bold=False):
    return ImageFont.truetype(BOLD if bold else REG, size)


def tw(d, text, font):
    return d.textlength(text, font=font)


def _layout(d, lines, font, gap, maxw, tag):
    hs = []
    for ln in lines:
        bb = d.textbbox((0, 0), ln, font=font)
        hs.append(bb[3] - bb[1])
        if maxw is not None and tw(d, ln, font) > maxw:
            WARN.append(f"[{tag}] overflow: '{ln}' w={tw(d, ln, font):.0f} > {maxw}")
    return sum(hs) + gap * (len(lines) - 1), hs


def ctext(d, cx, cy, lines, font, fill, gap=8, maxw=None, tag=""):
    if isinstance(lines, str):
        lines = lines.split("\n")
    total, hs = _layout(d, lines, font, gap, maxw, tag)
    y = cy - total / 2
    for ln, h in zip(lines, hs):
        bb = d.textbbox((0, 0), ln, font=font)
        w = bb[2] - bb[0]
        d.text((cx - w / 2 - bb[0], y - bb[1]), ln, font=font, fill=fill)
        y += h + gap


def ltext(d, x, cy, lines, font, fill, gap=6, maxw=None, tag=""):
    if isinstance(lines, str):
        lines = lines.split("\n")
    total, hs = _layout(d, lines, font, gap, maxw, tag)
    y = cy - total / 2
    for ln, h in zip(lines, hs):
        bb = d.textbbox((0, 0), ln, font=font)
        d.text((x - bb[0], y - bb[1]), ln, font=font, fill=fill)
        y += h + gap


def rtext(d, x, cy, lines, font, fill, gap=6, maxw=None, tag=""):
    if isinstance(lines, str):
        lines = lines.split("\n")
    total, hs = _layout(d, lines, font, gap, maxw, tag)
    y = cy - total / 2
    for ln, h in zip(lines, hs):
        bb = d.textbbox((0, 0), ln, font=font)
        w = bb[2] - bb[0]
        d.text((x - w - bb[0], y - bb[1]), ln, font=font, fill=fill)
        y += h + gap


def rrect(d, x1, y1, x2, y2, fill, outline, lw=3, r=16):
    d.rounded_rectangle([x1, y1, x2, y2], radius=r, fill=fill, outline=outline, width=lw)


def arrow(d, pts, color="#3B4A63", width=4, head=15):
    (x1, y1), (x2, y2) = pts[-2], pts[-1]
    ang = math.atan2(y2 - y1, x2 - x1)
    bx, by = x2 - head * math.cos(ang), y2 - head * math.sin(ang)
    d.line(list(pts[:-1]) + [(bx, by)], fill=color, width=width, joint="curve")
    px, py = -math.sin(ang), math.cos(ang)
    b1 = (x2 - head * math.cos(ang) + 0.5 * head * px, y2 - head * math.sin(ang) + 0.5 * head * py)
    b2 = (x2 - head * math.cos(ang) - 0.5 * head * px, y2 - head * math.sin(ang) - 0.5 * head * py)
    d.polygon([(x2, y2), b1, b2], fill=color)


def diamond(d, cx, cy, hw, hh, lines, font, fill, outline, lw=3, color="#101828", maxw=None):
    pts = [(cx, cy - hh), (cx + hw, cy), (cx, cy + hh), (cx - hw, cy)]
    d.polygon(pts, fill=fill)
    d.line(pts + [pts[0]], fill=outline, width=lw, joint="curve")
    ctext(d, cx, cy, lines, font, color, gap=4, maxw=maxw, tag="diamond")


TEAL = "#0E8F7A"
TEAL_FILL = "#EAF7F4"
BLUE = "#2F5FD0"
BLUE_FILL = "#EDF3FB"
AMBER = "#B8790A"
AMBER_FILL = "#FCF6E8"
GRAY = "#5B6472"
EDGE = "#4A5670"
NAVY = "#0F1B33"


# =====================================================================
# Figure 2.1  architecture
# =====================================================================
def fig_architecture():
    W, H = 1500, 1215
    img = Image.new("RGB", (W, H), "#FFFFFF")
    d = ImageDraw.Draw(img)

    # Layer 1: UI
    rrect(d, 40, 24, 1460, 330, TEAL_FILL, TEAL, 3, 20)
    ltext(d, 72, 56, "展示层　ArkUI 页面 · entry/src/main/ets/pages/Index.ets（@Entry @Component）",
          F(29, True), "#0B3B34", maxw=1360, tag="L1 title")
    cards = [
        ("控制台  dashboard()", "环境调参（Slider / Toggle）\n设备状态 2×2 卡片\n「运行联动引擎」按钮"),
        ("规则库  rulesTab()", "规则卡片 · 启停 · 冲突提示\n新建 / 编辑 / 删除\n规则编辑面板 bindSheet"),
        ("执行记录  logsTab()", "命中规则顺序 · 条件实测\n动作明细 #seq 生效/跳过\n冲突裁决 · 执行后设备"),
        ("场景  scenariosTab()", "3 个预设 · 自定义场景\n「载入并运行」\n保存当前环境为场景"),
    ]
    cw = 322
    for i, (t, body) in enumerate(cards):
        x1 = 72 + i * (cw + 22)
        rrect(d, x1, 84, x1 + cw, 250, "#FFFFFF", TEAL, 2, 12)
        ltext(d, x1 + 16, 112, t, F(23, True), "#0B3B34", maxw=cw - 30, tag="card1 title")
        ltext(d, x1 + 16, 178, body, F(20), "#26443F", gap=8, maxw=cw - 30, tag="card1 body")
    ctext(d, 750, 288,
          "状态：@State env / devices / rules / logs / scenarios / notice　·　组件：Tabs · List · Slider · Toggle · Select · bindSheet · AlertDialog · Toast",
          F(19), "#33544E", maxw=1380, tag="L1 note")

    # Layer 2: domain
    rrect(d, 40, 440, 1460, 756, BLUE_FILL, BLUE, 3, 20)
    ltext(d, 72, 474, "领域层　纯 ArkTS 模块（不依赖任何系统 Kit，可被 Hypium 单元测试直接导入）",
          F(29, True), "#17337A", maxw=1360, tag="L2 title")
    cards2 = [
        ("Models.ets", "AppState / Rule / EnvState\nDeviceState / ExecutionLog\nActionOutcome / ConflictRecord\n默认规则 5 条 · 默认场景 3 个\n元数据 · 文本格式化 · 深拷贝"),
        ("RuleEngine.ets", "evaluateCondition：条件求值（AND）\nvalidateEnv / validateRule\nvalidateRules：规则完整性校验\nrunEngine：命中排序→占用裁决→冲突\nfindRuleConflicts：静态冲突分析"),
        ("StateCodec.ets", "serializeState：状态 → JSON 字符串\nparseState：JSON 解析 + 结构范围校验\n空存档 → 默认数据 restored=false\n解析 / 校验失败 → 默认数据 + warning"),
    ]
    cw2 = 440
    for i, (t, body) in enumerate(cards2):
        x1 = 72 + i * (cw2 + 24)
        rrect(d, x1, 504, x1 + cw2, 730, "#FFFFFF", BLUE, 2, 12)
        ltext(d, x1 + 18, 532, t, F(25, True), "#17337A", maxw=cw2 - 30, tag="card2 title")
        ltext(d, x1 + 18, 632, body, F(19), "#24334F", gap=8, maxw=cw2 - 32, tag="card2 body")

    # Layer 3: data
    rrect(d, 40, 866, 1460, 1060, AMBER_FILL, AMBER, 3, 20)
    ltext(d, 72, 900, "数据层　@kit.ArkData Preferences 持久化（entry/src/main/ets/data/StateRepository.ets）",
          F(29, True), "#6B4A05", maxw=1360, tag="L3 title")
    rrect(d, 72, 930, 700, 1040, "#FFFFFF", AMBER, 2, 12)
    ltext(d, 92, 956, "StateRepository（静态方法）", F(23, True), "#6B4A05", maxw=590, tag="L3 left title")
    ltext(d, 92, 1008,
          "load(context) → LoadResult　·　save(context, state) → boolean\nclear(context) → boolean　·　try / catch 捕获异常并兜底",
          F(19), "#4A3A12", gap=8, maxw=595, tag="L3 left body")
    rrect(d, 850, 930, 1428, 1040, "#FFFFFF", AMBER, 2, 12)
    ltext(d, 870, 956, "Preferences 本地存储", F(23, True), "#6B4A05", maxw=540, tag="L3 right title")
    ltext(d, 870, 1008,
          "store：linklab_store　·　key：app_state_v1（JSON）\nput() + flush() 写入落盘，重启后 load() 恢复",
          F(19), "#4A3A12", gap=8, maxw=540, tag="L3 right body")
    arrow(d, [(712, 985), (838, 985)], AMBER, 4, 14)
    ctext(d, 775, 958, "JSON", F(18), "#6B4A05")

    # arrows between layers
    arrow(d, [(390, 330), (390, 440)], EDGE, 4, 15)
    ltext(d, 408, 362, "② runEngine(rules, env, devices) → ExecutionLog", F(21), "#1F2937", maxw=650, tag="L2 arrow")
    rtext(d, 1062, 408, "③ 返回 ExecutionLog → 更新 @State → 重新渲染", F(21), "#1F2937", maxw=650, tag="L3 arrow")
    arrow(d, [(1080, 440), (1080, 330)], EDGE, 4, 15)

    arrow(d, [(390, 756), (390, 866)], EDGE, 4, 15)
    ltext(d, 408, 788, "④ persist() → snapshot() → save(state) → flush", F(21), "#1F2937", maxw=650, tag="L4 arrow")
    rtext(d, 1062, 834, "⑤ aboutToAppear() → bootstrap() → load() → parseState()", F(21), "#1F2937", maxw=650, tag="L5 arrow")
    arrow(d, [(1080, 866), (1080, 756)], EDGE, 4, 15)

    # bottom band
    rrect(d, 40, 1086, 1460, 1180, "#F4F5F7", "#98A2B3", 2, 14)
    ltext(d, 72, 1112, "测试与自动化　entry/src/test/LinkLab.test.ets：Hypium 14 条用例（RuleEngine 10 条 + StateCodec 4 条）",
          F(20), "#344054", maxw=1360, tag="band l1")
    ltext(d, 72, 1148, "scripts/：build-and-test.ps1（构建+单测）· capture-screenshots.ps1（截屏）· record-demo.ps1（录屏合成）· push-to-github.ps1（推送仓库）",
          F(20), "#344054", maxw=1360, tag="band l2")
    ctext(d, 750, 1200,
          "① 用户操作：调参、运行引擎、新建 / 编辑规则、载入场景　②③ 展示层与领域层交互　④⑤ 展示层与数据层交互　（本项目由本人独立完成）",
          F(19), GRAY, maxw=1440, tag="legend")
    img.save(os.path.join(OUT, "fig2-1-architecture.png"))


# =====================================================================
# Figure 3.1  business flow
# =====================================================================
def fig_flow():
    W, H = 1300, 1545
    img = Image.new("RGB", (W, H), "#FFFFFF")
    d = ImageDraw.Draw(img)

    CX = 560
    X1, X2 = 210, 910
    RX1, RX2 = 950, 1285
    HF = F(20, True)
    NF = F(20)
    MF = F(21)
    BR = "#B03A2E"

    def proc(y1, y2, lines, fill="#EEF3FB", outline=BLUE, font=MF, tag="proc"):
        rrect(d, X1, y1, X2, y2, fill, outline, 3, 14)
        ctext(d, CX, (y1 + y2) / 2, lines, font, "#101828", gap=8, maxw=X2 - X1 - 36, tag=tag)

    def pill(y1, y2, lines, tag="pill"):
        rrect(d, 150, y1, 970, y2, NAVY, NAVY, 3, 30)
        ctext(d, CX, (y1 + y2) / 2, lines, F(22, True), "#FFFFFF", gap=8, maxw=760, tag=tag)

    def side(y1, y2, lines, fill="#FDECEC", outline="#C0392B", font=F(18), tag="side"):
        rrect(d, RX1, y1, RX2, y2, fill, outline, 3, 12)
        ctext(d, (RX1 + RX2) / 2, (y1 + y2) / 2, lines, font, "#101828", gap=6, maxw=RX2 - RX1 - 26, tag=tag)

    def dia(cy, lines, hh=66, hw=300, tag="dia"):
        diamond(d, CX, cy, hw, hh, lines, F(21, True), "#FFF6DC", AMBER, 3, "#101828", maxw=450)

    # nodes
    pill(20, 80, "用户点击「运行联动引擎」或场景卡「载入并运行」", "A")
    arrow(d, [(CX, 80), (CX, 104)])
    proc(104, 176, "execute(scenarioName, envOverride)：克隆 env 与 devices\n不修改入参对象，原状态仅在执行成功后替换", tag="B")
    arrow(d, [(CX, 176), (CX, 200)])
    dia(266, "validateEnv / validateRules\n校验通过？", tag="D1")
    arrow(d, [(CX, 332), (CX, 364)])
    ctext(d, CX + 22, 348, "是", HF, BR)
    proc(364, 444, "遍历规则：仅 enabled=true 且规则内全部条件 AND 成立才命中\n记录每个条件的实测值、运算符与比较结果", tag="C1")
    arrow(d, [(CX, 444), (CX, 468)])
    dia(534, "命中规则数 > 0？", tag="D2")
    arrow(d, [(CX, 600), (CX, 630)])
    ctext(d, CX + 22, 615, "是", HF, BR)
    proc(630, 706, "命中规则按 priority 降序排序\n同优先级：规则 ID 字典序较大者先执行", tag="C3")
    arrow(d, [(CX, 706), (CX, 736)])
    proc(736, 806, "逐条命中规则、逐个动作检查：\ndeviceId.field 是否已被更早执行的规则占用？", tag="C4")
    arrow(d, [(CX, 806), (CX, 830)])
    dia(896, "该设备属性已被占用？", tag="D3")
    arrow(d, [(CX, 962), (CX, 992)])
    ctext(d, CX + 22, 976, "否", HF, BR)
    proc(992, 1066, "写入设备属性（clamp 到合法范围并四舍五入取整）\n登记 deviceId.field 已被本规则占用，applied=true", tag="C4b")
    arrow(d, [(CX, 1066), (CX, 1096)])

    # C5 summary node: 3 lines
    rrect(d, X1, 1096, X2, 1208, TEAL_FILL, TEAL, 3, 14)
    ctext(d, CX, 1152,
          "汇总 summary：命中 N 条规则、执行 M 个动作、仲裁 K 处冲突\n无冲突时「无控制冲突」；无命中时「未命中任何规则」",
          MF, "#101828", gap=8, maxw=X2 - X1 - 36, tag="C5")
    arrow(d, [(CX, 1208), (CX, 1230)])
    proc(1230, 1304, "生成 ExecutionLog：traces / outcomes / conflicts /\ndevicesBefore / devicesAfter / summary", fill="#EEF3FB", outline=BLUE, tag="C6")
    arrow(d, [(CX, 1304), (CX, 1334)])
    proc(1334, 1410, "devices ← devicesAfter；logs 头插新日志并截断为 20 条\npersist() → snapshot() → StateRepository.save() → flush()", fill="#EEF3FB", outline=BLUE, tag="C7")
    arrow(d, [(CX, 1410), (CX, 1438)])
    pill(1438, 1500, "notice + Toast 反馈，控制台 / 规则 / 记录页按 @State 刷新", "C8")

    # right-side branch boxes
    side(206, 326, "throw Error（环境 / 规则非法）\ncatch：notice 显示\n“执行失败：具体原因”\n设备与历史记录保持不变，\n不写入本地存档", tag="R1")
    arrow(d, [(CX + 300, 266), (RX1, 266)])
    ctext(d, 905, 246, "否", HF, BR)

    side(474, 594, "summary 记为「未命中\n任何规则，设备保持原状」\n设备状态不变\n仍生成一条执行日志", fill="#FFF6DC", outline=AMBER, tag="R2")
    arrow(d, [(CX + 300, 534), (RX1, 534)])
    ctext(d, 905, 514, "否", HF, BR)

    side(832, 962,
         "跳过该动作 applied=false\n若请求值 ≠ 已保留值：\n记录 ConflictRecord\n（赢家 / 输家 / 保留值 /\n请求值），继续下一动作",
         fill="#FDECEC", outline="#C0392B", tag="R3")
    arrow(d, [(CX + 300, 896), (RX1, 896)])
    ctext(d, 905, 876, "是", HF, BR)

    # R2 exit: down to lane x=926, into C5 right edge (y=1132)
    arrow(d, [(1117, 594), (1117, 622), (926, 622), (926, 1132), (X2, 1132)], EDGE, 3, 13)
    # R3 exit: lane x=938, into C5 right edge (y=1178)
    arrow(d, [(1117, 962), (1117, 1000), (938, 1000), (938, 1178), (X2, 1178)], EDGE, 3, 13)

    # legend
    ctext(d, 650, 1526,
          "注：动作按「命中规则排序 → 规则内动作顺序」逐个处理；冲突仲裁只影响被占用属性的后续动作，其余动作照常生效。",
          F(19), GRAY, maxw=1260, tag="legend")
    img.save(os.path.join(OUT, "fig3-1-flow.png"))


if __name__ == "__main__":
    fig_architecture()
    fig_flow()
    print("figures generated in", OUT)
    if WARN:
        print("OVERFLOW WARNINGS:")
        print("\n".join(WARN))
    else:
        print("no overflow")
