"""Bake four registered exposures of each native contact effect using Inkscape."""

from pathlib import Path
import subprocess
import tempfile


OUTPUT = Path(__file__).resolve().parents[1] / "godot/assets/effects/contact-ink/contacts.png"
CELL = 256
# Each tile uses a 128-unit drawing grid. Contact is always at (64,64).
PALETTES = {
    "blunt": ("#472834", "#e57541", "#ffc670", "#fff7d9"),
    "cut": ("#512a3b", "#da6052", "#ffbe84", "#fff5de"),
    "pierce": ("#333747", "#c68152", "#ffd08a", "#fffbe1"),
    "counter": ("#512436", "#d74946", "#ffa751", "#fff7d9"),
    "block": ("#223c62", "#437dc0", "#98e3ff", "#f0ffff"),
    "faultless": ("#194654", "#36a78e", "#9affd5", "#f0fff3"),
    "guard_break": ("#37344c", "#6483b4", "#ffd078", "#fff2c9"),
}


def path(curve, fill, edge=None, width=1):
    stroke = f' stroke="{edge}" stroke-width="{width}" stroke-linejoin="round"' if edge else ""
    return f'<path d="{curve}" fill="{fill}"{stroke}/>'


def group(shapes, transform):
    return f'<g transform="{transform}">{"".join(shapes)}</g>'


# Profile of a single tapered brush mark. Its long edge bows before the tip.
def quill(start, length, width, angle, fill, outline=None):
    shape = path(
        f"M0,0 Q{length*.22:.2f},{-width*.55:.2f} {length*.46:.2f},{-width:.2f}"
        f" L{length:.2f},{-width*.28:.2f} Q{length*.38:.2f},{width*.34:.2f} 0,0Z",
        fill, outline, .65,
    )
    return group([shape], f"rotate({angle}) translate({start} 0)")


# Angles and lengths describe the ink rhythm of each strike in facing-right space.
STROKES = {
    "blunt": [(-54, 39, 5), (-20, 47, 7), (12, 30, 5), (41, 39, 4), (81, 19, 3), (-132, 18, 2.8)],
    "cut": [(-53, 57, 4.8), (-43, 34, 2.6), (126, 48, 3.8), (142, 25, 2.4), (15, 19, 2.4)],
    "pierce": [(-5, 60, 4.2), (-19, 37, 3.2), (11, 46, 3.3), (29, 25, 2.6), (167, 25, 2.1)],
    "counter": [(-59, 57, 7), (-23, 61, 7), (10, 36, 3.6), (44, 53, 5), (121, 33, 4), (-143, 40, 4.6)],
}
CORES = {
    "blunt": "M-12,-7 -5,-5 -6,-13 1,-7 12,-19 8,-7 24,-10 10,0 19,7 6,4 9,15 -2,7 -10,11 -6,3 -16,2 -6,-1Z",
    "cut": "M-22,25 -5,2 -13,-3 -3,-3 6,-16 4,-6 23,-25 10,-3 16,1 5,2 -3,14 -2,6Z",
    "pierce": "M-23,2 -8,-2 -14,-7 0,-4 11,-11 8,-5 29,-3 10,2 14,7 2,4 -7,10 -5,4Z",
    "counter": "M-27,-17 -7,-7 -10,-23 0,-11 12,-26 8,-8 30,-13 14,0 29,13 8,5 6,23 -3,9 -17,17 -10,4 -29,0 -9,-3Z",
}


def strike(name, key):
    ink, shadow, mid, light = PALETTES[name]
    result = []
    for index, (angle, reach, width) in enumerate(STROKES[name]):
        start = [2, 9, reach*.49, reach*.85][key]
        length = reach * [.65, .82, .42, .15][key]
        w = width * [1, .93, .65, .38][key]
        if key == 3 and index % 2: continue
        result.append(quill(start, length, w, angle, mid if index%2==0 else shadow, ink))
        if key < 3:
            result.append(quill(start+length*.22, length*.74, w*.38, angle, light))
    if key < 2:
        for index in (0, 2):
            angle, reach, width = STROKES[name][index]
            result.append(quill(reach * (.75 + .12 * key), 5 + index, width * .42,
                                angle + 8, mid, ink))
        core = CORES[name]
        result.append(group([path(core, shadow, ink, 1.9)], "scale(1)" if key==0 else "scale(.68)"))
        result.append(group([path(core, light)], "scale(.70)" if key==0 else "scale(.45)"))
        if name in ("blunt","counter"):
            # Interrupted compression arc leaves an open window onto the striking hand.
            rim = path("M-11,-22 Q9,-29 22,-13 Q11,-23 -2,-20Z M20,12 Q13,23 1,22 Q12,19 20,12Z", mid, ink, .65)
            result.append(group([rim], "scale(.79)" if key==0 else "scale(1.21)"))
    return result


