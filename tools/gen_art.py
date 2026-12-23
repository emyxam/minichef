#!/usr/bin/env python3
"""Art vectoriel HD de miniChef.

Chaque image est écrite en SVG puis rastérisée par Godot à l'import.
Les coordonnées sont en pixels du monde (1 case = 16) ; la taille rastérisée
est SCALE fois plus grande et les sprites sont affichés à 1/SCALE
(voir scripts/art.gd). Résultat : des formes lisses, nettes en 720p comme en 1080p.

Usage : python tools/gen_art.py
"""
from __future__ import annotations

import math
import os
import random

SCALE = 4
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "sprites")

INK = "#3b2430"   # contour : prune très sombre, plus doux que le noir
OL = 0.75         # épaisseur de contour (px du monde)


# ------------------------------------------------------------------ outils
def f(v: float) -> str:
    s = f"{v:.2f}".rstrip("0").rstrip(".")
    return "0" if s in ("-0", "") else s


def rgb(c: str) -> tuple[int, int, int]:
    c = c.lstrip("#")
    return int(c[0:2], 16), int(c[2:4], 16), int(c[4:6], 16)


def mix(a: str, b: str, t: float) -> str:
    ra, rb = rgb(a), rgb(b)
    return "#%02x%02x%02x" % tuple(round(x + (y - x) * t) for x, y in zip(ra, rb))


def style(fill="none", stroke=None, sw=None, op=None, cap="round", join="round") -> str:
    s = f' fill="{fill}"'
    if stroke:
        s += (f' stroke="{stroke}" stroke-width="{f(OL if sw is None else sw)}"'
              f' stroke-linecap="{cap}" stroke-linejoin="{join}"')
    if op is not None:
        s += f' opacity="{f(op)}"'
    return s


def rect(x, y, w, h, rx=0.0, **k) -> str:
    r = f' rx="{f(rx)}" ry="{f(rx)}"' if rx else ""
    return f'<rect x="{f(x)}" y="{f(y)}" width="{f(w)}" height="{f(h)}"{r}{style(**k)}/>'


def circle(cx, cy, r, **k) -> str:
    return f'<circle cx="{f(cx)}" cy="{f(cy)}" r="{f(r)}"{style(**k)}/>'


def ellipse(cx, cy, rx, ry, **k) -> str:
    return f'<ellipse cx="{f(cx)}" cy="{f(cy)}" rx="{f(rx)}" ry="{f(ry)}"{style(**k)}/>'


def path(d, **k) -> str:
    return f'<path d="{d}"{style(**k)}/>'


def g(items, tr: str | None = None, op: float | None = None, clip: str | None = None) -> str:
    a = ""
    if tr:
        a += f' transform="{tr}"'
    if op is not None:
        a += f' opacity="{f(op)}"'
    if clip:
        a += f' clip-path="url(#{clip})"'
    return f"<g{a}>" + "".join(items) + "</g>"


def poly(pts, close=False) -> str:
    d = "M" + " L".join(f"{f(x)} {f(y)}" for x, y in pts)
    return d + (" Z" if close else "")


def smooth(pts, close=False) -> str:
    """Courbe de Catmull-Rom passant par tous les points."""
    n = len(pts)
    if n < 3:
        return poly(pts, close)
    d = f"M{f(pts[0][0])} {f(pts[0][1])}"
    count = n if close else n - 1
    for i in range(count):
        p0 = pts[(i - 1) % n] if close or i > 0 else pts[0]
        p1 = pts[i]
        p2 = pts[(i + 1) % n]
        p3 = pts[(i + 2) % n] if close or i + 2 < n else pts[-1]
        c1 = (p1[0] + (p2[0] - p0[0]) / 6, p1[1] + (p2[1] - p0[1]) / 6)
        c2 = (p2[0] - (p3[0] - p1[0]) / 6, p2[1] - (p3[1] - p1[1]) / 6)
        d += f" C{f(c1[0])} {f(c1[1])} {f(c2[0])} {f(c2[1])} {f(p2[0])} {f(p2[1])}"
    return d + (" Z" if close else "")


def rrect_d(x, y, w, h, r) -> str:
    """Rectangle aux coins arrondis indépendamment (hg, hd, bd, bg)."""
    tl, tr, br, bl = r
    d = f"M{f(x + tl)} {f(y)} H{f(x + w - tr)}"
    if tr:
        d += f" A{f(tr)} {f(tr)} 0 0 1 {f(x + w)} {f(y + tr)}"
    d += f" V{f(y + h - br)}"
    if br:
        d += f" A{f(br)} {f(br)} 0 0 1 {f(x + w - br)} {f(y + h)}"
    d += f" H{f(x + bl)}"
    if bl:
        d += f" A{f(bl)} {f(bl)} 0 0 1 {f(x)} {f(y + h - bl)}"
    d += f" V{f(y + tl)}"
    if tl:
        d += f" A{f(tl)} {f(tl)} 0 0 1 {f(x + tl)} {f(y)}"
    return d + " Z"


def star_d(cx, cy, r_out, r_in, n=5, rot=-90.0) -> str:
    pts = []
    for i in range(n * 2):
        r = r_out if i % 2 == 0 else r_in
        a = math.radians(rot + i * 180.0 / n)
        pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    return poly(pts, True)


def limb(pts, w, color, ol=OL) -> list[str]:
    """Membre arrondi avec contour : trait sombre large puis trait coloré."""
    d = smooth(pts) if len(pts) > 2 else poly(pts)
    return [path(d, stroke=INK, sw=w + ol * 2), path(d, stroke=color, sw=w)]


def blob(circles, fill, ol=OL) -> list[str]:
    """Union de cercles avec un contour unique (silhouette)."""
    out = [circle(x, y, r + ol, fill=INK) for x, y, r in circles]
    out += [circle(x, y, r, fill=fill) for x, y, r in circles]
    return out


def clip_frame(s: "Svg", start: int, x: float, y: float, w: float, h: float) -> None:
    """Découpe ce qui a été dessiné depuis `start` au cadre de l'image : rien ne
    doit déborder sur l'image voisine de la planche."""
    cid = s.clip(rrect_d(x, y, w, h, (0, 0, 0, 0)))
    s.parts[start:] = [g(s.parts[start:], clip=cid)]


class Svg:
    def __init__(self, w: float, h: float):
        self.w, self.h = w, h
        self.defs: list[str] = []
        self.parts: list[str] = []
        self._n = 0

    def _id(self) -> str:
        self._n += 1
        return f"d{self._n}"

    @staticmethod
    def _stops(stops) -> str:
        out = ""
        for s in stops:
            o, c = s[0], s[1]
            a = s[2] if len(s) > 2 else 1.0
            out += f'<stop offset="{f(o)}" stop-color="{c}" stop-opacity="{f(a)}"/>'
        return out

    def lin(self, x1, y1, x2, y2, stops) -> str:
        i = self._id()
        self.defs.append(
            f'<linearGradient id="{i}" gradientUnits="userSpaceOnUse" x1="{f(x1)}" y1="{f(y1)}"'
            f' x2="{f(x2)}" y2="{f(y2)}">{self._stops(stops)}</linearGradient>')
        return f"url(#{i})"

    def rad(self, cx, cy, r, stops) -> str:
        i = self._id()
        self.defs.append(
            f'<radialGradient id="{i}" gradientUnits="userSpaceOnUse" cx="{f(cx)}" cy="{f(cy)}"'
            f' r="{f(r)}">{self._stops(stops)}</radialGradient>')
        return f"url(#{i})"

    def clip(self, d: str) -> str:
        i = self._id()
        self.defs.append(f'<clipPath id="{i}"><path d="{d}"/></clipPath>')
        return i

    def add(self, *items) -> None:
        for it in items:
            if isinstance(it, (list, tuple)):
                self.parts.extend(it)
            else:
                self.parts.append(it)

    def save(self, name: str, scale: int = SCALE) -> None:
        w, h = round(self.w * scale), round(self.h * scale)
        svg = (f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}"'
               f' viewBox="0 0 {f(self.w)} {f(self.h)}">'
               f'<defs>{"".join(self.defs)}</defs>{"".join(self.parts)}</svg>')
        with open(os.path.join(OUT, name + ".svg"), "w", encoding="utf-8") as fh:
            fh.write(svg)
        print(f"  {name}.svg  {w}x{h}")


# ------------------------------------------------------------------ palette
CREAM = "#fffaf0"
CREAM_D = "#e4d8c4"
SKIN = "#f8cba6"
SKIN_D = "#e3a07d"
BLUSH = "#f2928a"
HAIR = "#7a4a2f"
PANTS = "#4a5470"
SHOE = "#3d2f38"
TEAL = ("#7be3d6", "#2fb5a8", "#1d7f7b")
GREY = ("#d3d8e0", "#9aa2b1", "#6b7383")


# ------------------------------------------------------------------ chef
def _dir(a: float, length: float) -> tuple[float, float]:
    r = math.radians(a)
    return math.sin(r) * length, math.cos(r) * length


def _chain(start, angles, lengths):
    pts = [start]
    x, y = start
    for a, ln in zip(angles, lengths):
        dx, dy = _dir(a, ln)
        x, y = x + dx, y + dy
        pts.append((x, y))
    return pts


