"""Generates the branding SVG sources (icon, adaptive layers, splash).

Run:  python3 -I assets/branding/tools/gen_svgs.py   (from the project root)
Then render PNGs with:  flutter test assets/branding/tools/render_test.dart
"""
import math
import os
import random

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')

# Palette (aligned with lib/core/theme/app_colors.dart)
DEEP = '#0B3D26'       # splash / deepest green
DEEP2 = '#082E1C'
EMERALD = '#1A8257'
GOLD_HI = '#FBEBB5'
GOLD = '#E2B95A'
GOLD_LO = '#B07F22'


def f(v):
    return ('%.2f' % v).rstrip('0').rstrip('.')


def poly(points):
    return 'M' + ' L'.join('%s %s' % (f(x), f(y)) for x, y in points) + ' Z'


def star8(cx, cy, R, rot=-90):
    r = R * math.cos(math.pi / 4) / math.cos(math.pi / 8)
    pts = []
    for k in range(16):
        a = math.radians(rot + k * 22.5)
        rad = R if k % 2 == 0 else r
        pts.append((cx + rad * math.cos(a), cy + rad * math.sin(a)))
    return pts


def circle_pts(cx, cy, r, n=180):
    return [(cx + r * math.cos(2 * math.pi * i / n), cy + r * math.sin(2 * math.pi * i / n)) for i in range(n)]


def crescent(ax, ay, ra, bx, by, rb, n=400):
    """Points of circle A minus circle B, as a closed polygon."""
    def arc(cx, cy, r, keep):
        pts = [(cx + r * math.cos(2 * math.pi * i / n), cy + r * math.sin(2 * math.pi * i / n)) for i in range(n)]
        flags = [keep(p) for p in pts]
        # rotate so that the run of kept points is contiguous
        start = next(i for i in range(n) if flags[i] and not flags[i - 1])
        out = []
        i = start
        while flags[i % n]:
            out.append(pts[i % n])
            i += 1
        return out
    outer = arc(ax, ay, ra, lambda p: math.hypot(p[0] - bx, p[1] - by) > rb)
    inner = arc(bx, by, rb, lambda p: math.hypot(p[0] - ax, p[1] - ay) < ra)
    if math.hypot(inner[0][0] - outer[-1][0], inner[0][1] - outer[-1][1]) > \
            math.hypot(inner[-1][0] - outer[-1][0], inner[-1][1] - outer[-1][1]):
        inner = inner[::-1]
    return outer + inner


def gold_defs(gid, x1, y1, x2, y2):
    return ('<linearGradient id="%s" gradientUnits="userSpaceOnUse" x1="%s" y1="%s" x2="%s" y2="%s">'
            '<stop offset="0" stop-color="%s"/><stop offset="0.45" stop-color="%s"/>'
            '<stop offset="1" stop-color="%s"/></linearGradient>') % (
        gid, f(x1), f(y1), f(x2), f(y2), GOLD_HI, GOLD, GOLD_LO)


def emblem(cx, cy, R, uid, shadow=True, disk_fill=None):
    """Gold Rub el Hizb framing a crescent and small star."""
    s = []
    defs = [gold_defs('g' + uid, cx - R, cy - R, cx + R, cy + R)]
    defs.append(('<radialGradient id="d%s" gradientUnits="userSpaceOnUse" cx="%s" cy="%s" r="%s">'
                 '<stop offset="0" stop-color="#16704A"/><stop offset="1" stop-color="#083621"/>'
                 '</radialGradient>') % (uid, f(cx - 0.15 * R), f(cy - 0.2 * R), f(0.75 * R)))
    if shadow:
        for i, op in enumerate([0.10, 0.07, 0.05, 0.03]):
            s.append('<path d="%s" fill="#000000" fill-opacity="%s"/>' % (
                poly(star8(cx, cy + 0.035 * R + i * 0.012 * R, R * (1.0 + 0.012 * (i + 1)))), op))
    # gold star body
    s.append('<path d="%s" fill="url(#g%s)"/>' % (poly(star8(cx, cy, R)), uid))
    # engraved inner star line
    s.append('<path d="%s" fill="none" stroke="#7A5512" stroke-opacity="0.55" stroke-width="%s" stroke-linejoin="miter"/>' % (
        poly(star8(cx, cy, R * 0.86)), f(0.022 * R)))
    s.append('<path d="%s" fill="none" stroke="#FFF6D6" stroke-opacity="0.45" stroke-width="%s"/>' % (
        poly(star8(cx, cy + 0.012 * R, R * 0.86)), f(0.008 * R)))
    # deep-green medallion
    dr = 0.56 * R
    s.append('<circle cx="%s" cy="%s" r="%s" fill="%s"/>' % (f(cx), f(cy), f(dr), disk_fill or 'url(#d%s)' % uid))
    s.append('<circle cx="%s" cy="%s" r="%s" fill="none" stroke="url(#g%s)" stroke-width="%s"/>' % (
        f(cx), f(cy), f(dr * 0.89), uid, f(0.014 * R)))
    s.append(medallion(cx, cy, R, 'url(#g%s)' % uid))
    return ''.join(defs), ''.join(s)


