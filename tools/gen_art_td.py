#!/usr/bin/env python3
"""Art vectoriel HD de miniChef, version rogue-like en vue de dessus (3/4).

Même principe que tools/gen_art.py (dont on réutilise les outils) : coordonnées
en pixels du monde, SVG rastérisés 4× plus fins par Godot, affichés à 1/4.
Le style est plus riche : dégradés de volume, reflets, ombres portées, contour
prune doux, petites textures (grain du bois, joints, givre).

Les planches sont écrites dans assets/td/. Leur découpage (taille des cases,
ordre des images) est repris tel quel par scripts/td/sprites.gd : toute
modification ici doit y être reportée.

Usage : python tools/gen_art_td.py
"""
from __future__ import annotations

import math
import os
import random

import gen_art as ga
from gen_art import (INK, OL, Svg, blob, circle, ellipse, f, g, limb, mix, path, poly, rect, rrect_d,
                     smooth, star_d)

ga.OUT = os.path.join(ga.ROOT, "assets", "td")

SKIN = "#f9cfab"
SKIN_D = "#e2a07c"
BLUSH = "#f2928a"
HAIR = "#7a4a2f"
TEAL = ("#8eeadf", "#2fb5a8", "#1d7f7b")
WHITE_D = "#e3d9c9"
GOLD = ("#fff3a8", "#ffd23f", "#e09a1a", "#9a5a10")


# ------------------------------------------------------------------ outils
def vol(s: Svg, cx, cy, r, base, light=0.45, dark=0.35, ox=-0.35, oy=-0.4) -> str:
    """Dégradé radial de volume : clair en haut à gauche, sombre en bas à droite."""
    return s.rad(cx + r * ox, cy + r * oy, r * 1.6,
                 [(0, mix(base, "#ffffff", light)), (0.45, base), (1, mix(base, "#1a0f18", dark))])


def vlin(s: Svg, y0, y1, top, bottom) -> str:
    return s.lin(0, y0, 0, y1, [(0, top), (1, bottom)])


def gloss(cx, cy, rx, ry, op=0.55, rot=-25.0) -> str:
    return g([ellipse(cx, cy, rx, ry, fill="#ffffff", op=op)], tr=f"rotate({f(rot)} {f(cx)} {f(cy)})")


def eyes(cx, cy, gap, mood="angry", size=1.0, col=INK) -> list[str]:
    out: list[str] = []
    for side in (-1, 1):
        ex = cx + side * gap
        out.append(ellipse(ex, cy, 1.05 * size, 1.35 * size, fill="#ffffff", stroke=INK, sw=0.45))
        out.append(ellipse(ex + side * -0.1, cy + 0.25 * size, 0.6 * size, 0.85 * size, fill=col))
        out.append(circle(ex + 0.25 * size, cy - 0.2 * size, 0.24 * size, fill="#ffffff"))
        if mood == "angry":
            out.append(path(f"M{f(ex - side * 1.4 * size)} {f(cy - 1.9 * size)} L{f(ex + side * 1.1 * size)} {f(cy - 1.2 * size)}",
                            stroke=INK, sw=0.75 * size))
        elif mood == "sad":
            out.append(path(f"M{f(ex - side * 1.2 * size)} {f(cy - 1.3 * size)} L{f(ex + side * 1.1 * size)} {f(cy - 1.9 * size)}",
                            stroke=INK, sw=0.6 * size))
    return out


def framed(s: Svg, start: int, x, y, w, h) -> None:
    ga.clip_frame(s, start, x, y, w, h)


# ------------------------------------------------------------------ chef
CHEF_W, CHEF_H = 24, 28


def toque(s: Svg, cx, top) -> list[str]:
    puff = [(cx - 3.3, top + 4.0, 2.9), (cx, top + 2.9, 3.4), (cx + 3.3, top + 4.0, 2.9), (cx, top + 4.6, 3.1)]
    out = blob(puff, s.rad(cx - 1.5, top + 1.5, 7, [(0, "#ffffff"), (0.7, "#f6f1e8"), (1, "#ddd3c3")]))
    out.append(path(f"M{f(cx - 1.6)} {f(top + 2.4)} Q{f(cx - 1.2)} {f(top + 4.6)} {f(cx - 1.7)} {f(top + 6.2)}", stroke=WHITE_D, sw=0.45))
    out.append(path(f"M{f(cx + 1.6)} {f(top + 2.4)} Q{f(cx + 1.3)} {f(top + 4.6)} {f(cx + 1.8)} {f(top + 6.2)}", stroke=WHITE_D, sw=0.45))
    out.append(rect(cx - 5.3, top + 5.8, 10.6, 2.9, 1.1, fill=vlin(s, top + 5.8, top + 8.7, "#ffffff", WHITE_D), stroke=INK))
    out.append(gloss(cx - 1.6, top + 1.8, 1.3, 0.7, 0.8))
    return out


def chef_front(s: Svg, ox, oy, step=0, bob=0.0, cheer=False) -> None:
    cx = ox + 12
    y = oy + bob
    items: list[str] = []
    # Chaussures
    lf, rf = (-1.0, 0.6) if step == 1 else (0.6, -1.0) if step == 2 else (0.0, 0.0)
    for sx, d in ((-3.0, lf), (3.0, rf)):
        items.append(ellipse(cx + sx, oy + 25.4 + d, 2.3, 1.5, fill=vlin(s, oy + 24, oy + 27, "#5a4250", "#2e2129"), stroke=INK))
    # Veste
    body = rrect_d(cx - 5.6, y + 15.2, 11.2, 9.6, (4, 4, 3.5, 3.5))
    items.append(path(body, fill=s.lin(cx - 6, 0, cx + 6, 0, [(0, "#ffffff"), (0.55, "#f7f2ea"), (1, "#d9cdbb")]), stroke=INK))
    items.append(path(f"M{f(cx - 5.2)} {f(y + 21.6)} H{f(cx + 5.2)}", stroke=WHITE_D, sw=0.5))
    items.append(rect(cx - 5.3, y + 21.8, 10.6, 3.0, 2.0, fill=TEAL[1], op=0.0))
    for bx in (-1.6, 1.6):
        for by in (18.4, 20.3):
            items.append(circle(cx + bx, y + by, 0.45, fill="#c7a77a"))
    # Tablier
    items.append(path(rrect_d(cx - 4.2, y + 21.0, 8.4, 4.2, (0.8, 0.8, 2.5, 2.5)),
                      fill=vlin(s, y + 21, y + 25.2, TEAL[0], TEAL[1]), stroke=INK, sw=0.6))
    # Mains
    if cheer:
        for sx in (-1, 1):
            items += limb([(cx + sx * 4.5, y + 17.5), (cx + sx * 7.2, y + 13.5), (cx + sx * 7.6, y + 9.6)], 2.2, "#ffffff")
            items.append(circle(cx + sx * 7.6, y + 9.4, 1.25, fill=SKIN, stroke=INK, sw=0.6))
    else:
        for sx in (-1, 1):
            items.append(circle(cx + sx * 6.3, y + 20.6, 1.35, fill=SKIN, stroke=INK, sw=0.6))
    # Foulard
    items.append(path(f"M{f(cx - 3.4)} {f(y + 15.6)} Q{f(cx)} {f(y + 17.4)} {f(cx + 3.4)} {f(y + 15.6)} L{f(cx + 1.1)} {f(y + 19.2)} L{f(cx - 1.1)} {f(y + 19.2)} Z",
                      fill=vlin(s, y + 15, y + 19, TEAL[0], TEAL[2]), stroke=INK, sw=0.6))
    # Tête
    hx, hy = cx, y + 11.6
    items.append(circle(hx, hy, 6.1, fill=s.rad(hx - 2, hy - 2.5, 8, [(0, "#ffe6cf"), (0.55, SKIN), (1, SKIN_D)]), stroke=INK))
    items.append(path(smooth([(hx - 6.0, hy + 0.5), (hx - 5.5, hy - 3.2), (hx - 3.0, hy - 5.0), (hx - 2.0, hy - 3.0), (hx - 4.2, hy - 1.4)], True),
                      fill=HAIR, stroke=INK, sw=0.5))
    items.append(path(smooth([(hx + 6.0, hy + 0.5), (hx + 5.5, hy - 3.2), (hx + 3.0, hy - 5.0), (hx + 2.0, hy - 3.0), (hx + 4.2, hy - 1.4)], True),
                      fill=HAIR, stroke=INK, sw=0.5))
    if cheer:
        for sx in (-1, 1):
            items.append(path(f"M{f(hx + sx * 2.3 - 1)} {f(hy + 0.6)} Q{f(hx + sx * 2.3)} {f(hy - 0.7)} {f(hx + sx * 2.3 + 1)} {f(hy + 0.6)}",
                              stroke=INK, sw=0.65))
        items.append(path(f"M{f(hx - 1.6)} {f(hy + 2.6)} Q{f(hx)} {f(hy + 4.8)} {f(hx + 1.6)} {f(hy + 2.6)} Z", fill="#8a3446", stroke=INK, sw=0.5))
    else:
        for sx in (-1, 1):
            items.append(ellipse(hx + sx * 2.3, hy + 0.5, 0.85, 1.25, fill=INK))
            items.append(circle(hx + sx * 2.3 + 0.3, hy + 0.0, 0.32, fill="#ffffff"))
        items.append(path(f"M{f(hx - 1.1)} {f(hy + 3.0)} Q{f(hx)} {f(hy + 3.9)} {f(hx + 1.1)} {f(hy + 3.0)}", stroke=INK, sw=0.5))
    for sx in (-1, 1):
        items.append(ellipse(hx + sx * 3.9, hy + 2.3, 1.15, 0.65, fill=BLUSH, op=0.7))
    items.append(gloss(hx - 2.8, hy - 2.6, 1.4, 0.8, 0.45))
    items += toque(s, cx, y - 0.6)
    s.add(items)


def chef_back(s: Svg, ox, oy, step=0, bob=0.0) -> None:
    cx = ox + 12
    y = oy + bob
    items: list[str] = []
    lf, rf = (-1.0, 0.6) if step == 1 else (0.6, -1.0) if step == 2 else (0.0, 0.0)
    for sx, d in ((-3.0, lf), (3.0, rf)):
        items.append(ellipse(cx + sx, oy + 25.4 + d, 2.3, 1.5, fill=vlin(s, oy + 24, oy + 27, "#5a4250", "#2e2129"), stroke=INK))
    body = rrect_d(cx - 5.6, y + 15.2, 11.2, 9.6, (4, 4, 3.5, 3.5))
    items.append(path(body, fill=s.lin(cx - 6, 0, cx + 6, 0, [(0, "#ffffff"), (0.55, "#f2ece2"), (1, "#d3c6b3")]), stroke=INK))
    items.append(path(f"M{f(cx)} {f(y + 16)} V{f(y + 24.5)}", stroke=WHITE_D, sw=0.5))
    # Nœud du tablier
    items.append(path(f"M{f(cx - 5.4)} {f(y + 21.4)} H{f(cx + 5.4)}", stroke=TEAL[1], sw=1.2))
    items.append(ellipse(cx - 1.6, y + 21.4, 1.6, 1.0, fill=TEAL[0], stroke=INK, sw=0.5))
    items.append(ellipse(cx + 1.6, y + 21.4, 1.6, 1.0, fill=TEAL[0], stroke=INK, sw=0.5))
    items.append(path(f"M{f(cx - 0.4)} {f(y + 21.8)} L{f(cx - 1.4)} {f(y + 24.4)} M{f(cx + 0.4)} {f(y + 21.8)} L{f(cx + 1.4)} {f(y + 24.4)}",
                      stroke=TEAL[2], sw=0.9))
    for sx in (-1, 1):
        items.append(circle(cx + sx * 6.3, y + 20.6, 1.35, fill=SKIN, stroke=INK, sw=0.6))
    hx, hy = cx, y + 11.6
    for sx in (-1, 1):
        items.append(circle(hx + sx * 5.9, hy + 1.0, 1.1, fill=SKIN, stroke=INK, sw=0.5))
    items.append(circle(hx, hy, 6.1, fill=s.rad(hx - 2, hy - 3, 8, [(0, "#a06a46"), (0.6, HAIR), (1, "#56321f")]), stroke=INK))
    items.append(path(f"M{f(hx - 3)} {f(hy + 3.5)} Q{f(hx)} {f(hy + 5.4)} {f(hx + 3)} {f(hy + 3.5)}", stroke="#56321f", sw=0.5))
    items.append(gloss(hx - 2.5, hy - 2.2, 1.6, 0.8, 0.25))
    items += toque(s, cx, y - 0.6)
    s.add(items)


def chef_side(s: Svg, ox, oy, step=0, bob=0.0) -> None:
    """Profil tourné vers la droite."""
    cx = ox + 12
    y = oy + bob
    items: list[str] = []
    stride = {0: (0.0, 0.0), 1: (-2.6, 2.4), 2: (0.0, 0.0), 3: (2.4, -2.6)}[step]
    items.append(ellipse(cx - 0.5 + stride[0], oy + 25.4, 2.5, 1.4, fill="#2e2129", stroke=INK))
    body = rrect_d(cx - 4.6, y + 15.2, 9.4, 9.6, (3.8, 4.2, 3.4, 3.4))
    items.append(path(body, fill=s.lin(cx - 5, 0, cx + 5, 0, [(0, "#d9cdbb"), (0.5, "#f7f2ea"), (1, "#ffffff")]), stroke=INK))
    items.append(path(rrect_d(cx - 1.0, y + 21.0, 5.6, 4.2, (0.6, 2.0, 2.5, 1.0)),
                      fill=vlin(s, y + 21, y + 25.2, TEAL[0], TEAL[1]), stroke=INK, sw=0.6))
    items.append(ellipse(cx + 0.5 + stride[1], oy + 25.6, 2.5, 1.45, fill=vlin(s, oy + 24, oy + 27, "#5a4250", "#2e2129"), stroke=INK))
    items.append(circle(cx + 1.8, y + 20.8, 1.35, fill=SKIN, stroke=INK, sw=0.6))
    items.append(path(f"M{f(cx - 2.8)} {f(y + 15.7)} Q{f(cx + 0.5)} {f(y + 17.2)} {f(cx + 3.6)} {f(y + 15.6)} L{f(cx + 2.4)} {f(y + 18.6)} Z",
                      fill=vlin(s, y + 15, y + 19, TEAL[0], TEAL[2]), stroke=INK, sw=0.6))
    hx, hy = cx + 0.6, y + 11.6
    items.append(circle(hx, hy, 6.0, fill=s.rad(hx, hy - 2.5, 8, [(0, "#ffe6cf"), (0.55, SKIN), (1, SKIN_D)]), stroke=INK))
    items.append(path(smooth([(hx - 6.0, hy + 1.5), (hx - 5.8, hy - 3.0), (hx - 2.5, hy - 5.6), (hx + 1.5, hy - 4.6), (hx - 0.5, hy - 2.6), (hx - 2.6, hy + 0.2), (hx - 3.8, hy + 3.2)], True),
                      fill=HAIR, stroke=INK, sw=0.5))
    items.append(circle(hx - 1.9, hy + 1.1, 1.1, fill=SKIN, stroke=INK, sw=0.5))
    items.append(ellipse(hx + 3.0, hy + 0.4, 0.8, 1.2, fill=INK))
    items.append(circle(hx + 3.3, hy - 0.1, 0.3, fill="#ffffff"))
    items.append(path(f"M{f(hx + 5.8)} {f(hy + 0.6)} q1.3 0.9 -0.1 1.6", fill=SKIN, stroke=INK, sw=0.5))
    items.append(ellipse(hx + 2.6, hy + 2.6, 1.1, 0.6, fill=BLUSH, op=0.7))
    items.append(path(f"M{f(hx + 3.0)} {f(hy + 3.6)} q1.1 0.6 2.0 -0.2", stroke=INK, sw=0.5))
    items += toque(s, cx + 0.3, y - 0.6)
    s.add(items)