def chef_frame(s: Svg, ox: float, oy: float, p: dict, scarf: tuple) -> None:
    bob = p.get("bob", 0.0)
    lean = p.get("lean", 0.0)
    hip = (ox + 16, oy + 24.6 + bob)
    rot = f"rotate({f(lean)} {f(hip[0])} {f(hip[1])})"

    def leg(angles, color):
        pts = _chain(hip, angles, (3.05, 3.05))
        foot = pts[-1]
        shoe_rot = angles[1] * 0.4
        return limb(pts, 2.5, color) + [
            g([ellipse(foot[0] + 0.8, foot[1] + 0.05, 1.95, 1.05, fill=SHOE, stroke=INK)],
              tr=f"rotate({f(shoe_rot)} {f(foot[0])} {f(foot[1])})")]

    def arm(shoulder, angles, color):
        pts = _chain((ox + shoulder[0], oy + shoulder[1] + bob), angles, (2.7, 2.6))
        hand = pts[-1]
        return limb(pts, 2.3, color) + [circle(hand[0], hand[1], 1.05, fill=SKIN, stroke=INK, sw=0.6)]

    # Bras arrière
    s.add(g(arm((15.0, 20.4), p["arms"][0], CREAM_D), tr=rot))
    # Jambes (non inclinées : les pieds restent au sol)
    s.add(leg(p["legs"][0], mix(PANTS, "#000000", 0.25)))
    s.add(leg(p["legs"][1], PANTS))

    up: list[str] = []
    X, Y = ox, oy + bob
    # Queue du foulard, derrière le corps
    a = math.radians(p.get("scarf", -20.0))
    length = p.get("scarf_len", 6.0)
    wave = p.get("wave", 0.5)
    phase = p.get("phase", 0.0)
    center = []
    for i in range(6):
        t = i / 5
        cx = X + 14.0 - length * t * math.cos(a)
        cy = Y + 19.2 - length * t * math.sin(a) + wave * math.sin(t * math.pi * 1.6 + phase) * t
        center.append((cx, cy, 1.15 - 0.45 * t))
    left = [(x - math.sin(a) * w, y - math.cos(a) * w) for x, y, w in center]
    right = [(x + math.sin(a) * w, y + math.cos(a) * w) for x, y, w in center]
    tip = center[-1]
    notch = (tip[0] + math.cos(a) * 0.9, tip[1] + math.sin(a) * 0.9)
    up.append(path(smooth(left) + " L" + f"{f(notch[0])} {f(notch[1])} L" +
                   smooth(right[::-1])[1:] + " Z",
                   fill=s.lin(X + 14, 0, X + 14 - length, 0, [(0, scarf[1]), (1, scarf[2])]),
                   stroke=INK, sw=0.65))

    # Torse : veste blanche croisée
    up.append(rect(X + 12.4, Y + 18.3, 7.6, 7.9, 3.0,
                   fill=s.lin(0, Y + 18.3, 0, Y + 26.2, [(0, "#ffffff"), (1, CREAM_D)]), stroke=INK))
    up.append(path(f"M{f(X + 12.9)} {f(Y + 24.4)} H{f(X + 19.5)}", stroke=mix(CREAM_D, INK, 0.25), sw=0.45))
    for bx in (16.4, 18.3):
        for by in (20.9, 22.9):
            up.append(circle(X + bx, Y + by, 0.42, fill="#c7b394"))

    # Tête
    hx, hy = X + 17.0, Y + 14.4
    up.append(circle(hx, hy, 4.5, fill=s.rad(hx + 1.2, hy - 1.4, 5.5, [(0, "#ffe0c4"), (0.6, SKIN), (1, SKIN_D)]),
                     stroke=INK))
    up.append(path(smooth([(X + 12.6, Y + 15.6), (X + 12.5, Y + 12.4), (X + 14.6, Y + 10.6), (X + 18.8, Y + 10.5),
                           (X + 21.2, Y + 12.2), (X + 18.2, Y + 12.4), (X + 16.0, Y + 13.4), (X + 14.9, Y + 15.9)], True),
                   fill=HAIR, stroke=INK, sw=0.6))
    up.append(circle(X + 14.5, Y + 15.3, 1.05, fill=SKIN, stroke=INK, sw=0.55))
    up.append(circle(X + 21.35, Y + 15.4, 0.85, fill=SKIN, stroke=INK, sw=0.55))
    for ex in (17.8, 20.1):
        if p.get("blink"):
            up.append(path(f"M{f(X + ex - 0.6)} {f(Y + 14.6)} Q{f(X + ex)} {f(Y + 15.2)} {f(X + ex + 0.6)} {f(Y + 14.6)}",
                           stroke=INK, sw=0.5))
        elif p.get("squint"):
            up.append(path(f"M{f(X + ex - 0.65)} {f(Y + 14.1)} L{f(X + ex + 0.6)} {f(Y + 14.6)}", stroke=INK, sw=0.6))
            up.append(ellipse(X + ex, Y + 15.0, 0.55, 0.55, fill=INK))
        else:
            up.append(ellipse(X + ex, Y + 14.5, 0.62, 0.95, fill=INK))
            up.append(circle(X + ex + 0.22, Y + 14.1, 0.25, fill="#ffffff"))
    up.append(ellipse(X + 18.4, Y + 16.6, 0.95, 0.55, fill=BLUSH, op=0.65))
    up.append(ellipse(X + 21.0, Y + 16.5, 0.6, 0.5, fill=BLUSH, op=0.65))
    mouth = p.get("mouth", "smile")
    if mouth == "o":
        up.append(ellipse(X + 19.9, Y + 17.4, 0.6, 0.7, fill="#7c3343", stroke=INK, sw=0.4))
    elif mouth == "grit":
        up.append(path(f"M{f(X + 18.9)} {f(Y + 17.4)} H{f(X + 20.7)}", stroke=INK, sw=0.55))
    else:
        up.append(path(f"M{f(X + 18.9)} {f(Y + 17.0)} Q{f(X + 19.8)} {f(Y + 17.9)} {f(X + 20.7)} {f(Y + 16.9)}",
                       stroke=INK, sw=0.5))

    # Foulard (nœud au cou)
    up.append(ellipse(X + 16.6, Y + 18.9, 3.4, 1.15,
                      fill=s.lin(0, Y + 17.8, 0, Y + 20, [(0, scarf[0]), (1, scarf[1])]), stroke=INK, sw=0.65))

    # Toque
    puff = [(X + 14.4, Y + 7.9, 2.5), (X + 17.1, Y + 6.5, 3.0), (X + 19.9, Y + 7.9, 2.5), (X + 17.2, Y + 8.6, 2.8)]
    up += blob(puff, s.lin(0, Y + 3.5, 0, Y + 11, [(0, "#ffffff"), (1, "#e9e2d6")]))
    up.append(path(f"M{f(X + 15.6)} {f(Y + 6.4)} Q{f(X + 16.0)} {f(Y + 8.4)} {f(X + 15.5)} {f(Y + 9.9)}",
                   stroke=CREAM_D, sw=0.45))
    up.append(path(f"M{f(X + 18.7)} {f(Y + 6.5)} Q{f(X + 18.4)} {f(Y + 8.4)} {f(X + 18.9)} {f(Y + 9.9)}",
                   stroke=CREAM_D, sw=0.45))
    up.append(rect(X + 12.9, Y + 9.5, 8.4, 2.6, 1.0,
                   fill=s.lin(0, Y + 9.5, 0, Y + 12.1, [(0, "#ffffff"), (1, CREAM_D)]), stroke=INK))
    s.add(g(up, tr=rot))

    # Bras avant
    s.add(g(arm((17.4, 20.7), p["arms"][1], CREAM), tr=rot))


def chef_poses() -> list[dict]:
    idle = dict(legs=[(-7, -3), (8, 4)], arms=[(-12, 8), (14, 26)], scarf=-22, lean=1)
    poses = [
        idle,
        dict(idle, bob=0.4, arms=[(-15, 12), (17, 32)], scarf=-26),
        dict(idle, blink=True),
    ]
    for i in range(6):
        ph = i / 6 * math.tau

        def leg(phi):
            thigh = 36 * math.sin(phi)
            bend = 18 + 50 * max(0.0, math.cos(phi))
            return (thigh, thigh - bend)

        sw = 42 * math.sin(ph)
        poses.append(dict(
            bob=0.55 * math.cos(2 * ph) - 0.2, lean=9,
            legs=[leg(ph + math.pi), leg(ph)],
            arms=[(sw, sw + 75), (-sw, -sw + 75)],
            scarf=4 + 8 * math.sin(2 * ph), wave=0.7, phase=ph, scarf_len=6.4))
    poses.append(dict(bob=-0.3, lean=4, legs=[(12, -45), (55, 0)], arms=[(-80, -120), (80, 120)],
                      scarf=-38, mouth="o", wave=0.4))
    poses.append(dict(lean=0, legs=[(-14, -6), (16, 26)], arms=[(-100, -125), (100, 125)],
                      scarf=38, mouth="o", wave=0.6))
    poses.append(dict(lean=26, bob=-0.6, legs=[(-48, -82), (22, -28)], arms=[(-105, -98), (-88, -80)],
                      scarf=2, scarf_len=7.6, wave=0.3, mouth="grit", squint=True))
    poses.append(dict(lean=-8, legs=[(8, -12), (70, 15)], arms=[(45, 75), (110, 80)],
                      scarf=32, mouth="grit", wave=0.5))
    return poses


def chef_sheet() -> None:
    poses = chef_poses()
    s = Svg(32 * len(poses), 64)
    for row, scarf in enumerate((TEAL, GREY)):
        for i, p in enumerate(poses):
            start = len(s.parts)
            chef_frame(s, i * 32, row * 32, p, scarf)
            # Réduit le chef autour de ses pieds : ~25 px de haut, toque comprise.
            fx, fy = i * 32 + 16, row * 32 + 32
            s.parts[start:] = [g(s.parts[start:], tr=f"translate({fx} {fy}) scale(0.86) translate({-fx} {-fy})")]
    s.save("chef")
    # Grand chef de l'écran titre : les 3 images de repos, rastérisées 3× plus fines.
    t = Svg(96, 32)
    for i, p in enumerate(poses[:3]):
        chef_frame(t, i * 32, 0, p, TEAL)
    t.save("chef_title", SCALE * 3)


# ------------------------------------------------------------------ tuiles
TILE_PAD = 1            # marge (px du monde) autour de chaque tuile, anti-bavure
TILE_STEP = 16 + 2 * TILE_PAD

GROUND = {
    "wood": dict(top="#f7d6a2", hi="#fff3d6", body=("#e3a968", "#cf8e4d", "#b8773c"), line="#9a5f2b"),
    "metal": dict(top="#eef2f6", hi="#ffffff", body=("#c6cfd8", "#aab5c1", "#8f9baa"), line="#6f7b8b"),
}


def tile_origin(c: int, r: int) -> tuple[float, float]:
    return TILE_PAD + c * TILE_STEP, TILE_PAD + r * TILE_STEP


