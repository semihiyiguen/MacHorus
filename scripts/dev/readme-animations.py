#!/usr/bin/env python3
"""Animated README pictures: the menu bar with the panel, and the clipboard shortcut.

Usage: scripts/dev/readme-animations.py <panel-dark.jpg> <panel-light.jpg> <quick-dark.jpg> <quick-light.jpg>

The JPEGs are renders of the demo build (-debug.demo YES): the compact
overview (-debug.panelWindow overview -debug.renderPanel) and the shortcut
window (-debug.quickClipboard). Writes docs/images/{menubar,shortcut}-{dark,light}.svg.
Pure SVG with CSS animation, so GitHub shows it in an <img>.
"""
import base64
import sys
from pathlib import Path

FONT = "-apple-system, BlinkMacSystemFont, 'SF Pro Text', 'Segoe UI', Helvetica, Arial, sans-serif"
OUT = Path(__file__).resolve().parents[2] / "docs" / "images"

THEMES = {
    "dark": dict(
        wall=("#141b33", "#2c2350", "#0e3545"), bar="#000000", bar_opacity=0.45, text="#ffffff",
        dim=0.62, highlight="#ffffff", highlight_opacity=0.18, key="#2b2d33", key_edge="#15161a",
        key_text="#f2f2f2", key_sub="#a0a3ab", caption="#e8e8ea", sub="#9a9ca3", gold="#f2c94c",
        stage="#17181c",
    ),
    "light": dict(
        wall=("#9fc2ff", "#e9d5ff", "#ffe2c4"), bar="#ffffff", bar_opacity=0.55, text="#000000",
        dim=0.6, highlight="#000000", highlight_opacity=0.12, key="#ffffff", key_edge="#c9cbd1",
        key_text="#1d1d1f", key_sub="#6e6e73", caption="#1d1d1f", sub="#6e6e73", gold="#d9a400",
        stage="#f5f5f7",
    ),
}

# Four moments of the menu bar values, 2.5 s each.
STATES = [
    dict(cpu="12%", ram="61%", temp="48 °C", up="↑ 24 KB/s", down="↓ 1.2 MB/s", self="0.4 %"),
    dict(cpu="18%", ram="61%", temp="51 °C", up="↑ 8 KB/s", down="↓ 640 KB/s", self="0.3 %"),
    dict(cpu="9%", ram="62%", temp="49 °C", up="↑ 310 KB/s", down="↓ 2.4 MB/s", self="0.5 %"),
    dict(cpu="23%", ram="62%", temp="53 °C", up="↑ 12 KB/s", down="↓ 96 KB/s", self="0.4 %"),
]
BLOCKS = [("cpu", "CPU", 377), ("ram", "RAM", 414), ("temp", "TEMP", 451), ("net", None, 498), ("self", "SELF", 567)]
EYE_X = 353  # the eye; its centre is where the panel hangs
EYE_CENTER = EYE_X + 8


def data_uri(path):
    return "data:image/jpeg;base64," + base64.b64encode(Path(path).read_bytes()).decode()


def eye(x, y, color, width=1.5):
    # The menu bar eye: an almond with a pupil, about 16 × 10 pt.
    return (
        f'<path d="M{x} {y} Q{x + 8} {y - 7.5} {x + 16} {y} Q{x + 8} {y + 7.5} {x} {y} Z" fill="none" '
        f'stroke="{color}" stroke-width="{width}" stroke-linejoin="round"/>'
        f'<circle cx="{x + 8}" cy="{y}" r="2.9" fill="{color}"/>'
    )


def state_keyframes():
    css = []
    for index in range(4):
        start, end = index * 25, index * 25 + 25
        steps = []
        if start > 0:
            steps.append(f"0%,{start - 0.01:.2f}%{{opacity:0}}")
        steps.append(f"{start}%,{end - 0.01:.2f}%{{opacity:1}}")
        if end < 100:
            steps.append(f"{end}%,100%{{opacity:0}}")
        css.append(f"@keyframes s{index}{{{''.join(steps)}}}")
        css.append(f".s{index}{{animation:s{index} 10s infinite}}")
    return "".join(css)