def chef_roll(s: Svg, ox, oy, angle) -> None:
    cx, cy = ox + 12, oy + 18.5
    items: list[str] = []
    items.append(circle(cx, cy, 6.8, fill=s.rad(cx - 2, cy - 2.5, 9, [(0, "#ffffff"), (0.6, "#f2ece2"), (1, "#cbbda8")]), stroke=INK))
    items.append(path(f"M{f(cx - 6.3)} {f(cy + 1.6)} Q{f(cx)} {f(cy + 4.8)} {f(cx + 6.3)} {f(cy + 1.6)}", stroke=TEAL[1], sw=1.6))
    items.append(circle(cx + 1.0, cy - 4.2, 3.8, fill=s.rad(cx, cy - 6, 5, [(0, "#ffe6cf"), (0.6, SKIN), (1, SKIN_D)]), stroke=INK))
    items.append(path(f"M{f(cx - 0.6)} {f(cy - 4.6)} l1.2 0.5 M{f(cx + 1.8)} {f(cy - 4.6)} l1.2 0.5", stroke=INK, sw=0.6))
    items += blob([(cx - 1.8, cy - 9.0, 2.2), (cx + 0.8, cy - 9.8, 2.5), (cx + 3.2, cy - 8.4, 2.0)], "#ffffff")
    items.append(circle(cx - 4.6, cy + 2.6, 1.3, fill=SKIN, stroke=INK, sw=0.6))
    items.append(circle(cx + 4.8, cy + 2.4, 1.3, fill=SKIN, stroke=INK, sw=0.6))
    s.add(g(items, tr=f"rotate({f(angle)} {f(cx)} {f(cy)})"))
    # Traînée de vitesse
    for k in range(3):
        s.add(path(f"M{f(cx - 9 - k)} {f(cy - 3 + k * 3)} h-3", stroke="#ffffff", sw=0.9, op=0.7))


def chef_dead(s: Svg, ox, oy) -> None:
    cx, cy = ox + 12, oy + 21
    s.add(ellipse(cx + 1, cy + 1.5, 7.5, 4.2, fill=s.lin(0, cy - 3, 0, cy + 5, [(0, "#ffffff"), (1, "#d3c6b3")]), stroke=INK))
    s.add(ellipse(cx + 1, cy + 3.0, 6.0, 2.0, fill=TEAL[1], op=0.85))
    s.add(circle(cx - 6, cy - 0.5, 4.6, fill=s.rad(cx - 7, cy - 2, 6, [(0, "#ffe6cf"), (0.6, SKIN), (1, SKIN_D)]), stroke=INK))
    for ex in (-7.6, -4.6):
        s.add(path(f"M{f(cx + ex - 0.8)} {f(cy - 1.6)} l1.6 1.6 M{f(cx + ex + 0.8)} {f(cy - 1.6)} l-1.6 1.6", stroke=INK, sw=0.6))
    s.add(g(toque(s, cx + 6, cy - 12), tr=f"rotate(35 {f(cx + 6)} {f(cy - 6)})"))


def chef_sheet() -> None:
    s = Svg(CHEF_W * 4, CHEF_H * 5)
    bobs = (0.0, -0.45, 0.0, -0.45)
    steps = (0, 1, 0, 2)
    for c in range(4):
        ox = c * CHEF_W
        st = len(s.parts); chef_front(s, ox, 0, steps[c], bobs[c]); framed(s, st, ox, 0, CHEF_W, CHEF_H)
        st = len(s.parts); chef_back(s, ox, CHEF_H, steps[c], bobs[c]); framed(s, st, ox, CHEF_H, CHEF_W, CHEF_H)
        st = len(s.parts); chef_side(s, ox, CHEF_H * 2, (0, 1, 2, 3)[c], bobs[c]); framed(s, st, ox, CHEF_H * 2, CHEF_W, CHEF_H)
        st = len(s.parts); chef_roll(s, ox, CHEF_H * 3, c * 90); framed(s, st, ox, CHEF_H * 3, CHEF_W, CHEF_H)
    st = len(s.parts); chef_dead(s, 0, CHEF_H * 4); framed(s, st, 0, CHEF_H * 4, CHEF_W, CHEF_H)
    st = len(s.parts); chef_front(s, CHEF_W, CHEF_H * 4, 0, -0.6, cheer=True); framed(s, st, CHEF_W, CHEF_H * 4, CHEF_W, CHEF_H)
    s.save("chef")
    # Grand chef de l'écran titre, rastérisé 4× plus fin encore.
    t = Svg(CHEF_W * 2, CHEF_H)
    chef_front(t, 0, 0, 0, 0.0)
    chef_front(t, CHEF_W, 0, 0, -0.6, cheer=True)
    t.save("chef_title", ga.SCALE * 4)


# ------------------------------------------------------------------ armes
WEAPON_W, WEAPON_H = 24, 12
WEAPON_COUNT = 12


def weapons_sheet() -> None:
    s = Svg(WEAPON_W * WEAPON_COUNT, WEAPON_H)
    # 0 Poivrier : moulin en bois tourné, tête chromée
    o = 0
    st = len(s.parts)
    s.add(path(rrect_d(o + 3, 3.4, 12, 5.2, (2.4, 1.2, 1.2, 2.4)), fill=s.lin(0, 3.4, 0, 8.6, [(0, "#e2a56a"), (0.4, "#b66f3c"), (1, "#6e3c1f")]), stroke=INK))
    for x in (6.0, 9.5, 12.5):
        s.add(path(f"M{o + x} 3.6 V8.4", stroke="#5a2f17", sw=0.5, op=0.6))
    s.add(path(rrect_d(o + 14.6, 3.9, 4.0, 4.2, (0.8, 1.4, 1.4, 0.8)), fill=s.lin(0, 3.9, 0, 8.1, [(0, "#ffffff"), (0.5, "#b9c3cf"), (1, "#5e6876")]), stroke=INK))
    s.add(rect(o + 18.4, 5.2, 2.6, 1.6, 0.6, fill="#5e6876", stroke=INK, sw=0.5))
    s.add(circle(o + 2.6, 6.0, 1.6, fill="#d9a66c", stroke=INK, sw=0.6))
    s.add(gloss(o + 8, 4.5, 3.5, 0.6, 0.5, 0))
    framed(s, st, o, 0, WEAPON_W, WEAPON_H)
    # 1 Siphon à chantilly
    o = WEAPON_W
    st = len(s.parts)
    s.add(path(rrect_d(o + 2.5, 2.8, 13.5, 6.4, (3.2, 1, 1, 3.2)), fill=s.lin(0, 2.8, 0, 9.2, [(0, "#ffffff"), (0.35, "#c9d2dc"), (1, "#5e6876")]), stroke=INK))
    s.add(rect(o + 4.5, 2.8, 2.2, 6.4, 0, fill="#e2463c", op=0.9))
    s.add(path(f"M{o + 16} 4.2 L{o + 20.5} 5.2 V6.8 L{o + 16} 7.8 Z", fill=s.lin(0, 4, 0, 8, [(0, "#ffffff"), (1, "#7b8594")]), stroke=INK, sw=0.6))
    s.add(path(f"M{o + 20.4} 5.3 l1.4 -0.5 M{o + 20.4} 6.7 l1.4 0.5 M{o + 20.6} 6 h1.6", stroke=INK, sw=0.5))
    s.add(path(f"M{o + 12} 2.9 Q{o + 15} 0.6 {o + 17.5} 2.2", stroke=INK, sw=1.4))
    s.add(path(f"M{o + 12} 2.9 Q{o + 15} 0.6 {o + 17.5} 2.2", stroke="#e2463c", sw=0.7))
    s.add(gloss(o + 10, 4.0, 4.5, 0.7, 0.7, 0))
    framed(s, st, o, 0, WEAPON_W, WEAPON_H)
    # 2 Lance-olives : canon de bocal vert, barillet d'olives
    o = WEAPON_W * 2
    st = len(s.parts)
    s.add(path(rrect_d(o + 2.2, 4.6, 6, 4.2, (1.6, 0, 0, 1.6)), fill=s.lin(0, 4.6, 0, 8.8, [(0, "#a8794a"), (1, "#5d3a1d")]), stroke=INK))
    s.add(rect(o + 7.5, 3.6, 13.5, 4.4, 1.4, fill=s.lin(0, 3.6, 0, 8, [(0, "#c8f08c"), (0.45, "#5aa83e"), (1, "#2c5e22")]), stroke=INK))
    s.add(rect(o + 19.5, 3.2, 2.4, 5.2, 0.8, fill="#2c5e22", stroke=INK, sw=0.6))
    s.add(circle(o + 10.5, 8.6, 2.3, fill=s.rad(o + 10, 8, 3, [(0, "#9be070"), (1, "#3d7a2a")]), stroke=INK, sw=0.6))
    s.add(circle(o + 10.5, 8.6, 0.9, fill="#e2463c"))
    s.add(gloss(o + 13, 4.6, 4.0, 0.6, 0.6, 0))
    framed(s, st, o, 0, WEAPON_W, WEAPON_H)
    # 3 Chalumeau de cuisine
    o = WEAPON_W * 3
    st = len(s.parts)
    s.add(path(rrect_d(o + 2.0, 3.0, 8.5, 6.6, (2.5, 1.2, 1.2, 2.5)), fill=s.lin(0, 3, 0, 9.6, [(0, "#8fc9ff"), (0.45, "#2f78d0"), (1, "#173f7a")]), stroke=INK))
    s.add(rect(o + 3.5, 5.0, 5.5, 2.4, 0.8, fill="#ffffff", op=0.85))
    s.add(path(f"M{o + 4.3} 6.2 h3.8", stroke="#e2463c", sw=0.7))
    s.add(rect(o + 10.2, 4.4, 4.0, 3.8, 0.8, fill=s.lin(0, 4.4, 0, 8.2, [(0, "#3d3540"), (1, "#141016")]), stroke=INK, sw=0.6))
    s.add(path(f"M{o + 14} 5.0 L{o + 21.5} 5.4 V7.0 L{o + 14} 7.6 Z", fill=s.lin(0, 5, 0, 7.6, [(0, "#ffffff"), (0.5, "#b9c3cf"), (1, "#5e6876")]), stroke=INK, sw=0.6))
    s.add(gloss(o + 5, 3.8, 2.5, 0.6, 0.6, 0))
    framed(s, st, o, 0, WEAPON_W, WEAPON_H)
    # 4 Tire-bouchon : long fusil de sommelier
    o = WEAPON_W * 4
    st = len(s.parts)
    s.add(path(f"M{o + 1.5} 5 L{o + 7} 4.2 L{o + 7} 8.6 L{o + 2} 9.4 Z", fill=s.lin(0, 4, 0, 9.4, [(0, "#b0603a"), (1, "#5a2814")]), stroke=INK))
    s.add(rect(o + 6.5, 4.4, 9.5, 3.6, 1.2, fill=s.lin(0, 4.4, 0, 8, [(0, "#d98a55"), (1, "#7a3a1c")]), stroke=INK))
    s.add(path(f"M{o + 16} 6.2 " + " ".join(f"Q{o + 16.8 + k * 1.6} {4.4 if k % 2 == 0 else 8.0} {o + 17.6 + k * 1.6} 6.2" for k in range(4)),
               stroke=INK, sw=1.5))
    s.add(path(f"M{o + 16} 6.2 " + " ".join(f"Q{o + 16.8 + k * 1.6} {4.4 if k % 2 == 0 else 8.0} {o + 17.6 + k * 1.6} 6.2" for k in range(4)),
               stroke="#dfe5ec", sw=0.7))
    s.add(gloss(o + 10, 5.0, 3.5, 0.5, 0.55, 0))
    framed(s, st, o, 0, WEAPON_W, WEAPON_H)
    extra_weapons(s)
    s.save("weapons")


def extra_weapons(s: Svg) -> None:
    """Armes 5 à 11 (ticket #7)."""
    steel = lambda y0, y1: s.lin(0, y0, 0, y1, [(0, "#ffffff"), (0.5, "#b9c3cf"), (1, "#5e6876")])
    # 5 Batteur électrique : corps pastel, deux fouets en spirale
    o = WEAPON_W * 5
    st = len(s.parts)
    s.add(path(rrect_d(o + 2, 2.6, 11, 5.6, (2.8, 2, 1, 2.8)), fill=s.lin(0, 2.6, 0, 8.2, [(0, "#ffd0e4"), (0.5, "#f27aa8"), (1, "#a63d6a")]), stroke=INK))
    s.add(path(f"M{o + 4} 8 Q{o + 5} 10.8 {o + 8} 10.6 L{o + 9} 8", fill="#a63d6a", stroke=INK, sw=0.6))
    s.add(rect(o + 12.6, 3.6, 2.2, 3.6, 0.6, fill="#5e6876", stroke=INK, sw=0.5))
    for yy in (4.2, 6.6):
        s.add(path(f"M{o + 14.6} {yy} " + " ".join(f"Q{o + 15.6 + k * 1.5} {yy - 1.6 if k % 2 == 0 else yy + 1.6} {o + 16.4 + k * 1.5} {yy}" for k in range(4)), stroke=INK, sw=1.2))
        s.add(path(f"M{o + 14.6} {yy} " + " ".join(f"Q{o + 15.6 + k * 1.5} {yy - 1.6 if k % 2 == 0 else yy + 1.6} {o + 16.4 + k * 1.5} {yy}" for k in range(4)), stroke="#e8eef4", sw=0.5))
    s.add(circle(o + 6, 4.6, 0.9, fill="#ffffff", stroke=INK, sw=0.4))
    s.add(gloss(o + 8.5, 3.6, 3, 0.6, 0.6, 0))
    framed(s, st, o, 0, WEAPON_W, WEAPON_H)
    # 6 Lance-œufs : tube en carton à œufs, chargeur d'œufs
    o = WEAPON_W * 6
    st = len(s.parts)
    s.add(path(rrect_d(o + 1.8, 5, 5.5, 4.4, (1.6, 0, 0, 1.6)), fill=s.lin(0, 5, 0, 9.4, [(0, "#a8794a"), (1, "#5d3a1d")]), stroke=INK))
    s.add(rect(o + 6.5, 3.2, 14.5, 5.4, 2.0, fill=s.lin(0, 3.2, 0, 8.6, [(0, "#f3e3c4"), (0.5, "#cdb48a"), (1, "#8d744e")]), stroke=INK))
    for x in (9.5, 13, 16.5):
        s.add(path(f"M{o + x} 3.4 v5", stroke="#8d744e", sw=0.5, op=0.8))
    s.add(ellipse(o + 21, 5.9, 1.4, 2.8, fill="#3a2a2e", stroke=INK, sw=0.5))
    s.add(ellipse(o + 11.2, 2.4, 2.2, 1.7, fill=s.rad(o + 10.5, 1.8, 2.6, [(0, "#ffffff"), (1, "#f0d9b0")]), stroke=INK, sw=0.5))
    s.add(gloss(o + 14, 4.2, 4, 0.6, 0.6, 0))
    framed(s, st, o, 0, WEAPON_W, WEAPON_H)
    # 7 Baguette : longue baguette dorée avec grignes, embout chromé
    o = WEAPON_W * 7
    st = len(s.parts)
    s.add(path(rrect_d(o + 1, 3.6, 20.5, 4.6, (2.3, 2.3, 2.3, 2.3)), fill=s.lin(0, 3.6, 0, 8.2, [(0, "#ffe2a0"), (0.45, "#e0a14a"), (1, "#9a5a1c")]), stroke=INK))
    for x in (4, 8, 12, 16):
        s.add(path(f"M{o + x} 6.8 q1.2 -2.4 2.6 -2.2", stroke="#fff1c8", sw=0.8))
    s.add(rect(o + 20.5, 4.6, 2.6, 2.6, 0.6, fill=steel(4.6, 7.2), stroke=INK, sw=0.5))
    s.add(path(f"M{o + 6} 8.2 l-1 2.4 h2.6 l0.6 -2.4", fill="#6e3c1f", stroke=INK, sw=0.5))
    framed(s, st, o, 0, WEAPON_W, WEAPON_H)
    # 8 Couteaux de lancer : éventail de trois lames
    o = WEAPON_W * 8
    st = len(s.parts)
    for ang, dy in ((-12, -0.8), (0, 0), (12, 0.8)):
        blade = [rect(o + 3, 4.7, 6, 2.6, 0.9, fill=s.lin(0, 4.7, 0, 7.3, [(0, "#5a3a2a"), (1, "#2a1a14")]), stroke=INK, sw=0.5),
                 path(f"M{o + 9} 4.9 L{o + 20} 5.4 Q{o + 21.6} 6 {o + 20} 6.9 L{o + 9} 7.1 Z", fill=steel(4.9, 7.1), stroke=INK, sw=0.5),
                 circle(o + 5, 6, 0.4, fill="#e8eef4"), circle(o + 7, 6, 0.4, fill="#e8eef4")]
        s.add(g(blade, tr=f"translate(0 {dy}) rotate({ang} {o + 5} 6)"))
    framed(s, st, o, 0, WEAPON_W, WEAPON_H)
    # 9 Salière chercheuse : salière en verre montée sur une crosse
    o = WEAPON_W * 9
    st = len(s.parts)
    s.add(path(rrect_d(o + 1.8, 5.2, 6.5, 4.2, (1.6, 0, 0, 1.6)), fill=s.lin(0, 5.2, 0, 9.4, [(0, "#4a6fa8"), (1, "#1f3460")]), stroke=INK))
    s.add(rect(o + 7.5, 2.6, 9, 7, 2.4, fill=s.lin(0, 2.6, 0, 9.6, [(0, "#ffffff"), (0.4, "#dfefff"), (1, "#9fb6cc")]), stroke=INK))
    s.add(rect(o + 8.6, 5.4, 6.8, 3.6, 1.2, fill="#ffffff", op=0.95))
    s.add(path(rrect_d(o + 16, 3.4, 4.6, 5.4, (0.8, 2, 2, 0.8)), fill=steel(3.4, 8.8), stroke=INK, sw=0.6))
    for yy in (4.6, 6.1, 7.6):
        s.add(circle(o + 19.6, yy, 0.35, fill=INK))
    s.add(gloss(o + 10, 3.6, 2.4, 0.6, 0.8, 0))
    framed(s, st, o, 0, WEAPON_W, WEAPON_H)
    # 10 Pistolet à sorbet : cuillère à glace et boule rose
    o = WEAPON_W * 10
    st = len(s.parts)
    s.add(path(rrect_d(o + 1.5, 4.6, 10, 3.6, (1.8, 1, 1, 1.8)), fill=s.lin(0, 4.6, 0, 8.2, [(0, "#9ff0e0"), (1, "#2a9a8a")]), stroke=INK))
    s.add(rect(o + 11, 5.4, 4, 2, 0.6, fill=steel(5.4, 7.4), stroke=INK, sw=0.5))
    s.add(circle(o + 18, 6.2, 3.8, fill=s.lin(0, 2.4, 0, 10, [(0, "#ffffff"), (0.5, "#b9c3cf"), (1, "#5e6876")]), stroke=INK))
    s.add(circle(o + 18.4, 5.4, 2.6, fill=vol(s, o + 18.4, 5.4, 2.6, "#ff8fb8"), stroke=INK, sw=0.5))
    s.add(circle(o + 17.6, 4.6, 0.6, fill="#ffffff", op=0.9))
    framed(s, st, o, 0, WEAPON_W, WEAPON_H)
    # 11 Wok boomerang : poêle tenue par le manche
    o = WEAPON_W * 11
    st = len(s.parts)
    s.add(path(rrect_d(o + 1.5, 4.8, 9, 2.6, (1.3, 0.4, 0.4, 1.3)), fill=s.lin(0, 4.8, 0, 7.4, [(0, "#b0603a"), (1, "#5a2814")]), stroke=INK))
    s.add(ellipse(o + 16.5, 6.1, 6.2, 5.0, fill=s.rad(o + 15, 4.6, 7, [(0, "#6a6470"), (0.6, "#2c2830"), (1, "#141016")]), stroke=INK))
    s.add(ellipse(o + 16.5, 6.1, 4.2, 3.3, fill="none", stroke="#8a8490", sw=0.5, op=0.7))
    s.add(gloss(o + 14.5, 3.8, 2.5, 0.8, 0.45))
    framed(s, st, o, 0, WEAPON_W, WEAPON_H)