def ground_tile(s: Svg, ox: float, oy: float, mask: int, deep: bool, kind: str) -> None:
    th = GROUND[kind]
    up, right, down, left = (mask & 1, mask & 2, mask & 4, mask & 8)
    x0 = ox - 1.2 if left else ox + 0.5
    x1 = ox + 17.2 if right else ox + 15.5
    y0 = oy - 1.2 if up else oy + 0.5
    y1 = oy + 17.2 if down else oy + 15.5
    R = 3.2
    radii = (R if not (up or left) else 0, R if not (up or right) else 0,
             R if not (down or right) else 0, R if not (down or left) else 0)
    d = rrect_d(x0, y0, x1 - x0, y1 - y0, radii)
    clip = s.clip(d)
    b0, b1, b2 = th["body"]
    if not up:
        fill = s.lin(0, oy, 0, oy + 16, [(0, th["top"]), (0.27, th["top"]), (0.3, b0), (1, b1)])
    elif not deep:
        fill = s.lin(0, oy, 0, oy + 16, [(0, b1), (1, b2)])
    else:
        fill = b2
    s.add(path(d, fill=fill))
    inner: list[str] = []
    # Grain du bois / brossage du métal : motif identique d'une tuile à l'autre.
    lines = (7.4, 12.0) if not up else (3.4, 8.2, 12.6)
    for ly in lines:
        pts = [(ox - 1.5 + i * 2.375, oy + ly + 0.35 * math.sin((i * 2.375) / 16 * math.tau * (2 if kind == "wood" else 0)))
               for i in range(9)]
        inner.append(path(smooth(pts), stroke=th["line"], sw=0.4 if kind == "wood" else 0.3,
                          op=0.32 if kind == "wood" else 0.22))
    if kind == "wood" and deep:
        inner.append(ellipse(ox + 11, oy + 10.2, 1.7, 0.55, stroke=th["line"], sw=0.35, op=0.3))
    if kind == "metal" and up and deep:
        inner.append(circle(ox + 4, oy + 4, 0.55, fill=th["line"], op=0.25))
    if not up:
        inner.append(path(f"M{f(x0)} {f(oy + 4.7)} H{f(x1)}", stroke=b2, sw=0.5, op=0.6))
        inner.append(path(f"M{f(x0 + radii[0] * 0.7)} {f(oy + 1.7)} H{f(x1 - radii[1] * 0.7)}",
                          stroke=th["hi"], sw=0.7, op=0.8))
        if kind == "metal":
            for rx in (3.2, 12.8):
                inner.append(circle(ox + rx, oy + 3.0, 0.65, fill=th["hi"], stroke=th["line"], sw=0.3))
    if not left:
        inner.append(rect(x0, y0, 1.4, y1 - y0, fill="#ffffff", op=0.18))
    if not right:
        inner.append(rect(x1 - 1.6, y0, 1.6, y1 - y0, fill=INK, op=0.13))
    if not down:
        inner.append(rect(x0, y1 - 2.0, x1 - x0, 2.0, fill=INK, op=0.18))
    s.add(g(inner, clip=clip))
    s.add(path(d, stroke=INK, sw=1.0))


def stick_tile(s: Svg, ox: float, oy: float, kind: str) -> None:
    left_end = kind in ("left", "single")
    right_end = kind in ("right", "single")
    x0 = ox + 1.6 if left_end else ox - 1.2
    x1 = ox + 14.4 if right_end else ox + 17.2
    r = 1.6
    d = rrect_d(x0, oy + 1.0, x1 - x0, 3.3, (r if left_end else 0, r if right_end else 0,
                                             r if right_end else 0, r if left_end else 0))
    s.add(path(d, fill=s.lin(0, oy + 1, 0, oy + 4.3, [(0, "#f6dda6"), (1, "#cf9450")])))
    s.add(path(f"M{f(x0 + (1 if left_end else 0))} {f(oy + 1.9)} H{f(x1 - (1 if right_end else 0))}",
               stroke="#fff6dc", sw=0.6, op=0.85))
    if left_end:
        s.add(path(f"M{f(ox + 4.4)} {f(oy + 1.2)} V{f(oy + 4.1)}", stroke="#b9783b", sw=0.4))
    if right_end:
        s.add(path(f"M{f(ox + 11.6)} {f(oy + 1.2)} V{f(oy + 4.1)}", stroke="#b9783b", sw=0.4))
    s.add(path(d, stroke=INK, sw=0.85))


def sugar_tile(s: Svg, ox: float, oy: float) -> None:
    d = rrect_d(ox + 0.6, oy + 0.6, 14.8, 14.8, (2.4, 2.4, 2.4, 2.4))
    s.add(path(d, fill=s.lin(ox, oy, ox + 10, oy + 16, [(0, "#ffffff"), (1, "#d7dcea")])))
    rng = random.Random(7)
    for _ in range(16):
        x, y = ox + rng.uniform(2.5, 13.5), oy + rng.uniform(2.5, 13.5)
        c = "#ffffff" if rng.random() < 0.5 else "#bfc6dc"
        s.add(rect(x, y, 0.9, 0.9, 0.2, fill=c, op=0.85))
    s.add(path(f"M{f(ox + 2.4)} {f(oy + 9)} V{f(oy + 3.4)} Q{f(ox + 2.4)} {f(oy + 2.4)} {f(ox + 3.4)} {f(oy + 2.4)} H{f(ox + 9)}",
               stroke="#ffffff", sw=0.8))
    s.add(path(d, stroke=INK, sw=1.0))


def tiles_sheet() -> None:
    s = Svg(16 * TILE_STEP, 5 * TILE_STEP)
    for row, (kind, deep) in enumerate([("wood", False), ("wood", True), ("metal", False), ("metal", True)]):
        for mask in range(16):
            ox, oy = tile_origin(mask, row)
            ground_tile(s, ox, oy, mask, deep, kind)
    for c, kind in enumerate(("left", "mid", "right", "single")):
        stick_tile(s, *tile_origin(c, 4), kind)
    sugar_tile(s, *tile_origin(4, 4))
    s.save("tiles")


# ------------------------------------------------------------------ cuisine
def butter_sheet() -> None:
    s = Svg(48, 16)
    hi = "#fff6c2"
    for i in range(3):
        ox = i * 16
        start = len(s.parts)
        fill = s.lin(0, 0, 0, 16, [(0, "#fff0a0"), (0.5, "#fbd85c"), (1, "#e6ae34")])
        if i == 0:
            d = rrect_d(ox + 0.5, 0.6, 15, 14.9, (1.8, 1.8, 1.2, 1.2))
            s.add(path(d, fill=fill, stroke=INK, sw=0.8))
            s.add(path(f"M{f(ox + 2.2)} {f(2.3)} H{f(ox + 12)}", stroke=hi, sw=0.9))
            s.add(path(f"M{f(ox + 2.2)} {f(4.2)} H{f(ox + 6)}", stroke=hi, sw=0.6, op=0.8))
            s.add(rect(ox + 0.9, 12.6, 14.2, 2.5, 1.0, fill="#d39a26", op=0.35))
        elif i == 1:
            d = smooth([(ox + 0.6, 2.2), (ox + 4, 1.0), (ox + 8, 1.7), (ox + 12, 0.9), (ox + 15.4, 2.0),
                        (ox + 15.6, 9), (ox + 15.0, 15.4), (ox + 8, 15.7), (ox + 1.0, 15.4), (ox + 0.4, 9)], True)
            s.add(path(d, fill=fill, stroke=INK, sw=0.8))
            for dx, ln in ((3.5, 4.2), (10.5, 5.5), (13.6, 3.0)):
                s.add(path(f"M{f(ox + dx)} {f(13)} Q{f(ox + dx + 0.6)} {f(13 + ln * 0.5)} {f(ox + dx)} {f(13 + ln * 0.5 + 0.8)}",
                           stroke="#f2c443", sw=1.4))
            s.add(path(f"M{f(ox + 2.6)} {f(3.0)} Q{f(ox + 7)} {f(2.2)} {f(ox + 11)} {f(2.9)}", stroke=hi, sw=0.8))
        else:
            d = smooth([(ox + 0.2, 15.6), (ox + 1.5, 12.6), (ox + 5, 11.6), (ox + 9, 12.3), (ox + 13.5, 11.8),
                        (ox + 15.8, 13.5), (ox + 15.8, 15.6)], False) + " Z"
            s.add(path(d, fill=fill, stroke=INK, sw=0.7))
            s.add(ellipse(ox + 6, 13.0, 2.4, 0.5, fill=hi, op=0.9))
        clip_frame(s, start, ox, 0, 16, 16)
    s.save("butter")


def _wave(ox, y, amp, phase, top=True):
    return [(ox - 0.5 + i, y + amp * math.sin((i - 0.5) / 16 * math.tau * 2 + phase)) for i in range(18)]


def caramel_sheet() -> None:
    s = Svg(80, 16)
    liquid = lambda: s.lin(0, 0, 0, 16, [(0, "#ffb950"), (0.35, "#e9861f"), (1, "#a8500f")])
    for i in range(2):
        ox = i * 16
        start = len(s.parts)
        top = _wave(ox, 4.2, 0.7, i * math.pi)
        d = smooth(top) + f" L{f(ox + 16.5)} 16.5 L{f(ox - 0.5)} 16.5 Z"
        s.add(path(d, fill=liquid()))
        s.add(path(smooth(top), stroke=INK, sw=0.8))
        s.add(path(smooth([(x, y + 1.1) for x, y in top[2:15]]), stroke="#ffe0a0", sw=0.6, op=0.8))
        for bx, by, br in ((ox + 4 + i * 5, 9.5, 0.9), (ox + 11 - i * 4, 12.5, 0.6)):
            s.add(circle(bx, by, br, fill="#ffd27c", op=0.55))
            s.add(circle(bx + 0.25, by - 0.25, br * 0.35, fill="#ffffff", op=0.7))
        clip_frame(s, start, ox, 0, 16, 16)
    s.add(rect(32, 0, 16, 16, fill=s.lin(0, 0, 0, 16, [(0, "#d0721a"), (1, "#a8500f")])))
    s.add(circle(37, 6, 0.8, fill="#ffc46a", op=0.4), circle(44, 11, 0.6, fill="#ffc46a", op=0.4))
    hard = lambda: s.lin(0, 0, 0, 16, [(0, "#c76a1d"), (0.25, "#9c4a12"), (1, "#6e300a")])
    for k, surf in ((3, True), (4, False)):
        ox = k * 16
        start = len(s.parts)
        if surf:
            d = rrect_d(ox - 0.6, 0.6, 17.2, 16.2, (0.8, 0.8, 0, 0))
            s.add(path(d, fill=hard()))
            s.add(path(f"M{f(ox - 0.6)} 0.9 H{f(ox + 16.6)}", stroke=INK, sw=0.9))
            s.add(path(f"M{f(ox + 1)} 2.0 H{f(ox + 15)}", stroke="#ffcf8a", sw=0.7, op=0.85))
        else:
            s.add(rect(ox, 0, 16, 16, fill=s.lin(0, 0, 0, 16, [(0, "#7e380c"), (1, "#6e300a")])))
        s.add(path(poly([(ox + 3, 4 if surf else 0), (ox + 5.5, 7.5), (ox + 4.6, 11), (ox + 7, 15)]),
                   stroke="#4d1f05", sw=0.4, op=0.7))
        s.add(path(poly([(ox + 11, 3 if surf else 2), (ox + 12.6, 6.4), (ox + 15.5, 8)]), stroke="#4d1f05", sw=0.4, op=0.7))
        s.add(path(f"M{f(ox + 8.5)} 5.5 L{f(ox + 10.5)} 4.6", stroke="#ffd9a0", sw=0.6, op=0.6))
        clip_frame(s, start, ox, 0, 16, 16)
    s.save("caramel")