VARIANT = os.environ.get('MEDALLION', 'dome')  # or 'crescent'


def dome_path(cx, base, w, h):
    """Broad classic dome with a gently pointed crown."""
    hw = w / 2
    return ('M%s %s C%s %s %s %s %s %s C%s %s %s %s %s %s Z') % tuple(map(f, (
        cx - hw, base,
        cx - hw * 1.06, base - h * 0.62, cx - hw * 0.55, base - h * 0.86, cx, base - h,
        cx + hw * 0.55, base - h * 0.86, cx + hw * 1.06, base - h * 0.62, cx + hw, base)))


def medallion(cx, cy, R, fill):
    """Content of the green medallion (same geometry for every layer)."""
    if VARIANT == 'crescent':
        out = '<path d="%s" fill="%s"/>' % (poly(crescent(
            cx - 0.06 * R, cy + 0.03 * R, 0.33 * R,
            cx + 0.08 * R, cy - 0.07 * R, 0.30 * R)), fill)
        out += '<path d="%s" fill="%s"/>' % (poly(star8(cx + 0.15 * R, cy - 0.11 * R, 0.075 * R)), fill)
        return out
    # dome: slender crescent cradling a mosque dome
    out = '<path d="%s" fill="%s"/>' % (poly(crescent(
        cx, cy - 0.02 * R, 0.40 * R,
        cx, cy - 0.10 * R, 0.37 * R)), fill)
    base = cy + 0.20 * R
    # drum rises straight out of the crescent cradle
    out += '<rect x="%s" y="%s" width="%s" height="%s" fill="%s"/>' % (
        f(cx - 0.15 * R), f(base - 0.07 * R), f(0.30 * R), f(0.15 * R), fill)
    # cornice between drum and dome
    out += '<rect x="%s" y="%s" width="%s" height="%s" rx="%s" fill="%s"/>' % (
        f(cx - 0.19 * R), f(base - 0.085 * R), f(0.38 * R), f(0.03 * R), f(0.008 * R), fill)
    out += '<path d="%s" fill="%s"/>' % (dome_path(cx, base - 0.08 * R, 0.34 * R, 0.29 * R), fill)
    top = base - 0.08 * R - 0.29 * R
    out += '<rect x="%s" y="%s" width="%s" height="%s" fill="%s"/>' % (
        f(cx - 0.009 * R), f(top - 0.07 * R), f(0.018 * R), f(0.08 * R), fill)
    out += '<path d="%s" fill="%s"/>' % (poly(star8(cx, top - 0.115 * R, 0.055 * R)), fill)
    return out


def lattice(w, h, step, stroke, op, grad=None):
    """Subtle 8-point-star lattice overlay."""
    paths = []
    rows = int(h / step) + 2
    cols = int(w / step) + 2
    for j in range(rows):
        for i in range(cols):
            cx = i * step + (step / 2 if j % 2 else 0)
            cy = j * step * 0.5 * 2
            paths.append(poly(star8(cx, cy, step * 0.32)))
    stroke_attr = 'url(#%s)' % grad if grad else stroke
    return '<path d="%s" fill="none" stroke="%s" stroke-opacity="%s" stroke-width="%s"/>' % (
        ' '.join(paths), stroke_attr, op, f(step * 0.012))


