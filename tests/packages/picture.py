"""picture.py: the times of popular.py as a picture (SVG): how many packages take how long to build with cabal and GHC, and with fhc, on one logarithmic scale."""
import math

WIDTH, LEFT, RIGHT, TOP, ROW, BARS, BIN = 860, 168, 24, 62, 78, 52, 1 / 8
STYLE = '''text { font: 12px system-ui, -apple-system, "Segoe UI", Helvetica, Arial, sans-serif; fill: #666666 }
.title { font-size: 15px; font-weight: 600; fill: #191919 } .name { font-size: 13px; fill: #191919 } .group { font-size: 13px; font-weight: 600; fill: #191919 }
.label { paint-order: stroke; stroke: #ffffff; stroke-width: 5 } .surface { fill: #ffffff } .grid { stroke: #e7e7e7 } .axis { stroke: #c2c2c2 } .half { stroke: #666666; stroke-width: 1.5; stroke-dasharray: 6 4 } .fhc { fill: #257de0 } .cabal { fill: #949494 }
@media (prefers-color-scheme: dark) { text { fill: #9c9c9c } .title, .name, .group { fill: #efefef } .label { stroke: #191919 } .surface { fill: #191919 } .grid { stroke: #303030 } .axis { stroke: #474747 }
.half { stroke: #9c9c9c } .fhc { fill: #338ced } .cabal { fill: #7d7d7d } }'''


def picture(title, groups, said):
    """`groups` has for each kind of build its name and the seconds of all packages, for cabal and for fhc. `said` puts a time into words."""
    rows = [(kind, name, who, values) for kind, both in groups for (name, who), values in zip((('cabal with GHC', 'cabal'), ('fhc', 'fhc')), both)]
    every = [v for *_, values in rows for v in values]
    low, high = math.floor(math.log10(min(every)) / BIN) * BIN, math.ceil(math.log10(max(every)) / BIN + 1e-9) * BIN
    across = lambda exponent: LEFT + (exponent - low) / (high - low) * (WIDTH - LEFT - RIGHT)
    bins = round((high - low) / BIN)
    counts = [[sum(min(int((math.log10(v) - low) / BIN), bins - 1) == i for v in values) for i in range(bins)] for *_, values in rows]
    most = max(map(max, counts))
    step = max(s for s in (1, 2, 5, 10, 20, 50, 100, 200, 500, 1000) if s == 1 or most / s >= 1.5)
    y, last, lines, marks = TOP, None, [], []
    for (kind, name, who, values), count in zip(rows, counts):
        if kind != last: y += 26; marks.append(f'<text class="group" x="16" y="{y - 6}">{kind}</text>'); last = kind
        base = y + ROW - 6
        for n in range(step, most + 1, step):
            at = base - n / most * BARS
            lines.append(f'<path class="grid" d="M{LEFT} {at:.1f}H{WIDTH - RIGHT}"/>')
            marks.append(f'<text x="{LEFT - 8}" y="{at + 4:.1f}" text-anchor="end">{n:,}</text>')
        marks.append(f'<text class="name" x="16" y="{base - 4}">{name}</text>')
        for i, n in enumerate(count):
            if not n: continue
            # A gap of two pixels between bars, and round corners where the bar ends
            x, w, h = across(low + i * BIN) + 1, (WIDTH - LEFT - RIGHT) / bins - 2, max(1, n / most * BARS)
            r = min(4, h, w / 2)
            marks.append(f'<path class="{who}" d="M{x:.1f} {base}v{r - h:.1f}q0 {-r:.1f} {r:.1f} {-r:.1f}h{w - 2 * r:.1f}q{r:.1f} 0 {r:.1f} {r:.1f}v{h - r:.1f}z"/>')
        half = sorted(values)[(len(values) - 1) // 2]
        x = across(math.log10(half))
        marks.append(f'<path class="half" d="M{x:.1f} {base}V{base - BARS - 16}"/><text class="label" x="{x + 6:.1f}" y="{base - BARS - 7}">half take less than {said(half)}</text>')
        lines.append(f'<path class="axis" d="M{LEFT} {base}H{WIDTH - RIGHT}"/>')
        y += ROW
    for e in range(math.ceil(low - 1e-9), math.floor(high + 1e-9) + 1):
        lines.append(f'<path class="grid" d="M{across(e):.1f} {TOP + 26}V{y - 6}"/>')
        marks.append(f'<text x="{across(e):.1f}" y="{y + 12}" text-anchor="middle">{10.0 ** e:g} s</text>')
    height = y + 26
    return '\n'.join([f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {WIDTH} {height}" width="{WIDTH}" height="{height}" role="img">', f'<title>{title}</title>', f'<style>{STYLE}</style>',
                      f'<rect class="surface" width="{WIDTH}" height="{height}"/>', f'<text class="title" x="16" y="28">{title}</text>',
                      '<text x="16" y="48">How many packages take how long. Each step on the scale is ten times as long as the one before.</text>', *lines, *marks, '</svg>', ''])