def dough_sheet() -> None:
    s = Svg(32, 16)
    top = [(-0.6, 4.6), (2, 3.4), (5, 2.9), (8, 3.1), (11, 2.9), (14, 3.4), (16.6, 4.6)]
    d = smooth(top) + " L16.6 16.6 L-0.6 16.6 Z"
    s.add(path(d, fill=s.lin(0, 3, 0, 16, [(0, "#e6a960"), (0.18, "#f5d6a4"), (0.32, "#fcecd2"), (1, "#f4dcb6")])))
    s.add(path(smooth(top), stroke=INK, sw=0.8))
    s.add(path(smooth([(3, 4.4), (8, 3.9), (13, 4.4)]), stroke="#fff3df", sw=0.7, op=0.8))
    for x, y in ((4, 9), (10.5, 12), (12.5, 7.5)):
        s.add(ellipse(x, y, 0.8, 0.45, fill="#e2c193", op=0.6))
    clip_frame(s, 0, 0, 0, 16, 16)
    s.add(rect(16, 0, 16, 16, fill="#f4dcb6"))
    for x, y in ((20, 4), (27, 9.5), (22.5, 13)):
        s.add(ellipse(x, y, 0.85, 0.45, fill="#e2c193", op=0.55))
    s.save("dough")


def grater() -> None:
    s = Svg(16, 16)
    metal = s.lin(0, 8, 0, 16, [(0, "#f2f6fa"), (1, "#8d9aaa")])
    teeth = [(0.4, 16), (0.4, 11.5)]
    for i in range(4):
        x = 0.4 + i * 3.8
        teeth += [(x + 1.9, 8.2), (x + 3.8, 11.5)]
    teeth += [(15.6, 16)]
    s.add(path(poly(teeth, True), fill=metal, stroke=INK, sw=0.75))
    for i in range(4):
        x = 0.4 + i * 3.8
        s.add(path(f"M{f(x + 1.9)} 8.9 L{f(x + 1.4)} 11.5", stroke="#ffffff", sw=0.5, op=0.9))
    for x in (3, 8, 13):
        s.add(ellipse(x, 13.6, 1.1, 0.55, fill="#4a5363"))
    s.save("grater")


def burner_sheet() -> None:
    s = Svg(64, 32)
    for i in range(4):
        ox = i * 16
        if i >= 1:
            k = 0.5 if i == 1 else 1.0
            s.add(ellipse(ox + 8, 26, 9 * k, 10 * k,
                          fill=s.rad(ox + 8, 27, 10 * k, [(0, "#ff9a3c", 0.55 * k), (1, "#ff6a1c", 0)])))
        if i >= 2:
            sway = 0.8 if i == 2 else -0.8
            outer = smooth([(ox + 2.2, 29), (ox + 2.4, 22), (ox + 5 + sway, 14), (ox + 8 + sway * 2, 3.6),
                            (ox + 11 + sway, 14), (ox + 13.6, 22), (ox + 13.8, 29)]) + " Z"
            s.add(path(outer, fill=s.lin(0, 4, 0, 29, [(0, "#ffd44d"), (0.5, "#ff8a2a"), (1, "#f2541b")]),
                       stroke="#c2361a", sw=0.5))
            mid = smooth([(ox + 4.4, 29), (ox + 4.8, 23), (ox + 7 + sway, 15), (ox + 8 + sway * 1.5, 9),
                          (ox + 9.4 + sway, 15), (ox + 11.4, 23), (ox + 11.6, 29)]) + " Z"
            s.add(path(mid, fill=s.lin(0, 9, 0, 29, [(0, "#fff6b0"), (1, "#ffc23a")])))
            s.add(path(smooth([(ox + 5.2, 29.4), (ox + 6, 25.5), (ox + 8, 23), (ox + 10, 25.5), (ox + 10.8, 29.4)]) + " Z",
                       fill="#5bb8ff", op=0.9))
        ring_col = ("#59606d", "#a2563a", "#7b5a52", "#7b5a52")[i]
        s.add(ellipse(ox + 8, 29.6, 7.4, 1.9, fill=s.lin(0, 27.7, 0, 31.5, [(0, "#9aa3b0"), (1, "#3f4652")]),
                      stroke=INK, sw=0.7))
        s.add(ellipse(ox + 8, 29.3, 5.0, 1.0, fill=ring_col, stroke=INK, sw=0.45))
        if i == 1:
            for x in (4.5, 8, 11.5):
                s.add(ellipse(ox + x, 28.6, 0.9, 0.7, fill="#ffb347"))
    s.save("burner")


def fly_sheet() -> None:
    s = Svg(32, 16)
    for i in range(2):
        ox = i * 16
        wy = (3.2, 6.8)[i]
        for wx, rot in ((ox + 6.6, -25), (ox + 9.4, 20)):
            s.add(g([ellipse(wx, wy, 2.4, 3.4 if i == 0 else 2.2, fill="#e8f6ff", stroke="#7a8da0", sw=0.45, op=0.85)],
                    tr=f"rotate({rot} {f(wx)} {f(wy + 2)})"))
        s.add(ellipse(ox + 7.6, 9.6, 4.3, 3.3, fill=s.rad(ox + 6.4, 8.2, 5, [(0, "#4f7c78"), (1, "#1f2f38")]),
                      stroke=INK, sw=0.7))
        s.add(path(f"M{f(ox + 5)} 9.4 Q{f(ox + 7)} 10.4 {f(ox + 9)} 9.4", stroke="#6fa8a0", sw=0.45, op=0.8))
        s.add(circle(ox + 11.4, 8.8, 2.3, fill=s.rad(ox + 11, 8.2, 2.5, [(0, "#ff6b6b"), (1, "#a8202e")]),
                     stroke=INK, sw=0.6))
        s.add(circle(ox + 12.1, 8.2, 0.6, fill="#ffffff"))
        for lx in (5.5, 7.5, 9.5):
            s.add(path(f"M{f(ox + lx)} 12.4 L{f(ox + lx - 0.6)} 14.2", stroke=INK, sw=0.5))
    s.save("fly")


def salt_sheet() -> None:
    s = Svg(32, 16)
    for i in range(2):
        cx = i * 16 + 8
        top = (cx, 2.0)
        rt = (cx + 5.6, 6.0)
        bot = (cx, 14.0)
        lf = (cx - 5.6, 6.0)
        mid = (cx, 9.4)
        if i == 0:
            s.add(circle(cx, 8, 7.5, fill=s.rad(cx, 8, 7.5, [(0, "#bff6ff", 0.6), (1, "#bff6ff", 0)])))
            s.add(path(poly([top, rt, mid, lf], True), fill="#ffffff"))
            s.add(path(poly([lf, mid, bot], True), fill="#cfeaf3"))
            s.add(path(poly([rt, bot, mid], True), fill="#9ccfdf"))
            s.add(path(poly([top, rt, bot, lf], True), stroke=INK, sw=0.75))
            s.add(path(poly([lf, mid, rt]) + f" M{f(mid[0])} {f(mid[1])} L{f(bot[0])} {f(bot[1])}",
                       stroke="#6fa7bb", sw=0.4))
            s.add(path(star_d(cx - 2.4, 4.8, 1.6, 0.45, 4, 0), fill="#ffffff"))
        else:
            s.add(path(poly([top, rt, bot, lf], True), fill="#ffffff", stroke="#9ccfdf", sw=0.6, op=0.35))
    s.save("salt")


def flag_sheet() -> None:
    s = Svg(32, 24)
    for i in range(2):
        ox = i * 16
        s.add(path(f"M{f(ox + 6)} 23.6 L{f(ox + 6)} 3.2", stroke=INK, sw=2.0))
        s.add(path(f"M{f(ox + 6)} 23.6 L{f(ox + 6)} 3.2", stroke="#e8c48a", sw=1.1))
        s.add(path(f"M{f(ox + 6)} 3.5 L{f(ox + 6)} 1.4", stroke=INK, sw=1.2))
        if i == 0:
            d = smooth([(ox + 6.6, 4.2), (ox + 10, 5.6), (ox + 12.2, 8.6)]) + f" L{f(ox + 6.6)} 9.4 Z"
            s.add(path(d, fill="#b9b1a8", stroke=INK, sw=0.6))
        else:
            top = [(ox + 6.6, 3.6), (ox + 9.4, 2.6), (ox + 12.2, 4.0), (ox + 15.2, 3.2)]
            bot = [(ox + 15.2, 9.6), (ox + 12.2, 10.4), (ox + 9.4, 9.0), (ox + 6.6, 10.0)]
            d = smooth(top) + " L" + smooth(bot)[1:] + " Z"
            cl = s.clip(d)
            s.add(path(d, fill="#ffffff"))
            checks = []
            for cx in range(4):
                for cy in range(3):
                    if (cx + cy) % 2 == 0:
                        checks.append(rect(ox + 6.6 + cx * 2.2, 2.4 + cy * 2.7, 2.2, 2.7, fill="#e5484d"))
            s.add(g(checks, clip=cl))
            s.add(path(d, stroke=INK, sw=0.6))
    s.save("flag")