def icon_background(size=1024, uid='bg'):
    c = size / 2
    return (
        '<defs>'
        '<linearGradient id="%s_lin" gradientUnits="userSpaceOnUse" x1="0" y1="0" x2="%s" y2="%s">'
        '<stop offset="0" stop-color="#1E9264"/><stop offset="0.5" stop-color="#11683F"/>'
        '<stop offset="1" stop-color="#083520"/></linearGradient>'
        '<radialGradient id="%s_glow" gradientUnits="userSpaceOnUse" cx="%s" cy="%s" r="%s">'
        '<stop offset="0" stop-color="#7FE0B0" stop-opacity="0.28"/>'
        '<stop offset="1" stop-color="#7FE0B0" stop-opacity="0"/></radialGradient>'
        '</defs>'
        '<rect width="%s" height="%s" fill="url(#%s_lin)"/>'
        '%s'
        '<rect width="%s" height="%s" fill="url(#%s_glow)"/>'
    ) % (uid, size, size, uid, f(c), f(c * 0.9), f(size * 0.55), size, size, uid,
         rings(c, c, size), size, size, uid)


def rings(cx, cy, size):
    out = ''
    for k, op in [(0.47, 0.11), (0.58, 0.075), (0.70, 0.05), (0.83, 0.035), (0.97, 0.02)]:
        out += '<path d="%s" fill="none" stroke="%s" stroke-opacity="%s" stroke-width="%s"/>' % (
            poly(star8(cx, cy, size * k, rot=-90 + 22.5)), GOLD_HI, op, f(size * 0.004))
    return out


def svg(w, h, body, defs=''):
    return ('<svg xmlns="http://www.w3.org/2000/svg" width="%s" height="%s" viewBox="0 0 %s %s">'
            '<defs>%s</defs>%s</svg>\n') % (w, h, w, h, defs, body)


def write(name, content):
    with open(os.path.join(OUT, name), 'w') as fh:
        fh.write(content)


def build_icons():
    S = 1024
    # Full iOS / legacy icon
    d, e = emblem(S / 2, S / 2, 370, 'i')
    write('icon.svg', svg(S, S, icon_background(S) + e, d))
    # Adaptive background (no emblem)
    write('icon_adaptive_background.svg', svg(S, S, icon_background(S)))
    # Adaptive foreground: emblem inside the 66% safe zone
    d, e = emblem(S / 2, S / 2, 250, 'f')
    write('icon_adaptive_foreground.svg', svg(S, S, e, d))
    # Monochrome (Android 13 themed icons): single colour + cut-outs
    cx = cy = S / 2
    R = 250
    body = poly(star8(cx, cy, R)) + ' ' + poly(circle_pts(cx, cy, 0.56 * R))
    mono = '<path d="%s" fill="#FFFFFF" fill-rule="evenodd"/>' % body
    mono += medallion(cx, cy, R, '#FFFFFF')
    write('icon_monochrome.svg', svg(S, S, mono))


def build_splash_emblems():
    # Native splash (legacy Android + iOS): drawn at 4x -> 120 logical px
    d, e = emblem(240, 240, 220, 's', disk_fill='#0A3A23')
    write('splash_emblem.svg', svg(480, 480, e, d))
    # Android 12+: 1152 canvas, visible circle 768; emblem diameter 576 (=120dp)
    d, e = emblem(576, 576, 264, 'a', disk_fill='#0A3A23')
    write('splash_android12.svg', svg(1152, 1152, e, d))


def onion_dome(cx, base, w, h):
    hw = w / 2
    top = base - h
    return ('M%s %s C%s %s %s %s %s %s C%s %s %s %s %s %s '
            'C%s %s %s %s %s %s C%s %s %s %s %s %s Z') % tuple(map(f, (
        cx - hw * 0.78, base,
        cx - hw * 1.12, base - h * 0.32, cx - hw * 0.95, base - h * 0.70, cx - hw * 0.42, base - h * 0.84,
        cx - hw * 0.14, base - h * 0.91, cx - hw * 0.03, base - h * 0.95, cx, top,
        cx + hw * 0.03, base - h * 0.95, cx + hw * 0.14, base - h * 0.91, cx + hw * 0.42, base - h * 0.84,
        cx + hw * 0.95, base - h * 0.70, cx + hw * 1.12, base - h * 0.32, cx + hw * 0.78, base)))