# ------------------------------------------------------------------ projectiles
BULLET = 12


def bullets_sheet() -> None:
    s = Svg(BULLET * 19, BULLET)

    def cell(i):
        return i * BULLET + 6, 6

    def glow(cx, cy, r, col, a=0.55):
        s.add(circle(cx, cy, r, fill=s.rad(cx, cy, r, [(0, col, a), (0.6, col, a * 0.5), (1, col, 0)])))

    # Joueur ----------------------------------------------------------------
    cx, cy = cell(0)   # poivre rose
    glow(cx, cy, 5.5, "#ff7bb0", 0.5)
    s.add(circle(cx, cy, 2.4, fill=vol(s, cx, cy, 2.4, "#ff4f8f"), stroke=INK, sw=0.55))
    s.add(circle(cx - 0.8, cy - 0.8, 0.7, fill="#ffffff", op=0.9))
    cx, cy = cell(1)   # chantilly
    s.add(blob([(cx - 1.2, cy + 0.5, 2.1), (cx + 1.2, cy + 0.5, 2.1), (cx, cy - 1.0, 2.2)], s.rad(cx - 1, cy - 1.5, 4, [(0, "#ffffff"), (1, "#f0dcc0")]), 0.5))
    s.add(path(f"M{cx - 1.5} {cy - 0.5} q1.5 -1.5 3 0", stroke="#e8cfa8", sw=0.4))
    cx, cy = cell(2)   # olive
    s.add(ellipse(cx, cy, 3.3, 2.5, fill=vol(s, cx, cy, 3, "#6dbb45"), stroke=INK, sw=0.55))
    s.add(circle(cx + 1.4, cy, 1.0, fill="#e2463c"))
    s.add(gloss(cx - 1.2, cy - 1.1, 1.0, 0.5, 0.8))
    cx, cy = cell(3)   # flamme
    glow(cx, cy, 6, "#ff9a3c", 0.6)
    s.add(path(f"M{cx - 3.5} {cy} Q{cx - 1} {cy - 3.5} {cx + 3.5} {cy - 0.4} Q{cx - 1} {cy + 3.5} {cx - 3.5} {cy} Z", fill=s.rad(cx, cy, 4, [(0, "#fff6b0"), (0.5, "#ffb23c"), (1, "#e2463c")])))
    cx, cy = cell(4)   # bouchon
    s.add(path(rrect_d(cx - 3.6, cy - 1.8, 7.2, 3.6, (1.2, 1.6, 1.6, 1.2)), fill=s.lin(0, cy - 2, 0, cy + 2, [(0, "#f0c48a"), (1, "#a0662f")]), stroke=INK, sw=0.55))
    for k in (-1.5, 0.3, 2):
        s.add(circle(cx + k, cy - 0.3, 0.35, fill="#7a4a1f"))
    # Ennemis : contour épais + halo rouge-orangé pour bien les lire -----------
    def enemy_ball(i, core, r=2.9):
        x, y = cell(i)
        glow(x, y, 6, "#ff5a3c", 0.45)
        s.add(circle(x, y, r + 0.9, fill="#ffffff", op=0.0))
        s.add(circle(x, y, r, fill=vol(s, x, y, r, core, 0.6, 0.25), stroke=INK, sw=0.8))
        s.add(circle(x - r * 0.35, y - r * 0.35, r * 0.32, fill="#ffffff", op=0.85))
        return x, y

    enemy_ball(5, "#7ed957")             # petit pois
    enemy_ball(6, "#ff5a2a")             # boule de feu
    cx, cy = cell(7)                     # éclat de glace
    glow(cx, cy, 6, "#7fe0ff", 0.5)
    s.add(path(f"M{cx - 4} {cy} L{cx - 0.5} {cy - 2.2} L{cx + 4.2} {cy} L{cx - 0.5} {cy + 2.2} Z", fill=s.lin(cx - 4, cy - 2, cx + 4, cy + 2, [(0, "#ffffff"), (0.5, "#9eeaff"), (1, "#3aa7d8")]), stroke=INK, sw=0.7))
    cx, cy = cell(8)                     # rondelle d'oignon
    glow(cx, cy, 6, "#d77bff", 0.45)
    s.add(circle(cx, cy, 3.4, fill="none", stroke=INK, sw=2.6))
    s.add(circle(cx, cy, 3.4, fill="none", stroke="#c98ae8", sw=1.5))
    s.add(circle(cx, cy, 3.4, fill="none", stroke="#f3dcff", sw=0.5))
    enemy_ball(9, "#d8322a", 3.2)        # sauce tomate
    cx, cy = cell(10)                    # feuille de chou
    glow(cx, cy, 6, "#9cff7a", 0.4)
    s.add(path(f"M{cx - 4} {cy} Q{cx} {cy - 3.4} {cx + 4} {cy} Q{cx} {cy + 3.4} {cx - 4} {cy} Z", fill=s.lin(cx, cy - 3, cx, cy + 3, [(0, "#d8ffc0"), (1, "#4aa84a")]), stroke=INK, sw=0.7))
    s.add(path(f"M{cx - 3.4} {cy} H{cx + 3.4}", stroke="#2f7a3a", sw=0.5))
    cx, cy = cell(11)                    # pépin de carotte (rapide)
    glow(cx, cy, 6, "#ffb03c", 0.5)
    s.add(path(f"M{cx - 4.4} {cy} L{cx + 3} {cy - 1.6} Q{cx + 4.6} {cy} {cx + 3} {cy + 1.6} Z", fill=s.lin(0, cy - 2, 0, cy + 2, [(0, "#ffd27a"), (1, "#e2701c")]), stroke=INK, sw=0.7))
    # Nouvelles armes (ticket #7) ------------------------------------------
    cx, cy = cell(12)                    # œuf
    s.add(ellipse(cx, cy, 3.7, 3.0, fill=s.rad(cx - 1, cy - 1.5, 5, [(0, "#ffffff"), (0.6, "#fbe8c8"), (1, "#c9a878")]), stroke=INK, sw=0.55))
    s.add(gloss(cx - 1.2, cy - 1.2, 1.2, 0.6, 0.8))
    cx, cy = cell(13)                    # trait de croûte (baguette)
    glow(cx, cy, 6, "#ffd27a", 0.55)
    s.add(path(rrect_d(cx - 5.2, cy - 1.3, 10.4, 2.6, (1.3, 1.3, 1.3, 1.3)), fill=s.lin(0, cy - 1.3, 0, cy + 1.3, [(0, "#fff3c0"), (1, "#d08a30")]), stroke=INK, sw=0.5))
    cx, cy = cell(14)                    # couteau
    s.add(path(f"M{cx - 5} {cy - 0.9} h3.2 v1.8 h-3.2 Z", fill="#3a2418", stroke=INK, sw=0.4))
    s.add(path(f"M{cx - 1.8} {cy - 1.1} L{cx + 4} {cy - 0.6} Q{cx + 5.4} {cy} {cx + 4} {cy + 0.8} L{cx - 1.8} {cy + 1.1} Z", fill=s.lin(0, cy - 1, 0, cy + 1, [(0, "#ffffff"), (1, "#8a96a6")]), stroke=INK, sw=0.45))
    cx, cy = cell(15)                    # cristal de sel
    glow(cx, cy, 5, "#cfe8ff", 0.6)
    s.add(path(f"M{cx} {cy - 2.8} L{cx + 2.6} {cy - 0.6} L{cx + 1.6} {cy + 2.4} L{cx - 1.6} {cy + 2.4} L{cx - 2.6} {cy - 0.6} Z", fill=s.lin(cx - 2, cy - 3, cx + 2, cy + 3, [(0, "#ffffff"), (1, "#a9c4dc")]), stroke=INK, sw=0.45))
    cx, cy = cell(16)                    # boule de sorbet
    glow(cx, cy, 6, "#9ff0ff", 0.45)
    s.add(circle(cx, cy, 3.1, fill=vol(s, cx, cy, 3.1, "#ff8fb8"), stroke=INK, sw=0.55))
    for a in range(0, 360, 72):
        s.add(circle(cx + 1.8 * math.cos(math.radians(a)), cy + 1.8 * math.sin(math.radians(a)), 0.35, fill="#ffffff", op=0.8))
    cx, cy = cell(17)                    # wok qui tournoie
    s.add(circle(cx, cy, 4.6, fill=s.rad(cx - 1.5, cy - 1.5, 6, [(0, "#7a7480"), (0.6, "#2c2830"), (1, "#141016")]), stroke=INK, sw=0.6))
    s.add(path(f"M{cx + 3.6} {cy - 1.2} L{cx + 5.8} {cy - 1.6} V{cy + 0.2} L{cx + 3.6} {cy}", fill="#7a3a1c", stroke=INK, sw=0.4))
    s.add(circle(cx, cy, 2.8, fill="none", stroke="#8a8490", sw=0.45))
    cx, cy = cell(18)                    # noisette (batteur)
    s.add(ellipse(cx, cy + 0.3, 2.3, 2.1, fill=vol(s, cx, cy, 2.3, "#c07a3c"), stroke=INK, sw=0.5))
    s.add(path(f"M{cx - 2.1} {cy - 0.4} Q{cx} {cy - 2.8} {cx + 2.1} {cy - 0.4}", fill="#6e3c1f", stroke=INK, sw=0.4))
    s.save("bullets")


# ------------------------------------------------------------------ ennemis
EN = 24


def fly(s: Svg, ox, oy, frame) -> None:
    cx, cy = ox + 12, oy + 12 + (0.6 if frame == 1 else 0)
    up = frame != 1
    for sx in (-1, 1):
        wy = cy - (4.5 if up else 1.0)
        s.add(ellipse(cx + sx * 4.6, wy, 4.2, 2.6 if up else 2.0, fill=s.rad(cx + sx * 4, wy - 1, 5, [(0, "#ffffff", 0.95), (1, "#bfe9ff", 0.55)]),
                      stroke=INK, sw=0.5))
        s.add(path(f"M{f(cx + sx * 1.8)} {f(wy + 0.3)} L{f(cx + sx * 7.5)} {f(wy - 0.2)}", stroke="#8fb6cc", sw=0.35))
    s.add(ellipse(cx, cy + 2.4, 3.6, 4.0, fill=vol(s, cx, cy + 2.4, 4, "#355a52"), stroke=INK))
    for k in range(3):
        s.add(path(f"M{f(cx - 3)} {f(cy + 1.8 + k * 1.6)} q3 0.8 6 0", stroke="#9be0c8", sw=0.45, op=0.6))
    s.add(circle(cx, cy - 1.3, 3.2, fill=vol(s, cx, cy - 1.3, 3.2, "#2a3b44"), stroke=INK))
    for sx in (-1, 1):
        s.add(circle(cx + sx * 1.6, cy - 1.6, 1.6, fill=s.rad(cx + sx * 1.6 - 0.5, cy - 2.2, 2, [(0, "#ff9a8a"), (1, "#c0182a")]), stroke=INK, sw=0.45))
        s.add(circle(cx + sx * 1.6 - 0.5, cy - 2.2, 0.45, fill="#ffffff"))
    s.add(path(f"M{f(cx - 1)} {f(cy - 4.2)} q-1 -2 -2.4 -2.2 M{f(cx + 1)} {f(cy - 4.2)} q1 -2 2.4 -2.2", stroke=INK, sw=0.5))


def meatball(s: Svg, ox, oy, frame) -> None:
    squash = {0: (1.0, 1.0), 1: (1.06, 0.94), 2: (1.18, 0.82), 3: (1.0, 1.0)}[frame]
    cx, cy = ox + 12, oy + 22 - 7.5 * squash[1]
    rx, ry = 7.2 * squash[0], 7.5 * squash[1]
    base = "#a3532e" if frame != 2 else "#c4482e"
    s.add(ellipse(cx, cy, rx, ry, fill=vol(s, cx, cy, 7.5, base, 0.35, 0.45), stroke=INK))
    rnd = random.Random(7 + frame)
    for _ in range(9):
        a = rnd.uniform(0, math.tau)
        d = rnd.uniform(1.5, 5.5)
        s.add(circle(cx + math.cos(a) * d * squash[0], cy + math.sin(a) * d * squash[1], rnd.uniform(0.6, 1.1),
                     fill=rnd.choice(("#6e3218", "#c9784a", "#5f8f3a")), op=0.75))
    s.add(path(f"M{f(cx - rx * 0.8)} {f(cy - ry * 0.45)} Q{f(cx - 2)} {f(cy - ry * 1.05)} {f(cx + rx * 0.8)} {f(cy - ry * 0.5)} "
               f"L{f(cx + rx * 0.55)} {f(cy - ry * 0.1)} Q{f(cx + 2)} {f(cy + 1)} {f(cx + 1)} {f(cy - ry * 0.25)} Q{f(cx - 1)} {f(cy + 2.5)} {f(cx - 2.2)} {f(cy - ry * 0.2)} Z",
               fill=s.lin(0, cy - ry, 0, cy + 2, [(0, "#ff6a4a"), (1, "#b8221c")]), stroke=INK, sw=0.55))
    s.add(gloss(cx - 2.5, cy - ry * 0.7, 1.8, 0.7, 0.6))
    s.add(eyes(cx, cy + 0.5, 2.4, "angry", 0.95))
    if frame == 3:
        for k in range(3):
            s.add(path(f"M{f(cx - rx - 2 - k)} {f(cy - 3 + k * 3)} h-3", stroke="#ffffff", sw=0.9, op=0.75))