def plate_sheet() -> None:
    s = Svg(64, 40)
    for i in range(2):
        ox = i * 32
        cx = ox + 16
        s.add(ellipse(cx, 37.2, 14.6, 2.6, fill=s.lin(0, 34.6, 0, 39.8, [(0, "#ffffff"), (1, "#c9cdd8")]),
                      stroke=INK, sw=0.75))
        s.add(ellipse(cx, 36.6, 9.5, 1.3, fill="#e7eaf0"))
        dome_y = 36.0 if i == 0 else 20.0
        tilt = 0 if i == 0 else -18
        if i == 1:
            # Le plat révélé : une omelette dorée et une feuille de persil.
            s.add(ellipse(cx, 34.6, 8.4, 2.8, fill=s.lin(0, 32, 0, 37, [(0, "#ffe27a"), (1, "#f0b23c")]),
                          stroke=INK, sw=0.6))
            s.add(path(f"M{f(cx - 5)} 34.2 Q{f(cx)} 32.6 {f(cx + 5)} 34.2", stroke="#fff3b8", sw=0.6))
            s.add(ellipse(cx + 3, 32.6, 1.6, 0.9, fill="#4caf50", stroke=INK, sw=0.4))
            for sx in (-4, 0, 4):
                s.add(path(smooth([(cx + sx, 31), (cx + sx + 1, 28.5), (cx + sx - 0.8, 26), (cx + sx + 0.6, 23.5)]),
                           stroke="#ffffff", sw=0.9, op=0.6))
        dome = (f"M{f(cx - 12.6)} {f(dome_y)} C{f(cx - 12.6)} {f(dome_y - 15)} {f(cx + 12.6)} {f(dome_y - 15)}"
                f" {f(cx + 12.6)} {f(dome_y)} Z")
        items = [path(dome, fill=s.lin(cx - 12, 0, cx + 12, 0, [(0, "#9aa5b4"), (0.35, "#f6f8fb"), (1, "#7d8898")]),
                      stroke=INK, sw=0.8),
                 path(f"M{f(cx - 8.5)} {f(dome_y - 4)} C{f(cx - 8)} {f(dome_y - 9)} {f(cx - 4)} {f(dome_y - 10.6)} {f(cx - 1)} {f(dome_y - 10.8)}",
                      stroke="#ffffff", sw=1.0, op=0.9),
                 rect(cx - 13.6, dome_y - 0.6, 27.2, 1.8, 0.9, fill="#c3cad5", stroke=INK, sw=0.6),
                 circle(cx, dome_y - 12.4, 1.7, fill="#e6eaf0", stroke=INK, sw=0.6)]
        s.add(g(items, tr=f"rotate({tilt} {f(cx)} {f(dome_y)})"))
    s.save("plate")


def ingredients_sheet() -> None:
    s = Svg(64, 16)
    # Tomate
    s.add(circle(8, 9, 5.8, fill=s.rad(6.4, 7, 7, [(0, "#ff8a7a"), (0.6, "#e8413c"), (1, "#a8202e")]), stroke=INK))
    s.add(ellipse(5.8, 6.8, 1.6, 1.0, fill="#ffffff", op=0.7))
    s.add(path(star_d(8, 3.9, 2.8, 1.0, 5), fill="#4caf50", stroke=INK, sw=0.5))
    s.add(path("M8 3.5 Q8.6 1.6 9.8 1.2", stroke="#2e7d32", sw=0.8))
    # Fromage
    wedge = "M17.2 13.6 L18 6.8 L30.6 4.4 L30.8 11.6 Z"
    s.add(path(wedge, fill=s.lin(17, 5, 31, 14, [(0, "#ffe680"), (1, "#f6b93b")]), stroke=INK))
    s.add(path("M18 6.8 L30.6 4.4 L28 3.2 Z", fill="#fff2b3", stroke=INK, sw=0.6))
    for x, y, r in ((21, 10.2, 1.1), (26.3, 8.4, 0.9), (28.6, 11, 0.6), (23.6, 12.4, 0.5)):
        s.add(circle(x, y, r, fill="#e0a12b"))
    # Farine
    sack = smooth([(36.4, 14.8), (35.6, 9), (37.2, 5), (36.2, 3.2), (40, 4.2), (43.8, 3.2), (42.8, 5),
                   (44.4, 9), (43.6, 14.8)]) + " Z"
    s.add(path(sack, fill=s.lin(36, 3, 44, 15, [(0, "#fbf3e2"), (1, "#d9c9a8")]), stroke=INK))
    s.add(path("M36.8 5.3 Q40 6.4 43.2 5.3", stroke="#b38d55", sw=0.8))
    s.add(path(star_d(40, 10.2, 2.1, 0.9, 6, -90), fill="#e9b24a", stroke=INK, sw=0.4))
    # Œuf
    egg = "M56 2.6 C59.6 2.6 61.6 8 61.6 10.4 C61.6 13.4 59.2 15 56 15 C52.8 15 50.4 13.4 50.4 10.4 C50.4 8 52.4 2.6 56 2.6 Z"
    s.add(path(egg, fill=s.rad(54.6, 7, 8, [(0, "#ffffff"), (0.6, "#fbefe0"), (1, "#e3c9a8")]), stroke=INK))
    s.add(ellipse(54.2, 6.6, 1.0, 1.6, fill="#ffffff", op=0.9))
    s.save("ingredients")


def particles() -> None:
    """Une particule par case de 8×8 : étincelle, étoile, poussière, farine,
    braise, goutte, vapeur, dash (même ordre que Fx.Kind)."""
    s = Svg(64, 8)
    s.add(path(star_d(4, 4, 3.4, 0.9, 4, -90), fill="#fff4b8"))
    s.add(circle(4, 4, 1.0, fill="#ffffff"))
    s.add(path(star_d(12, 4.3, 3.4, 1.5, 5), fill="#ffd34d", stroke=INK, sw=0.5))
    s.add(circle(20, 4, 2.6, fill=s.rad(20, 4, 2.6, [(0, "#efe2c8", 0.95), (1, "#e2cfa8", 0)])))
    s.add(circle(28, 4, 2.4, fill=s.rad(28, 4, 2.4, [(0, "#ffffff", 1), (1, "#ffffff", 0)])))
    s.add(circle(36, 4, 2.6, fill=s.rad(36, 4, 2.6, [(0, "#fff1a8", 1), (0.4, "#ff9a3c", 0.9), (1, "#ff5a1c", 0)])))
    s.add(path("M44 1.2 C45.4 3.2 46 4.4 46 5.2 C46 6.4 45.1 7 44 7 C42.9 7 42 6.4 42 5.2 C42 4.4 42.6 3.2 44 1.2 Z",
               fill="#ffd95a", stroke="#c98a1a", sw=0.4))
    s.add(circle(52, 4, 3.0, fill=s.rad(52, 4, 3.0, [(0, "#ffffff", 0.85), (1, "#ffffff", 0)])))
    s.add(circle(60, 4, 2.6, fill=s.rad(60, 4, 2.6, [(0, "#d6fff9", 1), (0.5, "#4fd8c8", 0.9), (1, "#2fb5a8", 0)])))
    s.save("particles")


def decor_sheet() -> None:
    s = Svg(128, 16)
    # 0 miettes
    for x, y, r in ((4.5, 15, 1.3), (8, 15.2, 0.9), (10.8, 14.9, 1.5), (6.6, 13.6, 0.6)):
        s.add(circle(x, y, r, fill="#d9a35b", stroke=INK, sw=0.4))
    # 1 riz
    for x, rot in ((20.5, -15), (24, 20), (27.4, -5)):
        s.add(g([ellipse(x, 15, 1.6, 0.75, fill="#fffdf6", stroke=INK, sw=0.4)], tr=f"rotate({rot} {f(x)} 15)"))
    # 2 petit pois
    s.add(circle(40, 13.4, 2.4, fill=s.rad(39.2, 12.6, 3, [(0, "#a6e36b"), (1, "#4f9a2c")]), stroke=INK, sw=0.6))
    s.add(circle(39.2, 12.6, 0.6, fill="#ffffff", op=0.8))
    # 3 grains de poivre
    for x in (53, 56.6, 58.8):
        s.add(circle(x, 14.6, 1.1, fill=s.rad(x - 0.3, 14.2, 1.3, [(0, "#6b4a3a"), (1, "#2a1a14")]), stroke=INK, sw=0.35))
    # 4 persil
    for x, y, rot in ((70, 13.4, -30), (73, 12.6, 10), (75.6, 13.8, 45)):
        s.add(g([ellipse(x, y, 1.6, 0.95, fill="#5cb85c", stroke=INK, sw=0.4)], tr=f"rotate({rot} {f(x)} {f(y)})"))
    s.add(path("M73 15.6 Q72.6 14 73 12.8", stroke="#2e7d32", sw=0.5))
    # 5 sésame
    for x, rot in ((85, 30), (88, -20), (91, 10), (89.4, 60)):
        s.add(g([ellipse(x, 15, 1.0, 0.6, fill="#f7e7b9", stroke=INK, sw=0.35)], tr=f"rotate({rot} {f(x)} 15)"))
    # 6 goutte d'eau
    s.add(ellipse(104, 15, 3.0, 0.9, fill="#bfe7ff", stroke="#5aa0c8", sw=0.4, op=0.85))
    s.add(ellipse(103, 14.8, 1.0, 0.3, fill="#ffffff"))
    # 7 écriteau (panneau tutoriel)
    s.add(path("M120 16 V8", stroke=INK, sw=1.9))
    s.add(path("M120 16 V8", stroke="#c98d4f", sw=1.0))
    s.add(rect(114.4, 3.4, 11.2, 6.2, 1.2, fill=s.lin(0, 3.4, 0, 9.6, [(0, "#f6d39c"), (1, "#d9a35b")]), stroke=INK, sw=0.7))
    s.add(path("M116.4 5.6 H123.6 M116.4 7.4 H121.6", stroke="#9a5f2b", sw=0.55))
    s.save("decor")


def _halo(s: Svg, cx, cy, r, col="#ffe27a", a=0.75) -> None:
    s.add(circle(cx, cy, r, fill=s.rad(cx, cy, r, [(0, col, a), (0.55, col, a * 0.35), (1, col, 0)])))