def finial(cx, top, h, col):
    s = '<rect x="%s" y="%s" width="%s" height="%s" fill="%s"/>' % (f(cx - h * 0.04), f(top - h), f(h * 0.08), f(h), col)
    s += '<circle cx="%s" cy="%s" r="%s" fill="%s"/>' % (f(cx), f(top - h * 0.45), f(h * 0.12), col)
    s += '<path d="%s" fill="%s"/>' % (poly(crescent(cx, top - h - h * 0.18, h * 0.2, cx + h * 0.08, top - h - h * 0.26, h * 0.17, 120)), col)
    return s


def minaret(cx, base, top, w, col):
    s = ''
    s += '<rect x="%s" y="%s" width="%s" height="%s" fill="%s"/>' % (f(cx - w / 2), f(top), f(w), f(base - top), col)
    for by in (top + (base - top) * 0.18, top + (base - top) * 0.46):
        s += '<rect x="%s" y="%s" width="%s" height="%s" rx="%s" fill="%s"/>' % (
            f(cx - w * 0.85), f(by), f(w * 1.7), f(w * 0.32), f(w * 0.1), col)
        s += '<path d="%s" fill="%s"/>' % (poly([(cx - w * 0.85, by + w * 0.32), (cx + w * 0.85, by + w * 0.32), (cx + w / 2, by + w * 0.62), (cx - w / 2, by + w * 0.62)]), col)
    # cone cap
    s += '<path d="%s" fill="%s"/>' % (poly([(cx - w * 0.62, top + 1), (cx + w * 0.62, top + 1), (cx, top - w * 2.6)]), col)
    s += finial(cx, top - w * 2.6, w * 1.4, col)
    return s


def arch_window(x, y, w, h, col, op):
    r = w / 2
    d = 'M%s %s L%s %s A%s %s 0 0 1 %s %s L%s %s Z' % tuple(map(f, (x, y + h, x, y + r, r, r, x + w, y + r, x + w, y + h)))
    return '<path d="%s" fill="%s" fill-opacity="%s"/>' % (d, col, op)