def pea_pod(s: Svg, ox, oy, frame) -> None:
    cx, cy = ox + 12, oy + 13
    open_ = {0: 0.0, 1: 0.5, 2: 1.0, 3: 0.2}[frame]
    s.add(path(smooth([(cx - 3.8, cy + 9), (cx - 6, cy + 2), (cx - 4.5, cy - 6), (cx, cy - 9.5), (cx + 4.5, cy - 6), (cx + 6, cy + 2), (cx + 3.8, cy + 9)], True),
               fill=s.lin(cx - 6, 0, cx + 6, 0, [(0, "#2f7a3a"), (0.5, "#7ccf5a"), (1, "#2f7a3a")]), stroke=INK))
    w = 1.2 + open_ * 2.6
    s.add(path(f"M{f(cx)} {f(cy - 8)} Q{f(cx - w)} {f(cy)} {f(cx)} {f(cy + 8)} Q{f(cx + w)} {f(cy)} {f(cx)} {f(cy - 8)} Z", fill="#1d4a24", stroke=INK, sw=0.5))
    if open_ > 0.3:
        for k, py in enumerate((-4.8, 0, 4.8)):
            r = 1.0 + open_ * 0.9
            s.add(circle(cx, cy + py, r, fill=vol(s, cx, cy + py, r, "#8fe066"), stroke=INK, sw=0.45))
    s.add(path(f"M{f(cx)} {f(cy - 9.4)} q2 -2 1 -3.6", stroke="#2f7a3a", sw=1.2))
    for sx in (-1, 1):
        s.add(ellipse(cx + sx * 4.3, cy - 3.2, 0.9, 1.3, fill=INK))
        s.add(path(f"M{f(cx + sx * 5.6)} {f(cy - 5.6)} L{f(cx + sx * 3.2)} {f(cy - 4.9)}", stroke=INK, sw=0.6))
    s.add(gloss(cx - 3.5, cy - 4.5, 0.8, 2.2, 0.45, 10))


def chili(s: Svg, ox, oy, frame) -> None:
    cx, cy = ox + 12, oy + 12 + (0.5 if frame == 1 else 0)
    hot = frame == 2
    if hot:
        s.add(circle(cx, cy, 10.5, fill=s.rad(cx, cy, 10.5, [(0, "#ffd23f", 0.7), (1, "#ff5a2a", 0)])))
    base = "#ff7a2a" if hot else "#e2302a"
    for sx, d in ((-2.4, 0.6 if frame == 1 else 0), (2.4, 0 if frame == 1 else 0.6)):
        s.add(path(f"M{f(cx + sx * 0.7)} {f(cy + 6)} L{f(cx + sx)} {f(cy + 9.6 + d)}", stroke=INK, sw=1.4))
        s.add(ellipse(cx + sx + 0.4, cy + 9.8 + d, 1.5, 0.8, fill=INK))
    s.add(path(smooth([(cx - 1.5, cy - 6.5), (cx - 5.2, cy - 2), (cx - 4.2, cy + 4), (cx + 0.5, cy + 7.6), (cx + 4.6, cy + 3), (cx + 4.6, cy - 3), (cx + 1.8, cy - 6.6)], True),
               fill=vol(s, cx, cy, 6, base, 0.45, 0.4), stroke=INK))
    s.add(path(f"M{f(cx - 3)} {f(cy - 6.4)} Q{f(cx)} {f(cy - 9)} {f(cx + 3)} {f(cy - 6.4)} Q{f(cx)} {f(cy - 5)} {f(cx - 3)} {f(cy - 6.4)} Z", fill="#5aa83e", stroke=INK, sw=0.55))
    s.add(path(f"M{f(cx)} {f(cy - 7.6)} q0.5 -2.6 2.6 -3.4", stroke="#3d7a2a", sw=1.2))
    s.add(gloss(cx - 2.6, cy - 1.8, 0.9, 2.4, 0.6, 15))
    s.add(eyes(cx, cy - 1.2, 1.9, "angry", 0.85))
    s.add(path(f"M{f(cx - 1.4)} {f(cy + 2.4)} Q{f(cx)} {f(cy + 1.4)} {f(cx + 1.4)} {f(cy + 2.4)}", stroke=INK, sw=0.55))


def onion(s: Svg, ox, oy, frame) -> None:
    cx, cy = ox + 12, oy + 14 + (-0.5 if frame == 1 else 0)
    s.add(path(smooth([(cx, cy - 9), (cx - 4, cy - 4), (cx - 7.6, cy + 1.5), (cx - 4.6, cy + 7.6), (cx + 4.6, cy + 7.6), (cx + 7.6, cy + 1.5), (cx + 4, cy - 4)], True),
               fill=vol(s, cx, cy, 8, "#b46bd8", 0.5, 0.4), stroke=INK))
    for sx in (-3.6, 0, 3.6):
        s.add(path(f"M{f(cx + sx * 0.3)} {f(cy - 7.5)} Q{f(cx + sx * 1.5)} {f(cy)} {f(cx + sx * 0.8)} {f(cy + 7.4)}", stroke="#e8c8f8", sw=0.45, op=0.7))
    s.add(path(f"M{f(cx - 0.6)} {f(cy - 8.6)} q-1.4 -2.5 -0.4 -4.6 M{f(cx + 0.6)} {f(cy - 8.6)} q1.2 -2.2 2.8 -3.2", stroke="#5aa83e", sw=1.1))
    s.add(eyes(cx, cy + 0.6, 2.4, "sad", 0.95))
    for sx in (-1, 1):
        s.add(path(f"M{f(cx + sx * 2.4)} {f(cy + 2.2)} q{f(sx * 0.6)} 1.6 0 2.8", stroke="#7fd0ff", sw=0.9))
    if frame == 2:
        s.add(ellipse(cx, cy + 4.6, 1.5, 1.2, fill="#5a2048", stroke=INK, sw=0.5))
    else:
        s.add(path(f"M{f(cx - 1.4)} {f(cy + 5)} Q{f(cx)} {f(cy + 4)} {f(cx + 1.4)} {f(cy + 5)}", stroke=INK, sw=0.55))
    s.add(gloss(cx - 3.8, cy - 1.5, 1.0, 2.6, 0.5, 20))


def carrot(s: Svg, ox, oy, frame) -> None:
    cx, cy = ox + 12, oy + 13 + (0.4 if frame == 1 else 0)
    for a in (-28, 0, 28):
        s.add(g([path(f"M{f(cx)} {f(cy - 6)} q-1.6 -4 0 -6.5 q1.6 2.5 0 6.5 Z", fill="#5aa83e", stroke=INK, sw=0.5)],
                tr=f"rotate({a} {f(cx)} {f(cy - 6)})"))
    s.add(path(f"M{f(cx - 4.6)} {f(cy - 5.5)} Q{f(cx)} {f(cy - 7.4)} {f(cx + 4.6)} {f(cy - 5.5)} L{f(cx + 1.2)} {f(cy + 9.5)} Q{f(cx)} {f(cy + 10.4)} {f(cx - 1.2)} {f(cy + 9.5)} Z",
               fill=s.lin(cx - 5, 0, cx + 5, 0, [(0, "#ffb05a"), (0.5, "#ff8a1c"), (1, "#c65a10")]), stroke=INK))
    for k, y in enumerate((-2.0, 1.5, 5.0)):
        s.add(path(f"M{f(cx - 3.4 + k * 0.8)} {f(cy + y)} h{f(1.6 - k * 0.2)}", stroke="#b04e10", sw=0.5))
    s.add(circle(cx + 1.7, cy - 2.6, 1.5, fill="none", stroke="#ffe27a", sw=0.45))
    s.add(ellipse(cx - 1.6, cy - 2.6, 0.7, 1.0, fill=INK))
    s.add(ellipse(cx + 1.7, cy - 2.6, 0.75, 1.05, fill=INK))
    s.add(path(f"M{f(cx + 3.2)} {f(cy - 2.4)} q0.6 2 -0.4 3.8", stroke="#ffe27a", sw=0.4))
    if frame == 2:
        s.add(circle(cx + 1.7, cy - 2.6, 2.6, fill="#ff3a2a", op=0.35))
    s.add(gloss(cx - 2.6, cy - 3, 0.7, 2.4, 0.55, 12))


def ice_cube(s: Svg, ox, oy, frame) -> None:
    sq = {0: (1, 1), 1: (1.04, 0.96), 2: (1.16, 0.84), 3: (1, 1)}[frame]
    w, h = 14 * sq[0], 13 * sq[1]
    cx, by = ox + 12, oy + 21
    x, y = cx - w / 2, by - h
    s.add(path(rrect_d(x, y, w, h, (3, 3, 3, 3)), fill=s.lin(x, y, x + w, y + h, [(0, "#f4feff"), (0.45, "#a8eaff"), (1, "#4aa6d6")]), stroke=INK))
    s.add(path(rrect_d(x + 1.5, y + 1.3, w - 3, 3.6, (2, 2, 1, 1)), fill="#ffffff", op=0.55))
    s.add(path(f"M{f(x + w - 3)} {f(y + 4)} V{f(by - 3)}", stroke="#ffffff", sw=0.7, op=0.6))
    s.add(eyes(cx, y + h * 0.55, 2.6, "angry", 0.9, "#1d4a6a"))
    s.add(path(f"M{f(cx - 1.5)} {f(y + h * 0.8)} h3", stroke=INK, sw=0.55))


ENEMY_ROWS = (fly, meatball, pea_pod, chili, onion, carrot, ice_cube)


def enemies_sheet() -> None:
    s = Svg(EN * 4, EN * len(ENEMY_ROWS))
    for r, fn in enumerate(ENEMY_ROWS):
        for c in range(4):
            st = len(s.parts)
            fn(s, c * EN, r * EN, c)
            framed(s, st, c * EN, r * EN, EN, EN)
    s.save("enemies")


# ------------------------------------------------------------------ boss
BOSS = 64


def boss_meatball(s: Svg, ox, oy, frame) -> None:
    cx, cy = ox + 32, oy + 36 + (1 if frame == 1 else 0)
    r = 22 if frame != 2 else 23
    s.add(circle(cx, cy, r, fill=vol(s, cx, cy, r, "#9a4a28", 0.35, 0.5), stroke=INK, sw=1.1))
    rnd = random.Random(42)
    for _ in range(40):
        a = rnd.uniform(0, math.tau)
        d = rnd.uniform(3, r - 3)
        s.add(circle(cx + math.cos(a) * d, cy + math.sin(a) * d, rnd.uniform(0.9, 2.0),
                     fill=rnd.choice(("#6e3218", "#c9784a", "#5f8f3a", "#7a3a1c")), op=0.7))
    s.add(path(f"M{cx - 20} {cy - 6} Q{cx - 12} {cy - 26} {cx + 2} {cy - 22} Q{cx + 16} {cy - 26} {cx + 20} {cy - 8} "
               f"Q{cx + 18} {cy + 2} {cx + 14} {cy - 4} Q{cx + 12} {cy + 8} {cx + 8} {cy - 2} Q{cx + 2} {cy + 10} {cx - 3} {cy - 3} "
               f"Q{cx - 8} {cy + 5} {cx - 11} {cy - 3} Q{cx - 16} {cy + 6} {cx - 20} {cy - 6} Z",
               fill=s.lin(0, cy - 26, 0, cy + 8, [(0, "#ff7a5a"), (0.5, "#e2302a"), (1, "#9a1a16")]), stroke=INK, sw=0.9))
    s.add(gloss(cx - 8, cy - 18, 5, 1.8, 0.55))
    # Feuilles de basilic
    for a in (-30, 20):
        s.add(g([path(f"M{cx} {cy - 22} q-4 -7 0 -12 q4 5 0 12 Z", fill=s.lin(0, cy - 34, 0, cy - 22, [(0, "#9be070"), (1, "#3d7a2a")]), stroke=INK, sw=0.7)],
                tr=f"rotate({a} {cx} {cy - 22})"))
    # Visage
    s.add(eyes(cx, cy + 4, 6.5, "angry", 2.3))
    if frame == 2:
        s.add(path(f"M{cx - 6} {cy + 13} Q{cx} {cy + 8} {cx + 6} {cy + 13} Q{cx} {cy + 18} {cx - 6} {cy + 13} Z", fill="#5a1a1a", stroke=INK, sw=0.8))
        s.add(path(f"M{cx - 4} {cy + 11} h8", stroke="#ffffff", sw=1.2))
    else:
        s.add(path(f"M{cx - 5} {cy + 13} Q{cx} {cy + 11} {cx + 5} {cy + 13}", stroke=INK, sw=1.1))
    # Moustache de persil
    s.add(path(f"M{cx - 9} {cy + 10} Q{cx - 4} {cy + 7} {cx} {cy + 10} Q{cx + 4} {cy + 7} {cx + 9} {cy + 10}", stroke="#3d7a2a", sw=2.2))


def boss_chili(s: Svg, ox, oy, frame) -> None:
    cx, cy = ox + 32, oy + 34 + (1 if frame == 1 else 0)
    if frame == 2:
        s.add(circle(cx, cy, 30, fill=s.rad(cx, cy, 30, [(0, "#ffd23f", 0.6), (1, "#ff5a2a", 0)])))
    for k, a in enumerate((-40, -20, 0, 20, 40)):
        h = 9 + (k % 2) * 4 + (3 if frame == 2 else 0)
        s.add(g([path(f"M{cx - 4} {cy - 22} Q{cx} {cy - 22 - h * 1.6} {cx + 4} {cy - 22} Z", fill=s.lin(0, cy - 22 - h * 1.6, 0, cy - 22, [(0, "#fff6b0"), (0.5, "#ffb23c"), (1, "#e2463c")]))],
                tr=f"rotate({a} {cx} {cy - 6})"))
    s.add(path(smooth([(cx - 6, cy - 22), (cx - 18, cy - 12), (cx - 18, cy + 8), (cx - 6, cy + 22), (cx + 4, cy + 26), (cx + 16, cy + 14), (cx + 18, cy - 8), (cx + 8, cy - 22)], True),
               fill=vol(s, cx, cy, 22, "#e2302a" if frame != 2 else "#ff5a2a", 0.4, 0.45), stroke=INK, sw=1.1))
    s.add(path(f"M{cx - 12} {cy - 21} Q{cx} {cy - 30} {cx + 12} {cy - 21} Q{cx} {cy - 16} {cx - 12} {cy - 21} Z", fill=s.lin(0, cy - 30, 0, cy - 16, [(0, "#9be070"), (1, "#3d7a2a")]), stroke=INK, sw=0.9))
    s.add(path(f"M{cx} {cy - 26} q2 -6 8 -8", stroke="#2f5e22", sw=3))
    s.add(gloss(cx - 9, cy - 6, 2.6, 7, 0.55, 15))
    s.add(eyes(cx, cy - 4, 6, "angry", 2.2))
    s.add(path(f"M{cx - 11} {cy + 6} Q{cx - 5} {cy + 2} {cx} {cy + 6} Q{cx + 5} {cy + 2} {cx + 11} {cy + 6} Q{cx + 6} {cy + 9} {cx} {cy + 7} Q{cx - 6} {cy + 9} {cx - 11} {cy + 6} Z",
               fill="#3b2430", stroke=INK, sw=0.6))
    if frame == 2:
        s.add(path(f"M{cx - 5} {cy + 11} Q{cx} {cy + 8} {cx + 5} {cy + 11} Q{cx} {cy + 17} {cx - 5} {cy + 11} Z", fill="#5a1a1a", stroke=INK, sw=0.8))