def rare_sheet() -> None:
    """Ingrédients rares (un par niveau) : safran, truffe, vanille, chocolat grand cru.
    Un halo doré les distingue des ingrédients communs."""
    s = Svg(64, 16)
    for i in range(4):
        _halo(s, i * 16 + 8, 8.5, 8)
    # 0 safran : fleur de crocus violette et pistils rouges
    for rot in (-38, 0, 38):
        s.add(g([path(smooth([(8, 13), (5.6, 9), (6.4, 4.6), (8, 3.2), (9.6, 4.6), (10.4, 9)], True) ,
                      fill=s.lin(0, 3, 0, 13, [(0, "#c9a2ff"), (1, "#7a3fc4")]), stroke=INK, sw=0.6)],
                tr=f"rotate({rot} 8 13)"))
    for dx in (-1.6, 0, 1.6):
        s.add(path(f"M8 12 Q{f(8 + dx * 0.6)} 9 {f(8 + dx * 1.6)} 6.4", stroke="#e8302c", sw=0.8))
        s.add(circle(8 + dx * 1.6, 6.3, 0.6, fill="#ff9a2a"))
    s.add(path("M8 13 V15.4", stroke="#3f8f3a", sw=1.0))
    # 1 truffe noire : boule bosselée, éclats de terre
    tr = [(24 + 6 * math.cos(a) * (1 + 0.08 * math.sin(a * 5)), 9.4 + 5.2 * math.sin(a) * (1 + 0.08 * math.cos(a * 4)))
          for a in [k * math.tau / 12 for k in range(12)]]
    s.add(path(smooth(tr, True), fill=s.rad(22.4, 7.4, 7, [(0, "#6a5048"), (0.6, "#3a2a26"), (1, "#1e1412")]),
               stroke=INK, sw=0.7))
    for x, y in ((21.5, 8), (24.5, 7), (26.5, 10), (22.6, 11.4), (25, 12.4), (27.6, 7.6)):
        s.add(path(star_d(x, y, 0.8, 0.35, 4, 45), fill="#8a6e62", op=0.8))
    s.add(ellipse(22, 6.8, 1.6, 0.8, fill="#ffffff", op=0.25))
    # 2 vanille : deux gousses croisées et une fleur
    for rot, col in ((-28, "#3b2016"), (18, "#4e2c1c")):
        s.add(g([path(smooth([(34.2, 13.4), (38, 11), (42, 6), (45.2, 2.6)]), stroke=INK, sw=2.6),
                 path(smooth([(34.2, 13.4), (38, 11), (42, 6), (45.2, 2.6)]), stroke=col, sw=1.6),
                 path(smooth([(36, 12), (39, 9.6), (42.2, 5.6)]), stroke="#8a5a3a", sw=0.4)],
                tr=f"rotate({rot} 40 8.5)"))
    for k in range(5):
        a = math.radians(-90 + k * 72)
        s.add(ellipse(43 + math.cos(a) * 1.8, 11.6 + math.sin(a) * 1.8, 1.5, 0.9, fill="#fff6d8", stroke=INK, sw=0.4)
              .replace("/>", f' transform="rotate({f(math.degrees(a))} {f(43 + math.cos(a) * 1.8)} {f(11.6 + math.sin(a) * 1.8)})"/>'))
    s.add(circle(43, 11.6, 0.8, fill="#ffd34d"))
    # 3 chocolat grand cru : tablette entamée, papier doré
    s.add(path(rrect_d(50.4, 3, 11.4, 11.6, (1.2, 1.2, 1.2, 1.2)),
               fill=s.lin(50, 3, 62, 15, [(0, "#8a4e2e"), (1, "#4a2414")]), stroke=INK, sw=0.7))
    for cx in range(2):
        for cy in range(3):
            s.add(rect(51.6 + cx * 5.1, 4.2 + cy * 3.4, 4.4, 2.8, 0.6, fill="#6e3a20", stroke="#3a1a0c", sw=0.35))
            s.add(path(f"M{f(52 + cx * 5.1)} {f(4.7 + cy * 3.4)} h3.2", stroke="#b8784a", sw=0.4, op=0.8))
    s.add(path("M49.6 10 L62.6 8.6 L62.6 15.2 L49.6 15.2 Z", fill=s.lin(50, 9, 62, 15, [(0, "#ffe27a"), (1, "#d9a02a")]),
               stroke=INK, sw=0.6))
    s.add(path("M51 12 L61 11", stroke="#fff6c2", sw=0.6))
    s.save("rare")


def spoon_sheet() -> None:
    """Cuillère d'or : le trésor caché des niveaux (2 images de scintillement)."""
    s = Svg(32, 16)
    for i in range(2):
        ox = i * 16
        _halo(s, ox + 8, 8, 8, "#fff1a8", 0.6 if i == 0 else 0.9)
        gold = s.lin(ox, 0, ox + 16, 16, [(0, "#fff3b0"), (0.45, "#f6c541"), (1, "#b9801c")])
        items = [path(f"M{f(ox + 8)} 15 L{f(ox + 8)} 7.6", stroke=INK, sw=2.6),
                 path(f"M{f(ox + 8)} 15 L{f(ox + 8)} 7.6", stroke=gold, sw=1.4),
                 ellipse(ox + 8, 5.2, 3.2, 4.0, fill=gold, stroke=INK, sw=0.7),
                 ellipse(ox + 7.2, 4.4, 1.0, 1.9, fill="#ffffff", op=0.75)]
        s.add(g(items, tr=f"rotate(30 {f(ox + 8)} 9)"))
        sx, sy = (ox + 12.6, 3.4) if i == 0 else (ox + 3.6, 11.6)
        s.add(path(star_d(sx, sy, 2.4, 0.5, 4, 0), fill="#ffffff"))
    s.save("spoon")


def spatula_sheet() -> None:
    """Spatule mobile (plateforme de 2 cases) : dessus plat à y=0."""
    s = Svg(32, 16)
    metal = s.lin(0, 0, 0, 7, [(0, "#f4f7fb"), (0.5, "#c4ccd8"), (1, "#7d8898")])
    s.add(path(rrect_d(0.5, 0.6, 31, 6.2, (1.6, 1.6, 3.4, 3.4)), fill=metal, stroke=INK, sw=0.75))
    for x in (6, 11, 16, 21, 26):
        s.add(rect(x - 0.9, 2.2, 1.8, 3.2, 0.9, fill="#5b6575"))
    s.add(path("M2.4 1.8 H29.6", stroke="#ffffff", sw=0.6, op=0.9))
    # manche en bois sous la palette
    s.add(rect(13, 6.4, 6, 4.4, 1.2, fill=s.lin(0, 6, 0, 11, [(0, "#d99a5b"), (1, "#9a5f2b")]), stroke=INK, sw=0.6))
    s.add(circle(16, 8.6, 0.7, fill="#e8ecf2", stroke=INK, sw=0.3))
    s.save("spatula")


def biscuit_sheet() -> None:
    """Biscuit friable : intact, fissuré, en miettes."""
    s = Svg(48, 16)
    body = lambda: s.lin(0, 0, 0, 16, [(0, "#f6cf86"), (0.6, "#e5a94f"), (1, "#c98a3a")])
    for i in range(3):
        ox = i * 16
        start = len(s.parts)
        if i < 2:
            pts = []
            for k in range(9):
                pts += [(ox + 0.6 + k * 1.85, 0.9 if k % 2 == 0 else 1.6)]
            outline = smooth(pts) + f" L{f(ox + 15.6)} 9.8 Q{f(ox + 8)} 10.8 {f(ox + 0.4)} 9.8 Z"
            s.add(path(outline, fill=body(), stroke=INK, sw=0.75))
            for x, y in ((4, 4.4), (8, 4.4), (12, 4.4), (6, 7), (10, 7)):
                s.add(circle(ox + x, y, 0.55, fill="#b9772e"))
            s.add(path(f"M{f(ox + 2)} 2.8 H{f(ox + 14)}", stroke="#fff0c8", sw=0.6, op=0.8))
            if i == 1:
                s.add(path(poly([(ox + 7, 1.2), (ox + 8.4, 4), (ox + 6.6, 6.4), (ox + 8.6, 10)]), stroke=INK, sw=0.7))
                s.add(path(poly([(ox + 12.5, 1.4), (ox + 11.6, 4.4), (ox + 13.8, 6.2)]), stroke=INK, sw=0.5))
        else:
            for x, y, r, rot in ((ox + 3, 12, 2.4, 10), (ox + 8, 13.4, 1.8, -20), (ox + 12.4, 12.2, 2.2, 35),
                                 (ox + 6, 9.6, 1.2, 0), (ox + 10.6, 9.2, 1.0, 0)):
                s.add(g([path(rrect_d(x - r, y - r * 0.7, r * 2, r * 1.4, (0.5, 0.5, 0.5, 0.5)), fill=body(),
                              stroke=INK, sw=0.5)], tr=f"rotate({rot} {f(x)} {f(y)})"))
        clip_frame(s, start, ox, 0, 16, 16)
    s.save("biscuit")


def jelly_sheet() -> None:
    """Gelée rebondissante : au repos, écrasée."""
    s = Svg(32, 16)
    for i in range(2):
        ox = i * 16
        top = 3.0 if i == 0 else 7.0
        bulge = 0.6 if i == 0 else 1.6
        d = smooth([(ox + 1.0, 15.6), (ox + 0.6 - bulge, (top + 15.6) / 2), (ox + 2.4, top), (ox + 8, top - 0.8),
                    (ox + 13.6, top), (ox + 15.4 + bulge, (top + 15.6) / 2), (ox + 15.0, 15.6)]) + " Z"
        s.add(path(d, fill=s.lin(0, top, 0, 16, [(0, "#ff9ad0"), (0.5, "#f0569e"), (1, "#b8286e")]), stroke=INK, sw=0.8))
        s.add(path(smooth([(ox + 3.4, top + 2.2), (ox + 6, top + 1.2), (ox + 9, top + 1.3)]), stroke="#ffffff", sw=1.0, op=0.85))
        s.add(ellipse(ox + 12.2, top + 4.4, 0.9, 1.4, fill="#ffffff", op=0.5))
        for x, y in ((5, 12.6), (10, 13.4), (8, 10)):
            s.add(circle(ox + x, y + (0 if i == 0 else 0.8), 0.6, fill="#ffd0e8", op=0.7))
    s.save("jelly")


def popcorn_sheet() -> None:
    """Pop-corn : grain (non solide), puis éclaté en nuage moelleux (solide)."""
    s = Svg(32, 16)
    s.add(path("M8 15.4 C5.4 15.4 5.6 12 8 10.6 C10.4 12 10.6 15.4 8 15.4 Z",
               fill=s.lin(0, 10, 0, 15.6, [(0, "#ffd75a"), (1, "#e59a1c")]), stroke=INK, sw=0.6))
    s.add(ellipse(7.3, 12.6, 0.6, 1.0, fill="#fff6c2", op=0.9))
    puffs = [(19.4, 5.6, 4.0), (24, 4.0, 4.4), (28.6, 5.8, 3.8), (21.6, 9.4, 3.6), (26.6, 9.6, 3.8)]
    s.add(blob(puffs, "#fffaf0"))
    for x, y, r in ((19, 4.6, 1.6), (24, 2.8, 1.8), (28.8, 4.8, 1.4)):
        s.add(circle(x, y, r, fill="#ffffff"))
    for x, y in ((22.4, 11.6), (26.8, 12), (20.2, 8.2)):
        s.add(circle(x, y, 1.1, fill="#ffcf5a", op=0.85))
    s.save("popcorn")


# Positions des niveaux sur la carte (pixels du monde) : dupliquées dans
# scenes/ui/world_map.gd (NODE_POS).
MAP_NODES = [(52, 104), (124, 66), (200, 98), (272, 70)]


