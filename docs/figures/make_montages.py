# -*- coding: utf-8 -*-
"""Compose report screenshot montages (fig6-1 running, fig6-2 restore)."""
import os
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
SHOTS = os.path.normpath(os.path.join(HERE, "..", "screenshots"))
REG = "C:/Windows/Fonts/msyh.ttc"
BOLD = "C:/Windows/Fonts/msyhbd.ttc"


def F(size, bold=False):
    return ImageFont.truetype(BOLD if bold else REG, size)


def montage(out_name, panels, panel_h=980, pad=34, label_h=96):
    imgs = []
    for fname, title, sub in panels:
        im = Image.open(os.path.join(SHOTS, fname)).convert("RGB")
        w = round(im.width * panel_h / im.height)
        imgs.append((im.resize((w, panel_h), Image.LANCZOS), title, sub))
    gap = 40
    content_w = sum(im.width for im, _, _ in imgs) + gap * (len(imgs) - 1)
    W = content_w + pad * 2
    H = pad + panel_h + label_h + pad
    canvas = Image.new("RGB", (W, H), "#FFFFFF")
    d = ImageDraw.Draw(canvas)
    x = pad
    for im, title, sub in imgs:
        # thin frame
        d.rectangle([x - 2, pad - 2, x + im.width + 1, pad + panel_h + 1], outline="#C9D1DC", width=2)
        canvas.paste(im, (x, pad))
        cx = x + im.width // 2
        ft = F(27, True)
        bb = d.textbbox((0, 0), title, font=ft)
        d.text((cx - (bb[2] - bb[0]) / 2, pad + panel_h + 14), title, font=ft, fill="#0F1B33")
        fs = F(21)
        bb2 = d.textbbox((0, 0), sub, font=fs)
        d.text((cx - (bb2[2] - bb2[0]) / 2, pad + panel_h + 56), sub, font=fs, fill="#5B6472")
        x += im.width + gap
    canvas.save(os.path.join(HERE, out_name))
    print(out_name, canvas.size)


if __name__ == "__main__":
    montage("fig6-1-running.png", [
        ("02-dashboard-after-run.jpeg", "① 运行联动引擎后的控制台", "通知条汇总命中 3 条规则 / 5 个动作 / 1 处冲突"),
        ("03-logs-conflict.jpeg", "② 执行记录：动作明细与冲突裁决", "#1~#7 动作、跳过项与赢家/输家/保留值"),
        ("06-rules-after-create.jpeg", "③ 规则库：新建规则并保存后", "共 6 条 · 启用 6 条，自定义规则001 立即可用"),
    ])
    montage("fig6-2-restore.png", [
        ("10-logs-priority-conflict.jpeg", "① 杀进程前的执行记录", "午后空寝：4 条命中、3 处冲突，含自定义规则001"),
        ("11-restored-dashboard.jpeg", "② 重启后控制台：已恢复存档", "右上角「● 已恢复存档」，环境与设备一致"),
        ("12-restored-logs.jpeg", "③ 重启后执行记录仍在", "记录、规则（custom-001）与场景全部恢复"),
    ])