def boss_cabbage(s: Svg, ox, oy, frame) -> None:
    cx, cy = ox + 32, oy + 35 + (1 if frame == 1 else 0)
    for k in range(8):
        a = k * 45 + (8 if frame == 1 else 0)
        s.add(g([path(f"M{cx} {cy} Q{cx - 14} {cy - 18} {cx} {cy - 28} Q{cx + 14} {cy - 18} {cx} {cy} Z",
                      fill=s.lin(0, cy - 28, 0, cy, [(0, "#e8fff0"), (0.5, "#9fe0b0"), (1, "#4a9a6a")]), stroke=INK, sw=0.8)],
                tr=f"rotate({a} {cx} {cy})"))
    s.add(circle(cx, cy, 17, fill=vol(s, cx, cy, 17, "#8ed8a8", 0.5, 0.4), stroke=INK, sw=1.0))
    for a in (-50, -15, 15, 50):
        s.add(g([path(f"M{cx} {cy + 14} Q{cx - 3} {cy} {cx} {cy - 15}", stroke="#d8ffe4", sw=1.1, op=0.8)], tr=f"rotate({a} {cx} {cy})"))
    # Givre
    rnd = random.Random(5)
    for _ in range(14):
        x, y = cx + rnd.uniform(-24, 24), cy + rnd.uniform(-26, 22)
        s.add(path(star_d(x, y, 1.6, 0.5, 4, rnd.uniform(0, 90)), fill="#ffffff", op=0.85))
    s.add(eyes(cx, cy - 1, 5.5, "angry", 2.0, "#1d4a6a"))
    if frame == 2:
        s.add(ellipse(cx, cy + 9, 5, 3.5, fill="#1d3a4a", stroke=INK, sw=0.8))
        for k in range(4):
            s.add(path(f"M{cx - 3.5 + k * 2.3} {cy + 6} l1 2.4 l1 -2.4", fill="#ffffff"))
    else:
        s.add(path(f"M{cx - 5} {cy + 9} Q{cx} {cy + 6} {cx + 5} {cy + 9}", stroke=INK, sw=1.1))
    s.add(gloss(cx - 7, cy - 10, 4, 1.6, 0.6))


def bosses_sheet() -> None:
    s = Svg(BOSS * 3, BOSS * 3)
    for r, fn in enumerate((boss_meatball, boss_chili, boss_cabbage)):
        for c in range(3):
            st = len(s.parts)
            fn(s, c * BOSS, r * BOSS, c)
            framed(s, st, c * BOSS, r * BOSS, BOSS, BOSS)
    s.save("bosses")


# ------------------------------------------------------------------ décor des étages
THEMES = {
    # sol, joints, mur (face), mur (haut), accent
    "pantry": dict(floor=("#d9a66c", "#c18a52", "#a8723e"), grout="#7a4a24", wall=("#e8d6b8", "#c9b08a"), brick="#b0603a",
                   cap=("#6a4a3a", "#4a3028"), accent="#5aa83e"),
    "kitchen": dict(floor=("#f4efe6", "#3d3a44"), grout="#9a948a", wall=("#ffffff", "#dfe6ea"), brick="#e2463c",
                    cap=("#4d4a56", "#2e2c36"), accent="#e2463c"),
    "cold": dict(floor=("#cfeaf6", "#a8d4ea", "#86bcd8"), grout="#5e8fae", wall=("#c3cfdb", "#8f9fb0"), brick="#5e6c7c",
                 cap=("#3a4a5e", "#232f3e"), accent="#7fe0ff"),
    "brigade": dict(floor=("#d8744a", "#c4623c", "#e08a5c"), grout="#f3e3c4", wall=("#3f8a6e", "#2a6450"), brick="#8a5a34",
                    cap=("#5a3a2a", "#3a2418"), accent="#ffd23f"),
}


def floor_tex(theme: str) -> None:
    t = THEMES[theme]
    s = Svg(64, 64)
    rnd = random.Random(sum(map(ord, theme)))
    if theme == "pantry":
        # Parquet : lattes horizontales décalées
        for row in range(4):
            y = row * 16
            off = (row % 2) * 24
            for k in range(-1, 3):
                x = off + k * 48
                col = rnd.choice(t["floor"])
                s.add(rect(x, y, 48, 16, 0, fill=s.lin(0, y, 0, y + 16, [(0, mix(col, "#ffffff", 0.18)), (1, mix(col, "#000000", 0.08))])))
                for _ in range(3):
                    gy = y + rnd.uniform(3, 13)
                    s.add(path(f"M{f(x + rnd.uniform(2, 10))} {f(gy)} q12 {f(rnd.uniform(-1.2, 1.2))} {f(rnd.uniform(20, 34))} 0", stroke=t["grout"], sw=0.4, op=0.35))
                s.add(path(f"M{x} {y} V{y + 16}", stroke=t["grout"], sw=0.8, op=0.8))
                s.add(circle(x + 4, y + 8, 0.6, fill=t["grout"], op=0.6))
                s.add(circle(x + 44, y + 8, 0.6, fill=t["grout"], op=0.6))
            s.add(path(f"M0 {y} H64", stroke=t["grout"], sw=0.9, op=0.85))
            s.add(path(f"M0 {y + 0.8} H64", stroke="#ffffff", sw=0.4, op=0.25))
    elif theme == "kitchen":
        # Damier noir et blanc
        for r in range(4):
            for c in range(4):
                light = (r + c) % 2 == 0
                col = t["floor"][0] if light else t["floor"][1]
                x, y = c * 16, r * 16
                s.add(rect(x, y, 16, 16, 0, fill=s.lin(x, y, x + 16, y + 16, [(0, mix(col, "#ffffff", 0.15)), (1, mix(col, "#000000", 0.08))])))
                s.add(path(f"M{x + 2} {y + 2.5} q4 -1 8 0", stroke="#ffffff", sw=0.6, op=0.35 if light else 0.12))
        for k in range(5):
            s.add(path(f"M0 {k * 16} H64 M{k * 16} 0 V64", stroke=t["grout"], sw=0.7, op=0.8))
    elif theme == "brigade":
        # Tomettes de restaurant et cabochons crème
        for r in range(4):
            for c in range(4):
                col = rnd.choice(t["floor"])
                x, y = c * 16, r * 16
                s.add(rect(x + 0.4, y + 0.4, 15.2, 15.2, 1.4, fill=s.lin(x, y, x + 16, y + 16, [(0, mix(col, "#ffffff", 0.2)), (1, mix(col, "#000000", 0.1))])))
                s.add(path(f"M{x + 2.5} {y + 3} q5 -1.2 10 0", stroke="#ffffff", sw=0.6, op=0.25))
        s.add(rect(0, 0, 64, 64, 0, fill="none", stroke=t["grout"], sw=0.8))
        for k in range(5):
            s.add(path(f"M0 {k * 16} H64 M{k * 16} 0 V64", stroke=t["grout"], sw=0.8, op=0.9))
        for r in range(5):
            for c in range(5):
                s.add(path(f"M{c * 16} {r * 16 - 2.6} l2.6 2.6 l-2.6 2.6 l-2.6 -2.6 Z", fill="#f3e3c4", stroke="#8a5a34", sw=0.3))
    else:
        # Carrelage bleuté givré
        for r in range(4):
            for c in range(4):
                col = rnd.choice(t["floor"])
                x, y = c * 16, r * 16
                s.add(rect(x, y, 16, 16, 0, fill=s.lin(x, y, x + 16, y + 16, [(0, mix(col, "#ffffff", 0.3)), (1, col)])))
        for k in range(5):
            s.add(path(f"M0 {k * 16} H64 M{k * 16} 0 V64", stroke=t["grout"], sw=0.7, op=0.7))
        for _ in range(10):
            x, y = rnd.uniform(4, 60), rnd.uniform(4, 60)
            s.add(path(star_d(x, y, rnd.uniform(1.2, 2.4), 0.4, 6, rnd.uniform(0, 60)), fill="#ffffff", op=0.55))
        for _ in range(3):
            x, y = rnd.uniform(10, 54), rnd.uniform(10, 54)
            s.add(ellipse(x, y, rnd.uniform(5, 9), rnd.uniform(3, 5), fill="#ffffff", op=0.18))
    s.save(f"floor_{theme}")


def wall_tex(theme: str) -> None:
    """Face avant des murs du haut : 64 × 32, raccord horizontal."""
    t = THEMES[theme]
    s = Svg(64, 32)
    s.add(rect(0, 0, 64, 32, 0, fill=vlin(s, 0, 32, t["wall"][0], t["wall"][1])))
    if theme == "pantry":
        # Plâtre en haut, soubassement de briques en bas, étagère
        for r in range(3):
            y = 18 + r * 4.6
            off = (r % 2) * 6
            for k in range(-1, 6):
                x = off + k * 12
                s.add(rect(x + 0.4, y + 0.4, 11.2, 4.0, 0.8, fill=s.lin(0, y, 0, y + 4.6, [(0, mix(t["brick"], "#ffffff", 0.2)), (1, mix(t["brick"], "#000000", 0.15))])))
        s.add(rect(0, 16.5, 64, 2, 0, fill="#8a5a34"))
        s.add(rect(0, 7, 64, 2.2, 0, fill=vlin(s, 7, 9.2, "#c18a52", "#7a4a24")))
        for x, col in ((6, "#e2463c"), (15, "#ffd23f"), (40, "#5aa83e"), (50, "#e2463c")):
            s.add(rect(x, 1.6, 5.4, 5.6, 1.2, fill=s.lin(x, 0, x + 5, 0, [(0, mix(col, "#ffffff", 0.4)), (1, col)]), stroke=INK, sw=0.45))
            s.add(rect(x - 0.3, 1.0, 6.0, 1.4, 0.5, fill="#c9b08a", stroke=INK, sw=0.35))
        s.add(path("M26 6.8 q3 -6 6 0 Z", fill="#f0dcc0", stroke=INK, sw=0.4))
    elif theme == "kitchen":
        # Carreaux métro et frise rouge
        for r in range(5):
            y = 1 + r * 4
            off = (r % 2) * 4
            for k in range(-1, 9):
                x = off + k * 8
                s.add(rect(x + 0.3, y + 0.3, 7.4, 3.4, 0.8, fill=s.lin(0, y, 0, y + 4, [(0, "#ffffff"), (1, "#e2e8ec")]), stroke="#c4ccd2", sw=0.3))
        s.add(rect(0, 21, 64, 2.6, 0, fill=t["brick"]))
        s.add(rect(0, 23.6, 64, 8.4, 0, fill=vlin(s, 23.6, 32, "#b9c3cf", "#7b8594")))
        for x in (8, 40):
            s.add(rect(x, 25, 16, 5, 1, fill="none", stroke="#5e6876", sw=0.5))
            s.add(circle(x + 8, 27.5, 0.9, fill="#5e6876"))
    elif theme == "brigade":
        # Carreaux verts, lambris de bois, casseroles de cuivre suspendues
        for r in range(4):
            y = 1 + r * 4.2
            for k in range(-1, 9):
                x = (r % 2) * 4 + k * 8
                s.add(rect(x + 0.3, y + 0.3, 7.4, 3.6, 0.8, fill=s.lin(0, y, 0, y + 4, [(0, "#6fc4a0"), (1, "#3f8a6e")]), stroke="#2a6450", sw=0.3))
        s.add(rect(0, 18, 64, 1.6, 0, fill="#ffd23f"))
        s.add(rect(0, 19.6, 64, 12.4, 0, fill=vlin(s, 19.6, 32, "#a8703f", "#5a3a20")))
        for x in range(0, 64, 8):
            s.add(path(f"M{x} 19.6 V32", stroke="#4a2c18", sw=0.6, op=0.7))
        s.add(path("M0 2 H64", stroke="#3a2418", sw=0.8))
        for x, r_ in ((10, 3.2), (24, 2.4), (44, 3.6)):
            s.add(path(f"M{x} 2 V{6 - r_ + 3}", stroke=INK, sw=0.4))
            s.add(circle(x, 9 + r_ * 0.3, r_, fill=s.rad(x - 1, 8, r_ * 1.6, [(0, "#ffd0a0"), (0.5, "#d0783c"), (1, "#7a3a1c")]), stroke=INK, sw=0.45))
            s.add(rect(x - 0.5, 9 + r_ * 1.2, 1, 3.5, 0.4, fill="#5a3a20", stroke=INK, sw=0.3))
    else:
        # Panneaux d'acier rivetés, givre
        for k in range(2):
            x = k * 32
            s.add(rect(x + 0.5, 0.5, 31, 31, 1.5, fill=s.lin(x, 0, x + 32, 32, [(0, "#dde6ee"), (0.5, "#aebccb"), (1, "#7e8fa2")]), stroke="#5e6c7c", sw=0.6))
            for rx, ry in ((3, 3), (29, 3), (3, 29), (29, 29)):
                s.add(circle(x + rx, ry, 0.9, fill="#5e6c7c"))
            s.add(path(f"M{x + 6} 12 H{x + 26} M{x + 6} 16 H{x + 26} M{x + 6} 20 H{x + 26}", stroke="#6e7f92", sw=0.6, op=0.6))
        s.add(path("M0 1.5 " + " ".join(f"Q{k * 4 + 2} {4 + (k % 3)} {k * 4 + 4} 1.5" for k in range(16)), fill="none", stroke="#ffffff", sw=1.6, op=0.85))
    s.add(path("M0 31.6 H64", stroke=INK, sw=0.8, op=0.6))
    s.save(f"wall_{theme}")


def cap_tex(theme: str) -> None:
    """Dessus des murs, 32 × 32, raccord dans les deux sens."""
    t = THEMES[theme]
    s = Svg(32, 32)
    s.add(rect(0, 0, 32, 32, 0, fill=t["cap"][0]))
    rnd = random.Random(len(theme))
    for r in range(4):
        for c in range(4):
            x, y = c * 8 + (r % 2) * 4, r * 8
            for dx in (0, -32):
                s.add(rect(x + dx + 0.5, y + 0.5, 7, 7, 1.2, fill=mix(t["cap"][0], t["cap"][1], rnd.uniform(0.1, 0.6))))
    s.save(f"cap_{theme}")


# ------------------------------------------------------------------ obstacles
PROP_W, PROP_H = 32, 40
PROP_BASE = 36   # bas de l'emprise au sol dans la case


def prop_box(s: Svg, ox, w_tiles, h_tiles, height, top_fill, face_fill, rx=1.6):
    """Bloc en 3/4 : dessus + face avant ; renvoie (x, y_dessus, largeur, profondeur)."""
    w = w_tiles * 16 - 1
    x = ox + (PROP_W - w) / 2
    depth = h_tiles * 12
    top_y = PROP_BASE - depth - height
    s.add(path(rrect_d(x, top_y + depth - rx, w, height + rx, (0, 0, rx, rx)), fill=face_fill, stroke=INK))
    s.add(path(rrect_d(x, top_y, w, depth, (rx, rx, rx, rx)), fill=top_fill, stroke=INK))
    return x, top_y, w, depth