def build_splash_illustration():
    W, H = 360, 400
    rnd = random.Random(7)
    defs = (
        '<linearGradient id="sky" x1="0" y1="0" x2="0" y2="400" gradientUnits="userSpaceOnUse">'
        '<stop offset="0" stop-color="#0A3A23"/><stop offset="0.55" stop-color="#0E4A2D"/>'
        '<stop offset="1" stop-color="#1B6340"/></linearGradient>'
        '<radialGradient id="dawn" gradientUnits="userSpaceOnUse" cx="180" cy="350" r="230">'
        '<stop offset="0" stop-color="#F2CF7A" stop-opacity="0.55"/>'
        '<stop offset="0.45" stop-color="#D4A843" stop-opacity="0.18"/>'
        '<stop offset="1" stop-color="#D4A843" stop-opacity="0"/></radialGradient>'
        '<linearGradient id="pat" x1="0" y1="40" x2="0" y2="340" gradientUnits="userSpaceOnUse">'
        '<stop offset="0" stop-color="#F0D78C" stop-opacity="0"/>'
        '<stop offset="0.5" stop-color="#F0D78C" stop-opacity="1"/>'
        '<stop offset="1" stop-color="#F0D78C" stop-opacity="0"/></linearGradient>'
        '<radialGradient id="halo" gradientUnits="userSpaceOnUse" cx="252" cy="152" r="52">'
        '<stop offset="0" stop-color="#F6E3A1" stop-opacity="0.35"/>'
        '<stop offset="1" stop-color="#F6E3A1" stop-opacity="0"/></radialGradient>'
        '<linearGradient id="far" x1="0" y1="250" x2="0" y2="400" gradientUnits="userSpaceOnUse">'
        '<stop offset="0" stop-color="#145234"/><stop offset="1" stop-color="#0D3D26"/></linearGradient>'
        + gold_defs('mg', 236, 136, 268, 168)
    )
    b = []
    b.append('<rect width="%s" height="%s" fill="url(#sky)"/>' % (W, H))
    b.append('<rect width="%s" height="%s" fill="url(#dawn)"/>' % (W, H))
    b.append(lattice(W, H, 52, None, 0.08, grad='pat'))
    # stars
    for _ in range(46):
        x, y = rnd.uniform(6, W - 6), rnd.uniform(8, 230)
        if math.hypot(x - 252, y - 152) < 30:
            continue
        r = rnd.choice([0.5, 0.6, 0.7, 0.8, 1.0, 1.2])
        b.append('<circle cx="%s" cy="%s" r="%s" fill="#FFF4D2" fill-opacity="%s"/>' % (f(x), f(y), f(r), f(rnd.uniform(0.35, 0.9))))
    for (x, y, s) in [(64, 48, 5), (118, 118, 3.5), (210, 34, 4), (330, 160, 3.2), (30, 170, 3)]:
        sp = [(x, y - s), (x + s * 0.22, y - s * 0.22), (x + s, y), (x + s * 0.22, y + s * 0.22),
              (x, y + s), (x - s * 0.22, y + s * 0.22), (x - s, y), (x - s * 0.22, y - s * 0.22)]
        b.append('<path d="%s" fill="#FFF4D2" fill-opacity="0.9"/>' % poly(sp))
    # crescent moon
    b.append('<circle cx="252" cy="152" r="52" fill="url(#halo)"/>')
    b.append('<path d="%s" fill="url(#mg)"/>' % poly(crescent(252, 152, 15, 259, 146.5, 13)))
    # distant skyline
    far = '#0F4A2E'
    fb = ['<g fill="url(#far)">']
    fb.append('<rect x="0" y="318" width="360" height="82"/>')
    for (cx, base, w, h) in [(28, 322, 40, 36), (104, 316, 30, 30), (258, 316, 30, 30), (336, 322, 42, 38)]:
        fb.append('<path d="%s"/>' % onion_dome(cx, base, w, h))
        fb.append('<rect x="%s" y="%s" width="%s" height="%s"/>' % (f(cx - w * 0.42), f(base), f(w * 0.84), 90))
    for mx, mt in [(8, 250), (352, 246)]:
        fb.append('<rect x="%s" y="%s" width="6" height="%s"/>' % (mx - 3, mt, 400 - mt))
        fb.append('<path d="%s"/>' % poly([(mx - 4, mt + 1), (mx + 4, mt + 1), (mx, mt - 14)]))
    fb.append('</g>')
    b.append(''.join(fb))
    # main mosque
    col = '#06261A'
    m = []
    m.append(minaret(64, 400, 196, 13, col))
    m.append(minaret(296, 400, 196, 13, col))
    m.append('<rect x="92" y="300" width="176" height="100" fill="%s"/>' % col)
    m.append('<rect x="138" y="278" width="84" height="26" fill="%s"/>' % col)  # drum
    m.append('<rect x="134" y="272" width="92" height="7" rx="2" fill="%s"/>' % col)  # cornice
    m.append('<path d="%s" fill="%s"/>' % (onion_dome(180, 274, 100, 100), col))
    m.append(finial(180, 174, 20, col))
    for cx in (114, 246):
        m.append('<rect x="%s" y="292" width="40" height="12" fill="%s"/>' % (cx - 20, col))
        m.append('<path d="%s" fill="%s"/>' % (onion_dome(cx, 294, 40, 40), col))
        m.append(finial(cx, 254, 10, col))
    # parapet crenellation
    for x in range(94, 266, 8):
        m.append('<path d="%s" fill="%s"/>' % (poly([(x, 301), (x + 6, 301), (x + 3, 295)]), col))
    # lit windows
    lit = '#F3D27A'
    for cx in (152, 168, 192, 208):
        m.append(arch_window(cx - 4, 286, 8, 14, lit, 0.8))
    for cx in (108, 130, 230, 252):
        m.append(arch_window(cx - 5, 322, 10, 20, lit, 0.75))
    m.append(arch_window(166, 326, 28, 62, lit, 0.85))   # grand portal
    m.append(arch_window(171, 332, 18, 56, '#FFF1C4', 0.45))
    for cx in (64, 296):
        m.append(arch_window(cx - 2.5, 300, 5, 12, lit, 0.8))
        m.append(arch_window(cx - 2.5, 236, 5, 10, lit, 0.7))
    b.append(''.join(m))
    # ground
    b.append('<rect x="0" y="388" width="360" height="12" fill="#041D13"/>')
    b.append('<rect x="0" y="368" width="360" height="22" fill="%s" fill-opacity="0.0"/>' % col)
    write('splash_illustration.svg', svg(W, H, ''.join(b), defs))


if __name__ == '__main__':
    build_icons()
    build_splash_emblems()
    build_splash_illustration()
    print('ok')