def guard_rim(top, belly, thickness, fill, edge):
    return path(
        f"M{top*.42:.2f},{-top} Q{belly-top*.18:.2f},{-top*.57:.2f} {belly},0 "
        f"Q{belly-top*.12:.2f},{top*.46:.2f} {top*.48:.2f},{top} "
        f"Q{belly+thickness},{top*.48:.2f} {belly+thickness},0 "
        f"Q{belly+thickness},{-top*.43:.2f} {top*.42:.2f},{-top}Z",fill,edge,.9)


def defense(name, key):
    ink, shadow, mid, light = PALETTES[name]
    fd = name == "faultless"
    result = []
    if key < 3:
        height = ([45,55,48] if fd else [33,43,36])[key]
        bend = [0,4,8][key]
        if fd:
            result.append(guard_rim(height+4,bend+8,3.2,shadow,ink))
        result.append(guard_rim(height,bend,[6,4.2,2.1][key],mid,ink))
        result.append(guard_rim(height*.72,bend+.8,1.6,light,None))
    # Sparks are thrown back along the guard face, on the attacker's side.
    for i,angle in enumerate([-138, -104, 130, 161]):
        if key==3 and i%2: continue
        result.append(quill([1,7,18,29][key],[15,20,12,5][key]*(1 if i%2==0 else .68),
                            [2.6,2.4,1.7,.9][key],angle,light if i%2==0 else mid,ink))
    if key < 2:
        result.append(path("M-12,-1 -3,-2 0,-9 2,-4 1,0 3,4 1,10 -2,3 -8,4 -5,1Z",light,ink,1))
    # Defensive sheets are authored in the defender's facing convention.
    return [group(result,"scale(-1 1)")]


def fracture(key):
    ink, blue, amber, light = PALETTES["guard_break"]
    result = []
    for angle, distance, tilt in [(-77,25,-13),(-35,35,22),(18,24,-23),(63,33,8),(113,23,33)]:
        r = distance * [.35,.72,1.15,1.65][key]
        shape = path("M-6,-10 6,-6 4,3 -1,10 -4,2Z",blue,ink,1.2)
        facet = path("M-6,-10 6,-6 -2,-2Z", "#c3eaff")
        size = [1,.93,.69,.37][key]
        result.append(group([shape,facet],f"rotate({angle}) translate({r} 0) rotate({tilt+key*17}) scale({size})"))
    if key<3:
        result.append(group([path("M-15,-26 2,-9 -2,-3 18,18 2,6 4,14 -10,0 -5,-4Z",amber,ink,1),
                             path("M-10,-19 0,-8 -2,-4 11,11 -6,-3 -4,-7Z",light)],f"scale({[1,1.2,.55][key]})"))
    return result


def main():
    tiles = []
    for row,name in enumerate(PALETTES):
        for key in range(4):
            if name in STROKES: shapes = strike(name,key)
            elif name=="guard_break": shapes = fracture(key)
            else: shapes = defense(name,key)
            tiles.append(group(shapes,f"translate({64+128*key} {64+128*row})"))
    width,height = 4*CELL,len(PALETTES)*CELL
    svg = f'<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="{height}" viewBox="0 0 {width//2} {height//2}">{"".join(tiles)}</svg>'
    with tempfile.TemporaryDirectory() as folder:
        source=Path(folder)/"contacts.svg"
        source.write_text(svg)
        subprocess.run(["inkscape",str(source),"--export-filename="+str(OUTPUT)],check=True)


if __name__=="__main__":
    main()