def props_sheet() -> None:
    names = []
    s = Svg(PROP_W * 12, PROP_H)

    def begin(i):
        names.append(i)
        return len(s.parts)

    # 0 Caisse de tomates
    o = 0
    st = begin(0)
    x, ty, w, d = prop_box(s, o, 1, 1, 9, s.lin(0, 0, 0, 30, [(0, "#e8b47a"), (1, "#c18a52")]), vlin(s, 20, 36, "#b0723e", "#7a4a24"))
    for k in range(3):
        s.add(path(f"M{x} {ty + d + 2.5 + k * 3} H{x + w}", stroke="#6a3c1c", sw=0.5, op=0.6))
    for tx, tyy in ((x + 4, ty + 4), (x + 10.5, ty + 4.5), (x + 7, ty + 8.5)):
        s.add(circle(tx, tyy, 3.0, fill=vol(s, tx, tyy, 3, "#e8402e"), stroke=INK, sw=0.5))
        s.add(path(star_d(tx, tyy - 2.2, 1.2, 0.4, 5), fill="#5aa83e"))
    framed(s, st, o, 0, PROP_W, PROP_H)
    # 1 Sac de farine
    o = PROP_W
    st = begin(1)
    cx = o + 16
    s.add(path(f"M{cx - 7} 35 Q{cx - 9} 26 {cx - 6} 16 Q{cx - 3} 12 {cx} 13 Q{cx + 3} 12 {cx + 6} 16 Q{cx + 9} 26 {cx + 7} 35 Q{cx} 37 {cx - 7} 35 Z",
               fill=s.lin(cx - 8, 0, cx + 8, 0, [(0, "#d9cdb4"), (0.4, "#fffaf0"), (1, "#c4b496")]), stroke=INK))
    s.add(path(f"M{cx - 4} 14.6 Q{cx} 11 {cx + 4} 14.6", stroke="#a08a64", sw=1.2))
    s.add(path(f"M{cx - 2.6} 12.6 l-1.4 -2.6 M{cx + 2.4} 12.6 l1.6 -2.4", stroke="#a08a64", sw=0.8))
    s.add(rect(cx - 4, 22, 8, 6, 1, fill="none", stroke="#5a7ab0", sw=0.6))
    s.add(path(star_d(cx, 25, 2, 0.8, 5), fill="#5a7ab0"))
    framed(s, st, o, 0, PROP_W, PROP_H)
    # 2 Bocal de cornichons (fragile, souvent des pièces)
    o = PROP_W * 2
    st = begin(2)
    cx = o + 16
    s.add(path(rrect_d(cx - 6, 17, 12, 18.5, (3, 3, 3.5, 3.5)), fill=s.lin(cx - 6, 0, cx + 6, 0, [(0, "#b8e4d0", 0.75), (0.5, "#e8fff4", 0.6), (1, "#7ab8a0", 0.8)]), stroke=INK))
    for px, py, a in ((cx - 2.5, 27, 10), (cx + 2, 25, -15), (cx - 0.5, 31, 80)):
        s.add(g([ellipse(px, py, 1.6, 4.0, fill="#5a8a2a", stroke=INK, sw=0.4)], tr=f"rotate({a} {px} {py})"))
    s.add(rect(cx - 6.6, 13.5, 13.2, 4.2, 1.4, fill=s.lin(0, 13.5, 0, 17.7, [(0, "#ff7a5a"), (1, "#b8221c")]), stroke=INK))
    s.add(gloss(cx - 3.5, 24, 0.9, 4.5, 0.75, 0))
    framed(s, st, o, 0, PROP_W, PROP_H)
    # 3 Tonneau d'huile
    o = PROP_W * 3
    st = begin(3)
    cx = o + 16
    s.add(path(f"M{cx - 7} 18 Q{cx - 8.6} 27 {cx - 7} 35 Q{cx} 37.4 {cx + 7} 35 Q{cx + 8.6} 27 {cx + 7} 18 Z",
               fill=s.lin(cx - 8, 0, cx + 8, 0, [(0, "#7a4a24"), (0.4, "#c18a52"), (1, "#5a3418")]), stroke=INK))
    for y in (21.5, 31):
        s.add(path(f"M{cx - 7.8} {y} Q{cx} {y + 2.2} {cx + 7.8} {y}", stroke="#5e6876", sw=1.3))
    s.add(ellipse(cx, 18, 7, 3.2, fill=s.lin(0, 15, 0, 21, [(0, "#d9a66c"), (1, "#8a5a34")]), stroke=INK))
    s.add(circle(cx + 2, 18, 1.1, fill="#3b2430"))
    s.add(path(f"M{cx - 1} 26 q-2 3 0 4.5 q2 -1.5 0 -4.5 Z", fill="#ffd23f", stroke=INK, sw=0.4))
    framed(s, st, o, 0, PROP_W, PROP_H)
    # 4 Meule de fromage
    o = PROP_W * 4
    st = begin(4)
    cx = o + 16
    s.add(path(f"M{cx - 7.5} 24 V32 Q{cx} 36.5 {cx + 7.5} 32 V24 Z", fill=vlin(s, 24, 36, "#f0b83a", "#c4861c"), stroke=INK))
    s.add(ellipse(cx, 24, 7.5, 4.2, fill=s.rad(cx - 2, 22, 9, [(0, "#fff3a8"), (1, "#ffd23f")]), stroke=INK))
    s.add(path(f"M{cx} 24 L{cx + 7.5} 24 L{cx + 5.2} 27 Z", fill="#ffe27a", stroke=INK, sw=0.5))
    for hx, hy, r in ((cx - 3, 23.4, 1.0), (cx + 1.5, 22.2, 0.7), (cx - 4.5, 30, 1.0), (cx + 3, 31, 0.8)):
        s.add(circle(hx, hy, r, fill="#d9a020"))
    framed(s, st, o, 0, PROP_W, PROP_H)
    # 5 Plan de travail (2 × 1)
    o = PROP_W * 5
    st = begin(5)
    x, ty, w, d = prop_box(s, o, 2, 1, 10, s.lin(0, 0, 0, 30, [(0, "#f4e4c8"), (1, "#d9c09a")]), vlin(s, 20, 36, "#b0723e", "#6a3c1c"))
    s.add(rect(x + 4, ty + 2.5, 11, 7, 1.5, fill=vlin(s, ty, ty + 9, "#e8b47a", "#b0723e"), stroke=INK, sw=0.5))
    s.add(path(f"M{x + 17.5} {ty + 4} l8 3.5", stroke=INK, sw=1.6))
    s.add(path(f"M{x + 17.5} {ty + 4} l8 3.5", stroke="#dfe5ec", sw=0.8))
    s.add(path(f"M{x + 2} {ty + d + 4} H{x + w - 2}", stroke="#5a3418", sw=0.5, op=0.6))
    for hx in (x + 8, x + w - 8):
        s.add(rect(hx - 2, ty + d + 6, 4, 1.4, 0.6, fill="#dfe5ec", stroke=INK, sw=0.35))
    framed(s, st, o, 0, PROP_W, PROP_H)
    # 6-8 Gros meuble 2 × 2, un par étage
    # 6 : étagère de bocaux (garde-manger)
    o = PROP_W * 6
    st = begin(6)
    x, ty, w, d = prop_box(s, o, 2, 2, 8, s.lin(0, 0, 0, 30, [(0, "#d9a66c"), (1, "#a8723e")]), vlin(s, 20, 36, "#8a5a34", "#5a3418"))
    for k, (jx, jy, col) in enumerate(((x + 5, ty + 6, "#e2463c"), (x + 13, ty + 5, "#ffd23f"), (x + 22, ty + 6.5, "#5aa83e"),
                                         (x + 8, ty + 16, "#b46bd8"), (x + 17, ty + 15, "#e8402e"), (x + 25, ty + 17, "#ff8a1c"))):
        s.add(rect(jx - 3, jy - 3.5, 6, 7, 1.5, fill=s.lin(jx - 3, 0, jx + 3, 0, [(0, mix(col, "#ffffff", 0.45)), (1, col)]), stroke=INK, sw=0.45))
        s.add(rect(jx - 3.2, jy - 4.6, 6.4, 1.6, 0.6, fill="#e8d6b8", stroke=INK, sw=0.35))
    framed(s, st, o, 0, PROP_W, PROP_H)
    # 7 : cuisinière (fourneaux)
    o = PROP_W * 7
    st = begin(7)
    x, ty, w, d = prop_box(s, o, 2, 2, 10, s.lin(0, 0, 0, 30, [(0, "#5e5a66"), (1, "#3a3640")]), vlin(s, 20, 36, "#dfe5ec", "#8f9baa"))
    for bx, by in ((x + 8, ty + 7), (x + 22, ty + 7), (x + 8, ty + 18), (x + 22, ty + 18)):
        s.add(circle(bx, by, 4.2, fill="#2a2730", stroke=INK, sw=0.5))
        s.add(circle(bx, by, 3.0, fill="none", stroke="#ff6a2a", sw=0.8, op=0.9))
    s.add(circle(x + 22, ty + 18, 5.4, fill=vol(s, x + 22, ty + 18, 5, "#d27a46"), stroke=INK, sw=0.6))
    s.add(path(f"M{x + 26} {ty + 18} h4", stroke=INK, sw=1.4))
    s.add(rect(x + 4, ty + d + 3, w - 8, 5.5, 1, fill="#2a2730", stroke=INK, sw=0.5))
    s.add(rect(x + 6, ty + d + 4, w - 12, 3.5, 0.8, fill="#ff9a3c", op=0.55))
    framed(s, st, o, 0, PROP_W, PROP_H)
    # 8 : coffre congélateur (chambre froide)
    o = PROP_W * 8
    st = begin(8)
    x, ty, w, d = prop_box(s, o, 2, 2, 10, s.lin(o, 0, o + 32, 30, [(0, "#ffffff"), (1, "#b9d4e4")]), vlin(s, 20, 36, "#c3d6e4", "#7e98ae"))
    s.add(rect(x + 3, ty + 3, w - 6, d - 6, 1.5, fill="none", stroke="#8fb0c8", sw=0.6))
    s.add(rect(x + w / 2 - 4, ty + d - 2, 8, 2.4, 1, fill="#5e6c7c", stroke=INK, sw=0.4))
    s.add(path(f"M{x + 2} {ty + 1.6} " + " ".join(f"Q{f(x + 2 + k * 3 + 1.5)} {f(ty + 4 + (k % 2))} {f(x + 2 + k * 3 + 3)} {f(ty + 1.6)}" for k in range(9)),
               fill="none", stroke="#ffffff", sw=1.4))
    framed(s, st, o, 0, PROP_W, PROP_H)
    # 9 Marmite
    o = PROP_W * 9
    st = begin(9)
    cx = o + 16
    s.add(path(f"M{cx - 7.5} 22 V31 Q{cx} 37 {cx + 7.5} 31 V22 Z", fill=s.lin(cx - 8, 0, cx + 8, 0, [(0, "#5e6876"), (0.4, "#dfe5ec"), (1, "#5e6876")]), stroke=INK))
    s.add(ellipse(cx, 22, 7.5, 3.4, fill=s.rad(cx, 22, 7, [(0, "#ffb03c"), (1, "#d8322a")]), stroke=INK))
    for sx in (-1, 1):
        s.add(path(f"M{cx + sx * 7.5} 24 h{sx * 2}", stroke=INK, sw=1.5))
    for k in range(3):
        s.add(path(smooth([(cx - 3 + k * 3, 19), (cx - 2 + k * 3, 15), (cx - 4 + k * 3, 11)]), stroke="#ffffff", sw=1.0, op=0.6))
    framed(s, st, o, 0, PROP_W, PROP_H)
    # 10 Débris (après destruction)
    o = PROP_W * 10
    st = begin(10)
    rnd = random.Random(3)
    for _ in range(7):
        px, py = o + 16 + rnd.uniform(-7, 7), 31 + rnd.uniform(-3, 3)
        s.add(g([rect(px - 2, py - 0.8, rnd.uniform(3, 5), 1.6, 0.5, fill="#a8723e", stroke=INK, sw=0.35)], tr=f"rotate({rnd.randint(0, 180)} {f(px)} {f(py)})"))
    framed(s, st, o, 0, PROP_W, PROP_H)
    # 11 Bloc de glace
    o = PROP_W * 11
    st = begin(11)
    x, ty, w, d = prop_box(s, o, 1, 1, 9, s.lin(o, 0, o + 32, 30, [(0, "#ffffff", 0.95), (1, "#a8eaff", 0.85)]),
                           s.lin(o, 20, o + 32, 36, [(0, "#a8eaff", 0.9), (1, "#4aa6d6", 0.9)]), 2.2)
    s.add(path(f"M{x + 3} {ty + 3} l4 6 l3 -3", stroke="#ffffff", sw=0.6))
    s.add(gloss(x + 4, ty + 3, 2.2, 0.8, 0.8))
    framed(s, st, o, 0, PROP_W, PROP_H)
    s.save("props")


# ------------------------------------------------------------------ objets et portes
def pickups_sheet() -> None:
    """Cases de 16 × 16 : pièces (4 images), cœur, demi-cœur, clé."""
    s = Svg(16 * 8, 16)
    for i, sx in enumerate((1.0, 0.65, 0.18, 0.65)):
        cx, cy = i * 16 + 8, 8
        st = len(s.parts)
        rx = 4.6 * sx + 0.4
        s.add(ellipse(cx, cy, rx, 4.6, fill=s.lin(cx - rx, cy - 4, cx + rx, cy + 4, [(0, GOLD[0]), (0.45, GOLD[1]), (1, GOLD[2])]), stroke=INK, sw=0.6))
        if sx > 0.5:
            s.add(ellipse(cx, cy, rx * 0.66, 3.0, fill="none", stroke=GOLD[2], sw=0.5))
            s.add(path(f"M{f(cx)} {cy - 1.8} V{cy + 2} M{f(cx - rx * 0.3)} {cy - 1.4} Q{f(cx)} {cy - 2.6} {f(cx + rx * 0.3)} {cy - 1.4}", stroke=GOLD[3], sw=0.6))
        s.add(gloss(cx - rx * 0.35, cy - 2.2, rx * 0.25 + 0.2, 0.8, 0.85))
        framed(s, st, i * 16, 0, 16, 16)

    def heart(cx, cy, k, half=False):
        d = f"M{cx} {cy + 5 * k} C{cx - 7 * k} {cy} {cx - 5.5 * k} {cy - 6 * k} {cx} {cy - 2.6 * k} C{cx + 5.5 * k} {cy - 6 * k} {cx + 7 * k} {cy} {cx} {cy + 5 * k} Z"
        if half:
            cid = s.clip(rrect_d(cx - 8, cy - 8, 8, 16, (0, 0, 0, 0)))
            s.add(path(d, fill="#3b2430", op=0.25))
            s.add(g([path(d, fill=s.rad(cx - 2, cy - 3, 7, [(0, "#ff9a8a"), (0.5, "#e8304a"), (1, "#9a1030")]))], clip=cid))
            s.add(path(d, stroke=INK, sw=0.6))
        else:
            s.add(path(d, fill=s.rad(cx - 2, cy - 3, 7, [(0, "#ff9a8a"), (0.5, "#e8304a"), (1, "#9a1030")]), stroke=INK, sw=0.6))
            s.add(gloss(cx - 2.6 * k, cy - 2.2 * k, 1.4 * k, 0.8 * k, 0.8))

    heart(4 * 16 + 8, 8.5, 1.0)
    heart(5 * 16 + 8, 8.5, 1.0, True)
    # 6 : ingrédient mystère (sac de marché)
    cx = 6 * 16 + 8
    s.add(path(f"M{cx - 5} 6 L{cx - 6} 14 H{cx + 6} L{cx + 5} 6 Z", fill=vlin(s, 6, 14, "#e8c890", "#b08a50"), stroke=INK, sw=0.6))
    s.add(circle(cx - 2, 5, 2.2, fill=vol(s, cx - 2, 5, 2.2, "#e8402e"), stroke=INK, sw=0.5))
    s.add(path(f"M{cx + 1} 6 q1 -5 3 -5", stroke="#5aa83e", sw=1.4))
    s.save("pickups")

    # Coffre (24 × 20 : fermé, ouvert)
    c = Svg(48, 20)
    for i in range(2):
        o = i * 24
        st = len(c.parts)
        c.add(path(rrect_d(o + 2, 9, 20, 10, (0, 0, 2, 2)), fill=vlin(c, 9, 19, "#c4482e", "#7a2418"), stroke=INK))
        c.add(rect(o + 2, 12, 20, 1.6, 0, fill=GOLD[1], stroke=INK, sw=0.4))
        if i == 0:
            c.add(path(rrect_d(o + 1.6, 3, 20.8, 7, (5, 5, 0, 0)), fill=vlin(c, 3, 10, "#ff7a5a", "#b8301c"), stroke=INK))
            c.add(rect(o + 10, 7.5, 4, 5, 1, fill=vlin(c, 7.5, 12.5, GOLD[0], GOLD[2]), stroke=INK, sw=0.5))
            c.add(gloss(o + 7, 4.8, 3, 0.8, 0.6, 0))
        else:
            c.add(ellipse(o + 12, 9.5, 9.5, 2.4, fill="#2a1418", stroke=INK, sw=0.5))
            c.add(path(rrect_d(o + 1.6, 0.5, 20.8, 6, (2, 2, 4, 4)), fill=vlin(c, 0.5, 6.5, "#b8301c", "#ff7a5a"), stroke=INK))
            c.add(circle(o + 12, 9, 6, fill=c.rad(o + 12, 9, 6, [(0, "#fff3a8", 0.9), (1, "#ffd23f", 0)])))
        framed(c, st, o, 0, 24, 20)
    c.save("chest")

    # Cloche de service (24 × 24 : fermée, soulevée)
    k = Svg(48, 24)
    for i in range(2):
        o = i * 24
        st = len(k.parts)
        k.add(ellipse(o + 12, 20, 10.5, 3.0, fill=vlin(k, 17, 23, "#ffffff", "#9aa3b0"), stroke=INK))
        lift = -5 if i == 1 else 0
        if i == 1:
            k.add(circle(o + 12, 15, 6, fill=k.rad(o + 12, 15, 7, [(0, "#fff3a8", 0.95), (1, "#ffd23f", 0)])))
            k.add(path(star_d(o + 12, 15, 3.6, 1.4, 4), fill="#ffffff"))
        k.add(path(f"M{o + 3} {19 + lift} Q{o + 3} {7 + lift} {o + 12} {7 + lift} Q{o + 21} {7 + lift} {o + 21} {19 + lift} Z",
                   fill=k.lin(o + 3, 0, o + 21, 0, [(0, "#9aa3b0"), (0.35, "#ffffff"), (1, "#7b8594")]), stroke=INK))
        k.add(circle(o + 12, 6 + lift, 1.8, fill="#dfe5ec", stroke=INK, sw=0.6))
        k.add(gloss(o + 8, 11 + lift, 1.2, 3.5, 0.8, 30))
        framed(k, st, o, 0, 24, 24)
    k.save("cloche")

    # Trappe vers l'étage suivant (32 × 32 : fermée, ouverte)
    t = Svg(64, 32)
    for i in range(2):
        o = i * 32
        st = len(t.parts)
        t.add(rect(o + 2, 4, 28, 26, 3, fill=vlin(t, 4, 30, "#5e6876", "#3a4250"), stroke=INK))
        if i == 0:
            t.add(rect(o + 4.5, 6.5, 23, 21, 2, fill=t.lin(0, 6, 0, 28, [(0, "#a8723e"), (1, "#6a3c1c")]), stroke=INK, sw=0.6))
            for k2 in range(1, 4):
                t.add(path(f"M{o + 4.5} {6.5 + k2 * 5.3} H{o + 27.5}", stroke="#4a2810", sw=0.6))
            t.add(circle(o + 16, 17, 2.2, fill="none", stroke="#dfe5ec", sw=1.0))
        else:
            t.add(rect(o + 4.5, 6.5, 23, 21, 2, fill=t.rad(o + 16, 17, 14, [(0, "#ffb03c"), (0.4, "#5a2a18"), (1, "#140a10")]), stroke=INK, sw=0.6))
            for k2 in range(4):
                t.add(path(f"M{o + 9} {10 + k2 * 4.5} H{o + 23}", stroke="#c18a52", sw=1.2))
            t.add(path(f"M{o + 9} 7 V27 M{o + 23} 7 V27", stroke="#8a5a34", sw=1.4))
        framed(t, st, o, 0, 32, 32)
    t.save("trapdoor")

    # Volets de porte : face (48 × 32) et grille vue de dessus (16 × 48)
    d = Svg(64, 48)
    d.add(rect(0, 0, 48, 32, 1.5, fill=vlin(d, 0, 32, "#b9c3cf", "#6e7a8a"), stroke=INK))
    for k2 in range(1, 8):
        d.add(path(f"M1 {k2 * 4} H47", stroke="#4e5868", sw=0.6))
        d.add(path(f"M1 {k2 * 4 + 0.8} H47", stroke="#ffffff", sw=0.4, op=0.4))
    d.add(rect(18, 26, 12, 3, 1, fill="#ffd23f", stroke=INK, sw=0.5))
    d.add(rect(48, 0, 16, 48, 2, fill=d.lin(48, 0, 64, 0, [(0, "#6e7a8a"), (0.5, "#c3cdd8"), (1, "#5e6876")]), stroke=INK))
    for k2 in range(1, 6):
        d.add(path(f"M49 {k2 * 8} H63", stroke="#3a4250", sw=1.0))
    d.add(path("M50 3 L62 45 M62 3 L50 45", stroke="#ffd23f", sw=1.2, op=0.8))
    d.save("doors")

    # Ombre portée douce
    o2 = Svg(16, 8)
    o2.add(ellipse(8, 4, 8, 4, fill=o2.rad(8, 4, 8, [(0, "#1a0f18", 0.5), (0.6, "#1a0f18", 0.3), (1, "#1a0f18", 0)])))
    o2.save("shadow")