def menubar(theme, panel_jpg):
    t = THEMES[theme]
    w0, w1, w2 = t["wall"]
    values = []
    for index, state in enumerate(STATES):
        parts = []
        for key, caption, x in BLOCKS:
            if key == "net":
                top, bottom = state["up"], state["down"]
            else:
                top, bottom = caption, state[key]
            parts.append(
                f'<text x="{x}" y="10.5" class="cap">{top}</text><text x="{x}" y="21.5" class="val">{bottom}</text>'
            )
        values.append(f'<g class="s{index}">{"".join(parts)}</g>')
    panel_w, panel_h = 320, 305
    panel_x, panel_y = EYE_CENTER - panel_w / 2 + 40, 36
    return f"""<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 760 380" width="760" height="380" role="img" aria-label="MacHorus in the macOS menu bar: live values next to the eye, the panel opens on click">
<title>MacHorus in the menu bar</title>
<defs>
<linearGradient id="wall" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="{w0}"/><stop offset=".55" stop-color="{w1}"/><stop offset="1" stop-color="{w2}"/></linearGradient>
<clipPath id="scene"><rect width="760" height="380" rx="16"/></clipPath>
<clipPath id="panelclip"><rect x="{panel_x}" y="{panel_y}" width="{panel_w}" height="{panel_h}" rx="14"/></clipPath>
<filter id="shadow" x="-20%" y="-20%" width="140%" height="140%"><feDropShadow dx="0" dy="10" stdDeviation="14" flood-color="#000" flood-opacity=".35"/></filter>
</defs>
<style>
text{{font-family:{FONT};fill:{t["text"]}}}
.menu{{font-size:13px}}
.cap{{font-size:8.5px;font-weight:600;fill-opacity:{t["dim"]}}}
.val{{font-size:11px;font-weight:500;font-variant-numeric:tabular-nums}}
{state_keyframes()}
@keyframes panel{{0%,20%{{opacity:0;transform:translateY(-6px)}}24%,84%{{opacity:1;transform:translateY(0)}}89%,100%{{opacity:0;transform:translateY(-6px)}}}}
.panel{{animation:panel 10s infinite ease-out}}
@keyframes sel{{0%,19.9%{{opacity:0}}20%,86%{{opacity:1}}88%,100%{{opacity:0}}}}
.sel{{animation:sel 10s infinite}}
@keyframes pointer{{0%,6%{{transform:translate(560px,250px)}}17%,22%{{transform:translate({EYE_CENTER}px,15px)}}25%,30%{{transform:translate({EYE_CENTER}px,15px)}}40%,100%{{transform:translate(600px,300px)}}}}
.pointer{{animation:pointer 10s infinite ease-in-out}}
@keyframes click{{0%,19%{{transform:scale(1)}}20%{{transform:scale(.85)}}22%,100%{{transform:scale(1)}}}}
.click{{animation:click 10s infinite;transform-box:fill-box;transform-origin:top left}}
@media (prefers-reduced-motion: reduce){{.s1,.s2,.s3{{display:none}}.s0{{animation:none}}.panel,.sel{{animation:none;opacity:1}}.pointer{{display:none}}}}
</style>
<g clip-path="url(#scene)">
<rect width="760" height="380" fill="url(#wall)"/>
<rect width="760" height="26" fill="{t["bar"]}" fill-opacity="{t["bar_opacity"]}"/>
<text x="16" y="17.5" class="menu" font-weight="700">Finder</text>
<text x="74" y="17.5" class="menu">File</text><text x="112" y="17.5" class="menu">Edit</text><text x="151" y="17.5" class="menu">View</text><text x="195" y="17.5" class="menu">Go</text><text x="228" y="17.5" class="menu">Window</text><text x="290" y="17.5" class="menu">Help</text>
<rect class="sel" x="{EYE_X - 7}" y="2" width="{567 + 38 + 7 - EYE_X + 7}" height="22" rx="5" fill="{t["highlight"]}" fill-opacity="{t["highlight_opacity"]}"/>
{eye(EYE_X, 13, t["text"])}
{"".join(values)}
<g fill="none" stroke="{t["text"]}" stroke-width="1.6" stroke-linecap="round"><path d="M622 11.5a10 10 0 0 1 13 0"/><path d="M624.6 14.3a6 6 0 0 1 7.8 0"/></g><circle cx="628.5" cy="17.2" r="1.4" fill="{t["text"]}"/>
<rect x="648" y="8" width="22" height="11" rx="3" fill="none" stroke="{t["text"]}" stroke-opacity=".55" stroke-width="1.2"/><rect x="650" y="10" width="17" height="7" rx="1.5" fill="{t["text"]}"/><rect x="671" y="11.5" width="1.6" height="4" rx=".8" fill="{t["text"]}" fill-opacity=".55"/>
<text x="748" y="17.5" class="menu" text-anchor="end">Thu 10:42</text>
<g class="panel">
<path d="M{EYE_CENTER - 9} {panel_y + 1} L{EYE_CENTER} {panel_y - 8} L{EYE_CENTER + 9} {panel_y + 1} Z" fill="{t["stage"]}"/>
<g filter="url(#shadow)"><image href="{data_uri(panel_jpg)}" x="{panel_x}" y="{panel_y}" width="{panel_w}" height="{panel_h}" clip-path="url(#panelclip)" preserveAspectRatio="xMidYMin slice"/></g>
</g>
<g class="pointer"><g class="click"><path d="M0 0 L0 15 L3.6 11.6 L6.4 17.6 L8.8 16.6 L6 10.8 L11 10.8 Z" fill="#000" stroke="#fff" stroke-width="1.2" stroke-linejoin="round"/></g></g>
</g>
</svg>
"""