def map_background() -> None:
    """Carte de la cuisine : un parchemin illustré posé sur une nappe à carreaux."""
    s = Svg(320, 180)
    s.add(rect(0, 0, 320, 180, fill="#f3e6d2"))
    checks = []
    for cx in range(0, 320, 16):
        for cy in range(0, 180, 16):
            if (cx // 16 + cy // 16) % 2 == 0:
                checks.append(rect(cx, cy, 16, 16, fill="#e5484d", op=0.55))
            checks.append(rect(cx + 6, cy, 4, 16, fill="#e5484d", op=0.18))
            checks.append(rect(cx, cy + 6, 16, 4, fill="#e5484d", op=0.18))
    s.add(g(checks))
    # parchemin
    edge = []
    rng = random.Random(4)
    for x in range(8, 313, 8):
        edge.append((x, 6 + rng.uniform(-1.2, 1.2)))
    for y in range(6, 136, 8):
        edge.append((312 + rng.uniform(-1.2, 1.2), y))
    for x in range(312, 7, -8):
        edge.append((x, 136 + rng.uniform(-1.2, 1.2)))
    for y in range(136, 5, -8):
        edge.append((8 + rng.uniform(-1.2, 1.2), y))
    paper = smooth(edge, True)
    s.add(g([path(paper, fill="#3b2430")], tr="translate(1.5 2.5)", op=0.25))
    s.add(path(paper, fill=s.rad(160, 70, 190, [(0, "#fff7e6"), (0.7, "#f6e4c4"), (1, "#e2c696")]), stroke=INK, sw=1.0))
    # vignettes de chaque monde (derrière les assiettes)
    n1, n2, n3, n4 = MAP_NODES
    # 1 : planche à découper et tomate
    x, y = n1[0] - 28, n1[1] - 44
    s.add(path(rrect_d(x, y, 44, 24, (5, 5, 5, 5)), fill="#e0b27a", stroke=INK, sw=0.8, op=0.9))
    s.add(circle(x + 40, y + 5, 2.2, fill="#f3e6d2", stroke=INK, sw=0.6))
    for k in range(3):
        s.add(path(f"M{f(x + 4)} {f(y + 7 + k * 5)} H{f(x + 32)}", stroke="#c8925a", sw=0.6, op=0.8))
    s.add(circle(x + 12, y + 12, 5, fill="#e8413c", stroke=INK, sw=0.7))
    s.add(path(star_d(x + 12, y + 7.6, 2.4, 0.9, 5), fill="#4caf50", stroke=INK, sw=0.4))
    s.add(path(f"M{f(x + 22)} {f(y + 18)} L{f(x + 38)} {f(y + 8)}", stroke=INK, sw=3.2))
    s.add(path(f"M{f(x + 22)} {f(y + 18)} L{f(x + 38)} {f(y + 8)}", stroke="#e8ecf2", sw=2.0))
    s.add(path(f"M{f(x + 19)} {f(y + 20)} L{f(x + 24)} {f(y + 17)}", stroke="#7a4a2f", sw=2.6))
    # 2 : poêle
    x, y = n2[0] + 18, n2[1] - 30
    s.add(ellipse(x + 12, y + 14, 14, 9, fill=s.lin(0, y + 5, 0, y + 23, [(0, "#5b6575"), (1, "#2e313b")]), stroke=INK, sw=0.8))
    s.add(ellipse(x + 12, y + 13, 10.5, 6.4, fill="#454b58"))
    s.add(ellipse(x + 10, y + 12, 4, 2.6, fill="#ffe27a", stroke=INK, sw=0.5))
    s.add(circle(x + 10, y + 12, 1.4, fill="#f0a020"))
    s.add(path(f"M{f(x - 2)} {f(y + 15)} L{f(x - 16)} {f(y + 19)}", stroke=INK, sw=3.4))
    s.add(path(f"M{f(x - 2)} {f(y + 15)} L{f(x - 16)} {f(y + 19)}", stroke="#7a4a2f", sw=2.2))
    for k in range(3):
        sx = x + 6 + k * 6
        s.add(path(smooth([(sx, y + 4), (sx + 2, y), (sx - 1, y - 4), (sx + 1, y - 8)]), stroke="#c9b8a6", sw=1.0, op=0.8))
    # 3 : étagère et bocaux
    x, y = n3[0] - 30, n3[1] - 46
    s.add(rect(x, y, 4, 34, 1, fill="#9a5f2b", stroke=INK, sw=0.6))
    s.add(rect(x + 40, y, 4, 34, 1, fill="#9a5f2b", stroke=INK, sw=0.6))
    for k, jars in enumerate(((("#e8413c", 8), ("#ffd34d", 10)), (("#5ba870", 9), ("#c9a2ff", 7)))):
        sy = y + 14 + k * 16
        s.add(rect(x - 2, sy, 48, 3, 1, fill="#c98d4f", stroke=INK, sw=0.6))
        jx = x + 8
        for col, h in jars:
            s.add(rect(jx, sy - h, 9, h, 2, fill="#e6f2f6", stroke=INK, sw=0.6, op=0.95))
            s.add(rect(jx + 1, sy - h + 3, 7, h - 4, 1.5, fill=col, op=0.85))
            s.add(rect(jx - 0.5, sy - h - 2, 10, 2.4, 0.8, fill="#c98d4f", stroke=INK, sw=0.5))
            jx += 16
    # 4 : four
    x, y = n4[0] - 15, n4[1] - 56
    s.add(rect(x, y, 30, 30, 3, fill=s.lin(0, y, 0, y + 30, [(0, "#eef1f5"), (1, "#a6aebb")]), stroke=INK, sw=0.8))
    s.add(rect(x + 4, y + 9, 22, 16, 2, fill=s.rad(x + 15, y + 19, 14, [(0, "#ffcf5a"), (0.6, "#f2541b"), (1, "#3b2430")]),
               stroke=INK, sw=0.7))
    s.add(path(f"M{f(x + 6)} {f(y + 6)} H{f(x + 24)}", stroke=INK, sw=1.6))
    for k in range(3):
        s.add(circle(x + 8 + k * 7, y + 3.2, 1.4, fill="#59606d", stroke=INK, sw=0.4))
    s.save("map_bg")


def map_node_sheet() -> None:
    """Étapes de la carte : assiette (ouvert), assiette dorée (terminé), cloche cadenassée (verrouillé)."""
    s = Svg(96, 32)
    for i in range(3):
        ox = i * 32
        cx = ox + 16
        s.add(ellipse(cx, 24.5, 13.5, 5.4, fill="#3b2430", op=0.2))
        rim = "#f6c541" if i == 1 else "#ffffff"
        s.add(ellipse(cx, 22, 13.4, 6.6, fill=s.lin(0, 16, 0, 28, [(0, rim), (1, "#c9cdd8")]), stroke=INK, sw=0.8))
        s.add(ellipse(cx, 21.6, 8.6, 3.8, fill="#eef0f5", stroke="#c9cdd8", sw=0.5))
        if i == 1:
            s.add(path(star_d(cx, 20.6, 4.4, 1.9, 5), fill="#ffd34d", stroke=INK, sw=0.6))
        if i == 2:
            dome = f"M{f(cx - 11)} 21 C{f(cx - 11)} 6 {f(cx + 11)} 6 {f(cx + 11)} 21 Z"
            s.add(path(dome, fill=s.lin(cx - 11, 0, cx + 11, 0, [(0, "#8d97a6"), (0.35, "#e9edf2"), (1, "#6e7889")]),
                       stroke=INK, sw=0.8))
            s.add(rect(cx - 12, 20.2, 24, 1.8, 0.9, fill="#b8c0cc", stroke=INK, sw=0.5))
            s.add(circle(cx, 8.4, 1.6, fill="#d6dbe3", stroke=INK, sw=0.5))
            s.add(path(f"M{f(cx - 2.4)} 13.6 V12 A2.4 2.4 0 0 1 {f(cx + 2.4)} 12 V13.6", stroke=INK, sw=1.0))
            s.add(rect(cx - 3.4, 13.4, 6.8, 5, 1, fill="#f6c541", stroke=INK, sw=0.6))
            s.add(circle(cx, 15.6, 0.7, fill=INK))
    s.save("map_node")


# ------------------------------------------------------------------ décors de fond
def haze(c: str, k: float, toward: str) -> str:
    return mix(c, toward, k)


def wall_back(theme: str) -> None:
    s = Svg(320, 240)
    if theme == "counter":
        base = ("#eef3e6", "#d5e2cc")
        s.add(rect(0, 0, 320, 240, fill=s.lin(0, 0, 0, 240, [(0, base[0]), (1, base[1])])))
        tiles = []
        for row in range(24):
            off = 10 if row % 2 else 0
            for col in range(-1, 17):
                x = col * 20 + off
                tiles.append(rect(x + 0.6, row * 10 + 0.6, 18.8, 8.8, 2.2, fill="#ffffff", op=0.22))
                tiles.append(path(f"M{f(x + 2)} {f(row * 10 + 2.2)} H{f(x + 12)}", stroke="#ffffff", sw=0.7, op=0.45))
        s.add(tiles)
        s.add(rect(0, 0, 320, 240, fill=s.lin(0, 0, 0, 240, [(0, "#ffffff", 0.0), (0.7, "#9fb59a", 0.0), (1, "#9fb59a", 0.3)])))
    else:
        s.add(rect(0, 0, 320, 240, fill=s.lin(0, 0, 0, 240, [(0, "#f8efe0"), (1, "#e7d6bd")])))
        for col in range(8):
            x = col * 40
            s.add(rect(x + 1.5, -4, 37, 248, 5, fill="#ffffff", op=0.25))
            s.add(path(f"M{f(x + 6)} 0 V240", stroke="#ffffff", sw=1.2, op=0.35))
        s.add(rect(0, 150, 320, 12, fill="#7fc8c0", op=0.55))
        s.add(rect(0, 150, 320, 2, fill="#ffffff", op=0.4))
        s.add(rect(0, 0, 320, 240, fill=s.lin(0, 0, 0, 240, [(0, "#ffffff", 0), (1, "#c79c6a", 0.3)])))
    s.save(f"bg_{theme}_back")


def ladle(x, y, col):
    return [path(f"M{f(x)} {f(y)} V{f(y + 34)}", stroke=col, sw=2.4),
            path(f"M{f(x - 6)} {f(y + 34)} A6 6 0 0 0 {f(x + 6)} {f(y + 34)} Z", fill=col),
            circle(x, y, 2.2, stroke=col, sw=1.2)]


def whisk(x, y, col):
    out = [path(f"M{f(x)} {f(y)} V{f(y + 14)}", stroke=col, sw=3.0), circle(x, y, 2, stroke=col, sw=1.1)]
    for w in (2.5, 5, 7):
        out.append(path(f"M{f(x - 1)} {f(y + 14)} C{f(x - w)} {f(y + 24)} {f(x - w)} {f(y + 34)} {f(x)} {f(y + 36)}"
                        f" C{f(x + w)} {f(y + 34)} {f(x + w)} {f(y + 24)} {f(x + 1)} {f(y + 14)}", stroke=col, sw=0.8))
    return out


def spatula(x, y, col):
    return [path(f"M{f(x)} {f(y)} V{f(y + 24)}", stroke=col, sw=2.6), circle(x, y, 2, stroke=col, sw=1.1),
            rect(x - 5, y + 23, 10, 14, 2.5, fill=col),
            path(f"M{f(x - 2)} {f(y + 26)} V{f(y + 34)} M{f(x + 2)} {f(y + 26)} V{f(y + 34)}", stroke="#ffffff", sw=1, op=0.35)]


def pan(x, y, col, inner):
    return [path(f"M{f(x)} {f(y)} V{f(y + 20)}", stroke=col, sw=3.2), circle(x, y, 2.2, stroke=col, sw=1.2),
            circle(x, y + 34, 15, fill=col), circle(x, y + 34, 11.5, fill=inner)]


def counter_far() -> None:
    s = Svg(320, 240)
    hz = "#dfe9d8"
    col = haze("#6f8e8a", 0.45, hz)
    s.add(rect(0, 40, 320, 4, 2, fill=haze("#8aa39b", 0.3, hz)))
    for x in (30, 110, 190, 270):
        s.add(circle(x, 42, 2.4, fill=haze("#6f8e8a", 0.3, hz)))
    s.add(ladle(40, 46, col), whisk(92, 46, col), spatula(150, 46, col),
          pan(220, 46, col, haze("#5d7a76", 0.45, hz)), ladle(285, 46, col))
    # Étagère basse avec bocaux lointains
    s.add(rect(0, 128, 320, 3.5, 1.5, fill=haze("#b98a5a", 0.5, hz)))
    for x, w, h in ((14, 16, 22), (40, 12, 16), (98, 20, 26), (126, 14, 18), (176, 18, 20), (232, 14, 24), (262, 22, 18), (300, 12, 14)):
        s.add(rect(x, 128 - h, w, h, 3, fill=haze("#9cb7b0", 0.45, hz)))
        s.add(rect(x - 1, 128 - h - 3, w + 2, 3.5, 1.2, fill=haze("#c46a4f", 0.55, hz)))
    s.save("bg_counter_far")


def jar(x, base, w, h, glass, fill, lid, s: Svg):
    return [rect(x, base - h, w, h, 4, fill=glass, stroke=INK, sw=0.9),
            rect(x + 2, base - h * 0.7, w - 4, h * 0.7 - 2, 3, fill=fill),
            rect(x - 1.5, base - h - 5, w + 3, 6, 2, fill=lid, stroke=INK, sw=0.9),
            path(f"M{f(x + 3)} {f(base - h + 4)} V{f(base - 6)}", stroke="#ffffff", sw=1.4, op=0.6)]


def counter_mid() -> None:
    s = Svg(320, 240)
    items: list = []
    items += jar(12, 168, 26, 36, "#e8f3f0", "#f2b33d", "#e05a47", s)
    items += jar(46, 168, 20, 26, "#e8f3f0", "#8fd16a", "#3f8fc0", s)
    # Bouteille d'huile
    bottle = smooth([(84, 168), (82, 140), (88, 128), (88, 116), (94, 116), (94, 128), (100, 140), (98, 168)]) + " Z"
    items.append(path(bottle, fill=s.lin(82, 0, 100, 0, [(0, "#f7d978"), (0.4, "#fff0b0"), (1, "#d9a830")]), stroke=INK, sw=0.9))
    items.append(rect(86.5, 111, 9, 6, 1.5, fill="#4a5470", stroke=INK, sw=0.9))
    items.append(rect(84, 146, 14, 10, 1.5, fill="#fffaf0", stroke=INK, sw=0.7))
    # Pain
    bread = smooth([(120, 168), (118, 158), (126, 148), (150, 145), (170, 150), (176, 160), (174, 168)]) + " Z"
    items.append(path(bread, fill=s.lin(0, 145, 0, 168, [(0, "#e8a04f"), (1, "#b8692c")]), stroke=INK, sw=0.9))
    for x in (132, 146, 160):
        items.append(path(f"M{f(x)} {f(152)} Q{f(x + 4)} {f(149)} {f(x + 7)} {f(153)}", stroke="#fbd8a0", sw=1.4))
    # Salière
    items.append(path(smooth([(196, 168), (194, 148), (200, 136), (210, 136), (216, 148), (214, 168)]) + " Z",
                      fill=s.lin(194, 0, 216, 0, [(0, "#dfe6ee"), (0.4, "#ffffff"), (1, "#b5c0cc")]), stroke=INK, sw=0.9))
    items.append(path("M199 136 Q205 128 211 136 Z", fill="#b5c0cc", stroke=INK, sw=0.9))
    for x in (202, 205, 208):
        items.append(circle(x, 133.5, 0.6, fill=INK))
    # Bocal de pâtes
    items += jar(236, 168, 24, 44, "#eef6f3", "#f6d58a", "#7a4a2f", s)
    for y in (134, 142, 150, 158):
        items.append(path(f"M240 {y} H256", stroke="#e0b25a", sw=1.2, op=0.8))
    # Tasse
    items.append(path("M276 146 H300 V162 Q300 168 294 168 H282 Q276 168 276 162 Z", fill="#7fc8c0", stroke=INK, sw=0.9))
    items.append(path("M300 150 Q308 152 300 160", stroke=INK, sw=2.6))
    items.append(path("M300 150 Q306 152 300 160", stroke="#7fc8c0", sw=1.3))
    s.add(g(items, op=0.62))
    # Plan du fond (comptoir arrière)
    s.add(rect(0, 168, 320, 72, fill=s.lin(0, 168, 0, 240, [(0, "#c9915a"), (1, "#a8733f")])))
    s.add(rect(0, 168, 320, 3, fill="#e7b880"))
    s.add(rect(0, 171, 320, 1, fill=INK, op=0.3))
    s.save("bg_counter_mid")


def stove_far() -> None:
    s = Svg(320, 240)
    hz = "#efe2cf"
    hood = haze("#9aa5b4", 0.35, hz)
    s.add(path("M60 0 H260 V30 L300 70 H20 L60 30 Z", fill=s.lin(0, 0, 0, 70, [(0, haze("#c3cbd6", 0.3, hz)), (1, hood)])))
    s.add(rect(14, 68, 292, 8, 3, fill=haze("#7d8898", 0.35, hz)))
    for x in range(40, 290, 24):
        s.add(rect(x, 72, 14, 2, 1, fill=haze("#5d6877", 0.35, hz)))
    cu = haze("#d27a46", 0.4, hz)
    cu_l = haze("#f4b07a", 0.4, hz)
    for x, r in ((40, 14), (100, 18), (230, 16), (290, 12)):
        s.add(path(f"M{x} 96 V{96 + 10}", stroke=haze("#5d6877", 0.4, hz), sw=2))
        s.add(circle(x, 106 + r, r, fill=cu), circle(x, 106 + r, r * 0.72, fill=cu_l, op=0.6))
        s.add(path(f"M{f(x - r * 0.5)} {f(106 + r * 0.6)} A{f(r * 0.7)} {f(r * 0.7)} 0 0 1 {f(x + r * 0.2)} {f(106 + r * 0.35)}",
                   stroke="#ffffff", sw=2, op=0.35))
    s.add(rect(0, 92, 320, 3, 1.5, fill=haze("#8a6a4a", 0.4, hz)))
    s.save("bg_stove_far")


def stove_mid() -> None:
    s = Svg(320, 240)
    items: list = []
    for x, w, h, col in ((20, 52, 34, "#e05a47"), (130, 64, 44, "#4a8fc0"), (236, 48, 30, "#5ba870")):
        body = s.lin(x, 0, x + w, 0, [(0, col), (0.35, mix(col, "#ffffff", 0.35)), (1, mix(col, "#000000", 0.25))])
        items.append(rect(x, 172 - h, w, h, 5, fill=body, stroke=INK, sw=1))
        items.append(rect(x - 3, 172 - h - 4, w + 6, 6, 3, fill=mix(col, "#000000", 0.15), stroke=INK, sw=1))
        items.append(path(f"M{f(x + w / 2 - 6)} {f(172 - h - 6)} H{f(x + w / 2 + 6)}", stroke=INK, sw=3))
        items.append(path(f"M{f(x - 3)} {f(172 - h + 8)} h-5 M{f(x + w + 3)} {f(172 - h + 8)} h5", stroke=INK, sw=2.6))
        items.append(path(f"M{f(x + 6)} {f(172 - h + 6)} V{f(166)}", stroke="#ffffff", sw=2, op=0.4))
        for k in range(3):
            sx = x + w * (0.3 + 0.2 * k)
            items.append(path(smooth([(sx, 172 - h - 10), (sx + 4, 172 - h - 20), (sx - 3, 172 - h - 30), (sx + 2, 172 - h - 42)]),
                              stroke="#ffffff", sw=3, op=0.35))
    s.add(g(items, op=0.7))
    s.add(rect(0, 172, 320, 68, fill=s.lin(0, 172, 0, 240, [(0, "#4b4f5c"), (1, "#2e313b")])))
    s.add(rect(0, 172, 320, 3, fill="#8a91a0"))
    for x in (40, 110, 180, 250):
        s.add(circle(x, 200, 8, fill=s.lin(0, 192, 0, 208, [(0, "#e8ecf2"), (1, "#9aa3b0")]), stroke=INK, sw=1))
        s.add(path(f"M{x} 194 V200", stroke=INK, sw=2))
    s.save("bg_stove_mid")


def main() -> None:
    os.makedirs(OUT, exist_ok=True)
    print("Génération de l'art vectoriel HD :")
    chef_sheet()
    tiles_sheet()
    butter_sheet()
    caramel_sheet()
    dough_sheet()
    grater()
    burner_sheet()
    fly_sheet()
    salt_sheet()
    flag_sheet()
    plate_sheet()
    ingredients_sheet()
    particles()
    decor_sheet()
    rare_sheet()
    spoon_sheet()
    spatula_sheet()
    biscuit_sheet()
    jelly_sheet()
    popcorn_sheet()
    map_background()
    map_node_sheet()
    wall_back("counter")
    wall_back("stove")
    counter_far()
    counter_mid()
    stove_far()
    stove_mid()


if __name__ == "__main__":
    main()