# ------------------------------------------------------------------ interface
def ui_sheet() -> None:
    """Cases de 16 × 16 : 0 cœur plein, 1 demi, 2 vide, 3 pièce, 4 viseur,
    5 boss, 6 coffre, 7 cloche, 8 épicerie, 9 trappe, 10 réceptacle de cœur,
    11 panier, 12 flamme (cuisson), 13 glissade, 14 crâne, 15 étoile."""
    s = Svg(16 * 16, 16)

    def heart_d(cx, cy, k=1.0):
        return f"M{cx} {cy + 5.4 * k} C{cx - 7.4 * k} {cy} {cx - 5.8 * k} {cy - 6.2 * k} {cx} {cy - 2.6 * k} C{cx + 5.8 * k} {cy - 6.2 * k} {cx + 7.4 * k} {cy} {cx} {cy + 5.4 * k} Z"

    red = s.rad(6, 5, 8, [(0, "#ff9a8a"), (0.5, "#e8304a"), (1, "#9a1030")])
    s.add(path(heart_d(8, 8.6), fill=red, stroke=INK, sw=0.8), gloss(5.4, 6.4, 1.5, 0.9, 0.85))
    cid = s.clip(rrect_d(16, 0, 8, 16, (0, 0, 0, 0)))
    s.add(path(heart_d(24, 8.6), fill="#3b2430", op=0.35))
    s.add(g([path(heart_d(24, 8.6), fill=s.rad(22, 5, 8, [(0, "#ff9a8a"), (0.5, "#e8304a"), (1, "#9a1030")]))], clip=cid))
    s.add(path(heart_d(24, 8.6), stroke=INK, sw=0.8))
    s.add(path(heart_d(40, 8.6), fill="#3b2430", op=0.35, stroke=INK, sw=0.8))
    # 3 pièce
    s.add(circle(56, 8, 5.2, fill=s.lin(51, 3, 61, 13, [(0, GOLD[0]), (0.45, GOLD[1]), (1, GOLD[2])]), stroke=INK, sw=0.7))
    s.add(circle(56, 8, 3.5, fill="none", stroke=GOLD[2], sw=0.5), gloss(54, 5.6, 1.4, 0.7, 0.85))
    # 4 viseur
    cx = 72
    s.add(circle(cx, 8, 5, fill="none", stroke=INK, sw=2.2), circle(cx, 8, 5, fill="none", stroke="#ffffff", sw=1.0))
    for a in range(4):
        dx, dy = [(0, -1), (1, 0), (0, 1), (-1, 0)][a]
        s.add(path(f"M{cx + dx * 3} {8 + dy * 3} L{cx + dx * 7} {8 + dy * 7}", stroke=INK, sw=2.2))
        s.add(path(f"M{cx + dx * 3} {8 + dy * 3} L{cx + dx * 7} {8 + dy * 7}", stroke="#ffffff", sw=1.0))
    s.add(circle(cx, 8, 0.9, fill="#ff4f8f"))
    # 5 boss (couronne)
    cx = 88
    s.add(path(f"M{cx - 6} 12 L{cx - 6.5} 5 L{cx - 3} 8 L{cx} 3.5 L{cx + 3} 8 L{cx + 6.5} 5 L{cx + 6} 12 Z", fill=s.lin(0, 3, 0, 12, [(0, GOLD[0]), (1, GOLD[2])]), stroke=INK, sw=0.7))
    s.add(circle(cx, 9.6, 1.1, fill="#e8304a"))
    # 6 coffre
    cx = 104
    s.add(rect(cx - 6, 7, 12, 7, 1, fill="#b8301c", stroke=INK, sw=0.7), path(rrect_d(cx - 6.2, 3, 12.4, 5, (3, 3, 0, 0)), fill="#ff7a5a", stroke=INK, sw=0.7))
    s.add(rect(cx - 1.5, 6, 3, 3.5, 0.6, fill=GOLD[1], stroke=INK, sw=0.4))
    # 7 cloche
    cx = 120
    s.add(path(f"M{cx - 6.5} 12 Q{cx - 6.5} 4 {cx} 4 Q{cx + 6.5} 4 {cx + 6.5} 12 Z", fill=s.lin(cx - 6, 0, cx + 6, 0, [(0, "#9aa3b0"), (0.4, "#ffffff"), (1, "#7b8594")]), stroke=INK, sw=0.7))
    s.add(rect(cx - 7.5, 11.6, 15, 2, 1, fill="#dfe5ec", stroke=INK, sw=0.6), circle(cx, 3.5, 1.2, fill="#dfe5ec", stroke=INK, sw=0.5))
    # 8 épicerie (sac à pièces)
    cx = 136
    s.add(path(f"M{cx - 3} 4.5 Q{cx - 7} 9 {cx - 5} 13 Q{cx} 15 {cx + 5} 13 Q{cx + 7} 9 {cx + 3} 4.5 Z", fill=s.lin(0, 4, 0, 14, [(0, "#e8c890"), (1, "#a8804a")]), stroke=INK, sw=0.7))
    s.add(path(f"M{cx - 3.4} 4.4 Q{cx} 2 {cx + 3.4} 4.4", stroke=INK, sw=1.2), circle(cx, 9.6, 2.2, fill=GOLD[1], stroke=INK, sw=0.5))
    # 9 trappe
    cx = 152
    s.add(rect(cx - 6, 3, 12, 10, 1.5, fill="#140a10", stroke=INK, sw=0.7))
    for k in range(3):
        s.add(path(f"M{cx - 4} {5.5 + k * 3} H{cx + 4}", stroke="#c18a52", sw=1.1))
    # 10 réceptacle de cœur
    s.add(path(heart_d(168, 8.6), fill=s.rad(166, 5, 8, [(0, "#ffe0f0"), (0.5, "#ff6a9a"), (1, "#b01a50")]), stroke=INK, sw=0.8))
    s.add(path(f"M168 5.4 V10.6 M165.4 8 H170.6", stroke="#ffffff", sw=1.4))
    # 11 panier
    cx = 184
    s.add(path(f"M{cx - 6.5} 7 L{cx - 5} 14 H{cx + 5} L{cx + 6.5} 7 Z", fill=s.lin(0, 7, 0, 14, [(0, "#e8b47a"), (1, "#a8723e")]), stroke=INK, sw=0.7))
    s.add(path(f"M{cx - 4.5} 7 Q{cx} 0.5 {cx + 4.5} 7", stroke=INK, sw=1.2))
    for k in range(3):
        s.add(path(f"M{cx - 4 + k * 4} 8 V13", stroke="#7a4a24", sw=0.5))
    # 12 flamme
    cx = 200
    s.add(path(f"M{cx} 2.5 Q{cx + 6} 8 {cx + 4} 12 Q{cx + 2} 15 {cx} 14.5 Q{cx - 2} 15 {cx - 4} 12 Q{cx - 6} 8 {cx} 2.5 Z", fill=s.lin(0, 2, 0, 15, [(0, "#ffd23f"), (1, "#e2302a")]), stroke=INK, sw=0.7))
    s.add(path(f"M{cx} 8 Q{cx + 2.5} 11 {cx} 13.5 Q{cx - 2.5} 11 {cx} 8 Z", fill="#fff6b0"))
    # 13 glissade
    cx = 216
    s.add(circle(cx + 1, 8, 4.4, fill="#ffffff", stroke=INK, sw=0.7))
    for k in range(3):
        s.add(path(f"M{cx - 4} {5 + k * 3} h-3", stroke="#ffffff", sw=1.4))
        s.add(path(f"M{cx - 4} {5 + k * 3} h-3", stroke=INK, sw=0.4))
    # 14 crâne
    cx = 232
    s.add(path(f"M{cx - 5} 8 Q{cx - 5} 2.5 {cx} 2.5 Q{cx + 5} 2.5 {cx + 5} 8 Q{cx + 5} 10 {cx + 3} 10.5 V13 H{cx - 3} V10.5 Q{cx - 5} 10 {cx - 5} 8 Z", fill="#fffaf0", stroke=INK, sw=0.7))
    s.add(circle(cx - 2, 7.5, 1.4, fill=INK), circle(cx + 2, 7.5, 1.4, fill=INK))
    # 15 étoile
    s.add(path(star_d(248, 8.4, 6, 2.6), fill=s.lin(0, 2, 0, 14, [(0, GOLD[0]), (1, GOLD[2])]), stroke=INK, sw=0.7))
    s.save("ui")


# ------------------------------------------------------------------ bonus
BONUS_ICONS = [
    "cayenne", "coffee", "clogs", "yeast", "double", "puff", "bouncy", "espelette", "frosting", "magnet",
    "apron", "broth", "oil", "popcorn", "eye", "slowcook", "tip", "timer", "lastcall", "salt",
]