def keycap(x, y, symbol, label, delay, t):
    return f"""<g class="key" style="animation-delay:{delay}s">
<rect x="{x}" y="{y + 4}" width="76" height="76" rx="14" fill="{t["key_edge"]}"/>
<g class="cap-top" style="animation-delay:{delay}s">
<rect x="{x}" y="{y}" width="76" height="76" rx="14" fill="{t["key"]}" stroke="{t["key_edge"]}"/>
<rect class="glow" style="animation-delay:{delay}s" x="{x}" y="{y}" width="76" height="76" rx="14" fill="none" stroke="{t["gold"]}" stroke-width="2.5"/>
<text x="{x + 38}" y="{y + 44}" text-anchor="middle" class="sym">{symbol}</text>
<text x="{x + 38}" y="{y + 64}" text-anchor="middle" class="lbl">{label}</text>
</g></g>"""


def shortcut(theme, quick_jpg):
    t = THEMES[theme]
    win_w = 340
    win_h = win_w * 486 / 720
    inset = 10 * win_w / 360
    win_x, win_y = 392, 52
    keys = "".join(
        keycap(28 + index * 112, 92, symbol, label, 0.5 + index * 0.25, t)
        for index, (symbol, label) in enumerate([("⌃", "control"), ("⌘", "command"), ("V", "")])
    )
    plus = "".join(
        f'<text x="{28 + 76 + 18 + index * 112}" y="140" text-anchor="middle" class="plus">+</text>' for index in range(2)
    )
    return f"""<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 760 330" width="760" height="330" role="img" aria-label="Press control command V anywhere: the clipboard history opens at the pointer">
<title>Clipboard history with ⌃⌘V</title>
<defs>
<clipPath id="win"><rect x="{win_x + inset}" y="{win_y + inset}" width="{win_w - 2 * inset}" height="{win_h - 2 * inset}" rx="{14 * win_w / 360}"/></clipPath>
<filter id="shadow" x="-20%" y="-20%" width="140%" height="140%"><feDropShadow dx="0" dy="12" stdDeviation="16" flood-color="#000" flood-opacity=".3"/></filter>
</defs>
<style>
text{{font-family:{FONT}}}
.sym{{font-size:30px;font-weight:500;fill:{t["key_text"]}}}
.lbl{{font-size:11px;fill:{t["key_sub"]}}}
.plus{{font-size:26px;fill:{t["sub"]}}}
.title{{font-size:17px;font-weight:600;fill:{t["caption"]}}}
.hint{{font-size:13px;fill:{t["sub"]}}}
@keyframes press{{0%{{transform:translateY(0)}}3%,34%{{transform:translateY(4px)}}38%,100%{{transform:translateY(0)}}}}
.cap-top{{animation:press 8s infinite}}
@keyframes glow{{0%{{opacity:0}}3%,34%{{opacity:1}}38%,100%{{opacity:0}}}}
.glow{{animation:glow 8s infinite;opacity:0}}
@keyframes win{{0%,17%{{opacity:0;transform:translateY(8px) scale(.97)}}22%,84%{{opacity:1;transform:translateY(0) scale(1)}}89%,100%{{opacity:0;transform:translateY(8px) scale(.97)}}}}
.win{{animation:win 8s infinite ease-out;transform-box:fill-box;transform-origin:top left}}
@media (prefers-reduced-motion: reduce){{.cap-top,.glow,.win{{animation:none}}.win{{opacity:1}}}}
</style>
{keys}
{plus}
<text x="28" y="230" class="title">Press ⌃⌘V anywhere</text>
<text x="28" y="254" class="hint">The history opens at the pointer: type to search,</text>
<text x="28" y="274" class="hint">↑↓ to choose, ↩ to copy, then ⌘V.</text>
<text x="28" y="302" class="hint">Or pick ⌥⌘V or ⇧⌘V in the clipboard card.</text>
<g class="win"><g filter="url(#shadow)"><image href="{data_uri(quick_jpg)}" x="{win_x}" y="{win_y}" width="{win_w}" height="{win_h}" clip-path="url(#win)"/></g></g>
</svg>
"""


def main():
    if len(sys.argv) != 5:
        sys.exit(__doc__)
    panel_dark, panel_light, quick_dark, quick_light = sys.argv[1:]
    for theme, panel, quick in [("dark", panel_dark, quick_dark), ("light", panel_light, quick_light)]:
        (OUT / f"menubar-{theme}.svg").write_text(menubar(theme, panel), encoding="utf-8")
        (OUT / f"shortcut-{theme}.svg").write_text(shortcut(theme, quick), encoding="utf-8")
    print("wrote", ", ".join(str(p.name) for p in sorted(OUT.glob("*.svg"))))


if __name__ == "__main__":
    main()