def bonus_sheet() -> None:
    s = Svg(16 * len(BONUS_ICONS), 16)
    for i, name in enumerate(BONUS_ICONS):
        o = i * 16
        cx, cy = o + 8, 8
        st = len(s.parts)
        if name in ("cayenne", "espelette"):
            col = "#e2302a" if name == "cayenne" else "#ff7a2a"
            s.add(path(f"M{cx - 4} {cy - 4} Q{cx + 6} {cy - 4} {cx + 3} {cy + 6} Q{cx + 2} {cy - 1} {cx - 4} {cy - 4} Z", fill=vol(s, cx, cy, 5, col), stroke=INK, sw=0.6))
            s.add(path(f"M{cx - 4} {cy - 4} q-1.5 -1 -1 -3", stroke="#3d7a2a", sw=1.2))
            if name == "espelette":
                s.add(path(f"M{cx + 2} {cy - 7} q2 2 0 4 q-1.5 -2 0 -4 Z", fill="#ffd23f", stroke=INK, sw=0.4))
        elif name == "coffee":
            s.add(path(f"M{cx - 5} {cy - 2} H{cx + 3} V{cy + 3} Q{cx + 3} {cy + 6} {cx} {cy + 6} H{cx - 2} Q{cx - 5} {cy + 6} {cx - 5} {cy + 3} Z", fill="#ffffff", stroke=INK, sw=0.6))
            s.add(path(f"M{cx + 3} {cy} q3 1 0 3", stroke=INK, sw=0.8))
            s.add(ellipse(cx - 1, cy - 1.6, 3.6, 0.9, fill="#6a3c1c"))
            s.add(path(f"M{cx - 2} {cy - 4} q1 -2 0 -3.5 M{cx + 0.5} {cy - 4} q1 -2 0 -3.5", stroke="#9aa3b0", sw=0.7))
        elif name == "clogs":
            s.add(path(f"M{cx - 6} {cy + 4} Q{cx - 6} {cy - 2} {cx - 1} {cy - 2} Q{cx + 6} {cy - 2} {cx + 6} {cy + 3} Q{cx + 6} {cy + 5} {cx + 3} {cy + 5} H{cx - 5} Z",
                       fill=vol(s, cx, cy, 6, "#2fb5a8"), stroke=INK, sw=0.6))
            s.add(path(f"M{cx - 7} {cy - 1} h-1 M{cx - 7} {cy + 2} h-2", stroke=INK, sw=0.7))
        elif name == "yeast":
            s.add(path(smooth([(cx - 6, cy + 4), (cx - 5, cy - 2), (cx, cy - 5), (cx + 5, cy - 2), (cx + 6, cy + 4)], False) + " Z", fill=vol(s, cx, cy, 6, "#f0dcc0"), stroke=INK, sw=0.6))
            s.add(path(f"M{cx - 3} {cy - 1} l2 2 l2 -2 l2 2", stroke="#c4a070", sw=0.6))
        elif name == "double":
            for dx in (-2.5, 2.5):
                s.add(circle(cx + dx, cy + 1, 3.2, fill=vol(s, cx + dx, cy + 1, 3, "#ff4f8f"), stroke=INK, sw=0.6))
            s.add(path(f"M{cx - 4} {cy - 5} l4 2 l4 -2", stroke=INK, sw=0.7))
        elif name == "puff":
            for k in range(3):
                s.add(rect(cx - 6 + k * 0.5, cy + 2 - k * 3, 12 - k, 2.6, 1.2, fill=vlin(s, cy - 6, cy + 5, "#ffe0a0", "#d9a050"), stroke=INK, sw=0.5))
            s.add(path(f"M{cx - 7} {cy} H{cx + 7}", stroke="#e2302a", sw=1.0))
            s.add(path(f"M{cx + 5} {cy - 2} l2 2 l-2 2", stroke="#e2302a", sw=1.0))
        elif name == "bouncy":
            s.add(circle(cx + 2, cy - 2, 3.2, fill=vol(s, cx + 2, cy - 2, 3, "#e2463c"), stroke=INK, sw=0.6))
            s.add(path(f"M{cx - 6} {cy - 5} L{cx - 2} {cy + 5} L{cx + 2} {cy + 1}", stroke=INK, sw=0.8, op=0.7))
            s.add(path(f"M{cx - 7} {cy + 6} H{cx + 7}", stroke=INK, sw=1.0))
        elif name == "frosting":
            s.add(path(star_d(cx, cy, 6, 2.2, 6), fill=s.lin(0, 2, 0, 14, [(0, "#ffffff"), (1, "#7fd0ff")]), stroke=INK, sw=0.6))
        elif name == "magnet":
            s.add(path(f"M{cx - 5} {cy - 5} V{cy + 1} Q{cx - 5} {cy + 6} {cx} {cy + 6} Q{cx + 5} {cy + 6} {cx + 5} {cy + 1} V{cy - 5} H{cx + 2} V{cy + 1} Q{cx + 2} {cy + 3} {cx} {cy + 3} Q{cx - 2} {cy + 3} {cx - 2} {cy + 1} V{cy - 5} Z",
                       fill="#e2302a", stroke=INK, sw=0.6))
            s.add(rect(cx - 5, cy - 5, 3, 2.4, 0, fill="#dfe5ec", stroke=INK, sw=0.4), rect(cx + 2, cy - 5, 3, 2.4, 0, fill="#dfe5ec", stroke=INK, sw=0.4))
        elif name == "apron":
            s.add(path(f"M{cx - 3} {cy - 6} H{cx + 3} V{cy - 3} L{cx + 5} {cy - 2} V{cy + 6} H{cx - 5} V{cy - 2} L{cx - 3} {cy - 3} Z", fill=vlin(s, cy - 6, cy + 6, TEAL[0], TEAL[1]), stroke=INK, sw=0.6))
            s.add(path(f"M{cx} {cy + 1} c-2.5 -2 -2.5 -3.5 0 -2.2 c2.5 -1.3 2.5 0.2 0 2.2 Z", fill="#e8304a"))
        elif name == "broth":
            s.add(path(f"M{cx - 6} {cy - 1} H{cx + 6} Q{cx + 6} {cy + 6} {cx} {cy + 6} Q{cx - 6} {cy + 6} {cx - 6} {cy - 1} Z", fill=vlin(s, cy, cy + 6, "#f4f4f4", "#b9c3cf"), stroke=INK, sw=0.6))
            s.add(ellipse(cx, cy - 1, 6, 1.6, fill="#ffb03c", stroke=INK, sw=0.5))
            s.add(path(f"M{cx - 2} {cy - 3.5} q1.5 -2 0 -4 M{cx + 2} {cy - 3.5} q1.5 -2 0 -4", stroke="#ffffff", sw=0.8, op=0.8))
        elif name == "oil":
            s.add(path(f"M{cx - 1.5} {cy - 6} H{cx + 1.5} V{cy - 3} Q{cx + 5} {cy - 1} {cx + 4} {cy + 5} H{cx - 4} Q{cx - 5} {cy - 1} {cx - 1.5} {cy - 3} Z",
                       fill=s.lin(cx - 4, 0, cx + 4, 0, [(0, "#d9a020"), (0.5, "#ffe27a"), (1, "#b08010")]), stroke=INK, sw=0.6))
        elif name == "popcorn":
            for px, py in ((cx - 3, cy - 2), (cx + 2, cy - 3), (cx, cy + 1), (cx - 3.5, cy + 3), (cx + 3.5, cy + 2.5)):
                s.add(blob([(px - 0.8, py, 1.5), (px + 0.8, py - 0.4, 1.5), (px, py + 0.9, 1.4)], "#fff6d8", 0.45))
        elif name == "eye":
            s.add(path(f"M{cx - 7} {cy} Q{cx} {cy - 6.5} {cx + 7} {cy} Q{cx} {cy + 6.5} {cx - 7} {cy} Z", fill="#ffffff", stroke=INK, sw=0.6))
            s.add(circle(cx, cy, 2.8, fill="#2fb5a8", stroke=INK, sw=0.5), circle(cx, cy, 1.3, fill=INK), circle(cx + 0.8, cy - 0.8, 0.5, fill="#ffffff"))
        elif name == "slowcook":
            s.add(path(f"M{cx - 6} {cy + 2} L{cx + 2} {cy - 6} L{cx + 6} {cy - 2} L{cx - 2} {cy + 6} Z", fill=s.lin(cx - 6, cy + 6, cx + 6, cy - 6, [(0, "#5e6876"), (1, "#ffffff")]), stroke=INK, sw=0.6))
            s.add(path(f"M{cx - 6} {cy + 2} l-1.5 1.5 l3 3 l1.5 -1.5", fill="#6a3c1c", stroke=INK, sw=0.5))
        elif name == "tip":
            for k in range(3):
                s.add(ellipse(cx, cy + 4 - k * 2.6, 5, 1.8, fill=s.lin(cx - 5, 0, cx + 5, 0, [(0, GOLD[0]), (1, GOLD[2])]), stroke=INK, sw=0.5))
        elif name == "timer":
            s.add(circle(cx, cy + 1, 5.6, fill=vol(s, cx, cy + 1, 5.6, "#ff8a5a"), stroke=INK, sw=0.6))
            s.add(circle(cx, cy + 1, 3.8, fill="#ffffff", stroke=INK, sw=0.4))
            s.add(path(f"M{cx} {cy + 1} V{cy - 1.6} M{cx} {cy + 1} L{cx + 2} {cy + 2}", stroke=INK, sw=0.6))
            s.add(rect(cx - 1.2, cy - 6.6, 2.4, 1.6, 0.4, fill="#5e6876", stroke=INK, sw=0.4))
        elif name == "lastcall":
            s.add(path(f"M{cx} {cy + 6} C{cx - 7} {cy + 1} {cx - 6} {cy - 6} {cx} {cy - 2.4} C{cx + 6} {cy - 6} {cx + 7} {cy + 1} {cx} {cy + 6} Z", fill="#3b2430", stroke=INK, sw=0.6))
            s.add(path(f"M{cx + 1} {cy - 3} L{cx - 2} {cy + 1} H{cx + 1} L{cx - 1} {cy + 5}", stroke="#ffd23f", sw=1.1))
        elif name == "salt":
            s.add(path(f"M{cx - 4} {cy - 2} Q{cx - 4} {cy - 6} {cx} {cy - 6} Q{cx + 4} {cy - 6} {cx + 4} {cy - 2} V{cy + 5} Q{cx} {cy + 7} {cx - 4} {cy + 5} Z",
                       fill=s.lin(cx - 4, 0, cx + 4, 0, [(0, "#dfe5ec"), (0.5, "#ffffff"), (1, "#9aa3b0")]), stroke=INK, sw=0.6))
            for px, py in ((cx - 1.5, cy - 4.4), (cx + 1.5, cy - 4.4), (cx, cy - 3.4)):
                s.add(circle(px, py, 0.5, fill=INK))
            s.add(path(f"M{cx - 4} {cy + 1} H{cx + 4}", stroke="#e8304a", sw=0.9))
        framed(s, st, o, 0, 16, 16)
    s.save("bonus")


# ------------------------------------------------------------------ la brigade (hub)
HUB_W, HUB_H = 48, 48
HUB_BASE = 44


def hub_sheet() -> None:
    """Objets du hub, cases de 48×48, le pied au sol à y = 44.
    0 frigo · 1 frigo ouvert (lumineux) · 2 pupitre de recettes · 3 râtelier d'armes
    4 mannequin (sac de patates) · 5 mannequin touché · 6 monte-charge · 7 tableau de service"""
    s = Svg(HUB_W * 8, HUB_H)
    B = HUB_BASE

    def shadow(o, w=30):
        s.add(ellipse(o + 24, B, w / 2, 3.2, fill="#1a0f18", op=0.3))

    def fridge(o, open_):
        st = len(s.parts)
        shadow(o, 28)
        s.add(rect(o + 11, 8, 26, 36, 3.5, fill=s.lin(o + 11, 0, o + 37, 0, [(0, "#ffffff"), (0.55, "#dfe8f0"), (1, "#9fb0c2")]), stroke=INK, sw=0.9))
        s.add(path(f"M{o + 11.5} 21 H{o + 36.5}", stroke="#7b8594", sw=0.8))
        s.add(rect(o + 31, 11, 2.4, 7, 1, fill="#7b8594", stroke=INK, sw=0.4))
        s.add(rect(o + 31, 24, 2.4, 10, 1, fill="#7b8594", stroke=INK, sw=0.4))
        s.add(rect(o + 15, 27, 10, 7, 1.2, fill="#ffd23f", stroke=INK, sw=0.5))   # étiquette
        s.add(path(f"M{o + 17} 30.5 l2 2 l4 -4", stroke=INK, sw=0.8))
        s.add(circle(o + 17, 13, 1.6, fill="#e2463c", stroke=INK, sw=0.4))        # magnet
        s.add(circle(o + 22, 15, 1.4, fill="#5aa83e", stroke=INK, sw=0.4))
        s.add(gloss(o + 16, 12, 2, 6, 0.5, 0))
        if open_:
            s.add(rect(o + 11, 8, 26, 36, 3.5, fill="none", stroke="#8eeadf", sw=1.4, op=0.9))
            s.add(circle(o + 24, 6, 3.4, fill=s.rad(o + 24, 6, 4, [(0, "#ffffff"), (0.5, "#8eeadf"), (1, "#2fb5a8", 0)])))
            s.add(path(star_d(o + 24, 6, 2.6, 1.0, 4), fill="#ffffff"))
        else:
            s.add(path(star_d(o + 24, 4.5, 2.4, 0.9, 5), fill="#ffd23f", stroke=INK, sw=0.4))
        framed(s, st, o, 0, HUB_W, HUB_H)

    fridge(0, False)
    fridge(HUB_W, True)
    # 2 pupitre de recettes
    o = HUB_W * 2
    st = len(s.parts)
    shadow(o, 22)
    s.add(path(f"M{o + 20} 44 L{o + 21} 26 H{o + 27} L{o + 28} 44 Z", fill=vlin(s, 26, 44, "#b0703f", "#5a3a20"), stroke=INK, sw=0.8))
    s.add(path(f"M{o + 10} 26 L{o + 14} 17 H{o + 34} L{o + 38} 26 Z", fill=vlin(s, 17, 26, "#c88a50", "#7a4a24"), stroke=INK, sw=0.8))
    s.add(path(f"M{o + 14} 24.5 L{o + 16.5} 15 Q{o + 20} 13.6 {o + 24} 15.4 Q{o + 28} 13.6 {o + 31.5} 15 L{o + 34} 24.5 Q{o + 29} 23 {o + 24} 25 Q{o + 19} 23 {o + 14} 24.5 Z",
               fill="#fff6e0", stroke=INK, sw=0.6))
    s.add(path(f"M{o + 24} 15.4 V25", stroke="#c9b08a", sw=0.6))
    for k in range(3):
        s.add(path(f"M{o + 17.5} {17.5 + k * 2.2} h5 M{o + 26} {17.5 + k * 2.2} h5", stroke="#9a7a5a", sw=0.5))
    s.add(path(f"M{o + 29} 14.8 v5 l1 -1 l1 1 v-5", fill="#e2463c", stroke=INK, sw=0.3))
    s.add(path(star_d(o + 24, 9, 2.6, 1.0, 5), fill="#ffd23f", stroke=INK, sw=0.4))
    framed(s, st, o, 0, HUB_W, HUB_H)
    # 3 râtelier d'armes
    o = HUB_W * 3
    st = len(s.parts)
    shadow(o, 36)
    s.add(rect(o + 6, 12, 36, 30, 2, fill=vlin(s, 12, 42, "#a8703f", "#5a3a20"), stroke=INK, sw=0.9))
    s.add(rect(o + 8.5, 14.5, 31, 25, 1.4, fill="#3a2418"))
    for k, col in enumerate(("#ff4f8f", "#2fb5a8", "#ffd23f")):
        y = 18 + k * 7.5
        s.add(rect(o + 10, y, 28, 1.6, 0.6, fill="#7a4a24"))
        s.add(path(rrect_d(o + 13, y - 3.2, 18, 3.4, (1.4, 1.4, 1.4, 1.4)), fill=s.lin(0, y - 3, 0, y, [(0, mix(col, "#ffffff", 0.4)), (1, col)]), stroke=INK, sw=0.45))
        s.add(rect(o + 30, y - 2.6, 4, 2, 0.5, fill="#b9c3cf", stroke=INK, sw=0.35))
    s.add(rect(o + 18, 8, 12, 5, 1.2, fill="#ffd23f", stroke=INK, sw=0.5))
    framed(s, st, o, 0, HUB_W, HUB_H)
    # 4-5 mannequin : sac de patates avec cible
    for i in range(2):
        o = HUB_W * (4 + i)
        st = len(s.parts)
        shadow(o, 20)
        s.add(path(f"M{o + 23} 44 V34 M{o + 25} 44 V34", stroke="#7a4a24", sw=1.4))
        s.add(path(f"M{o + 18} 44 H{o + 30}", stroke="#5a3a20", sw=1.6))
        lean = -2.5 if i else 0
        bag = blob([(o + 24, 26, 9), (o + 22, 20, 7), (o + 26, 20, 7), (o + 24, 31, 8)], s.rad(o + 21, 19, 14, [(0, "#e8cfa0"), (0.6, "#c4a070"), (1, "#7a5a34")]), 0.9) + [
               path(f"M{o + 19} 13 Q{o + 24} 11 {o + 29} 13 L{o + 27} 16 H{o + 21} Z", fill="#a8794a", stroke=INK, sw=0.6),
               circle(o + 24, 25, 5.4, fill="#ffffff", stroke=INK, sw=0.5),
               circle(o + 24, 25, 3.6, fill="#e2463c"),
               circle(o + 24, 25, 1.8, fill="#ffffff"),
               circle(o + 24, 25, 0.8, fill="#e2463c")]
        for k in range(4):
            bag.append(path(f"M{o + 17 + k * 4} {33 + (k % 2)} l1 1.4", stroke="#7a5a34", sw=0.5))
        s.add(g(bag, tr=f"rotate({lean * 4} {o + 24} 40)"))
        if i:
            s.add(path(star_d(o + 33, 14, 3.4, 1.3, 6), fill="#ffd23f", stroke=INK, sw=0.4))
        framed(s, st, o, 0, HUB_W, HUB_H)
    # 6 monte-charge (départ des parties)
    o = HUB_W * 6
    st = len(s.parts)
    s.add(ellipse(o + 24, 33, 21, 11, fill="#1a0f18", op=0.35))
    s.add(ellipse(o + 24, 32, 20, 10.5, fill=s.lin(0, 21, 0, 43, [(0, "#d9e2ea"), (1, "#5e6876")]), stroke=INK, sw=0.9))
    s.add(ellipse(o + 24, 32, 16, 8, fill=s.rad(o + 24, 34, 16, [(0, "#000000"), (0.7, "#1a0f18"), (1, "#3a2a3e")]), stroke=INK, sw=0.6))
    for k in range(-3, 4):
        s.add(path(f"M{o + 24 + k * 4.2} {25.2 + abs(k) * 0.4} V{38.8 - abs(k) * 0.4}", stroke="#ffd23f", sw=0.9, op=0.55))
    for a in range(0, 360, 30):
        x = o + 24 + 18 * math.cos(math.radians(a))
        y = 32 + 9.2 * math.sin(math.radians(a))
        s.add(circle(x, y, 0.8, fill="#ffd23f" if a % 60 == 0 else "#e2463c", stroke=INK, sw=0.3))
    s.add(path(f"M{o + 18} 12 h12 l-6 7 Z", fill="#ffd23f", stroke=INK, sw=0.6))
    framed(s, st, o, 0, HUB_W, HUB_H)
    # 7 tableau de service (statistiques)
    o = HUB_W * 7
    st = len(s.parts)
    shadow(o, 26)
    s.add(path(f"M{o + 14} 44 L{o + 17} 30 M{o + 34} 44 L{o + 31} 30", stroke="#5a3a20", sw=1.6))
    s.add(rect(o + 9, 8, 30, 24, 2, fill="#2a2a32", stroke="#a8703f", sw=2.2))
    s.add(rect(o + 9, 8, 30, 24, 2, fill="none", stroke=INK, sw=0.6))
    for k in range(4):
        s.add(path(f"M{o + 13} {13 + k * 4.5} h{14 + (k * 5) % 9}", stroke="#ffffff", sw=0.8, op=0.8))
    s.add(path(star_d(o + 33, 13.5, 2.4, 1.0, 5), fill="#ffd23f"))
    framed(s, st, o, 0, HUB_W, HUB_H)
    s.save("hub")


def main() -> None:
    os.makedirs(ga.OUT, exist_ok=True)
    print("Génération de l'art vue de dessus :")
    chef_sheet()
    weapons_sheet()
    bullets_sheet()
    enemies_sheet()
    bosses_sheet()
    for theme in THEMES:  # brigade : décor du hub
        floor_tex(theme)
        wall_tex(theme)
        cap_tex(theme)
    props_sheet()
    pickups_sheet()
    ui_sheet()
    bonus_sheet()
    hub_sheet()


if __name__ == "__main__":
    main()
