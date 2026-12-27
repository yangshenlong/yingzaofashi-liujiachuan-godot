"""Offline stock and cutting schedule for the Puzuo drawing lesson.

Use Python 3.12, manifold3d 4.0.0 and NumPy. The checked-in mesh cache is
sufficient at runtime. Axes in fen: X outwards, Y up, Z along the facade.
No external scene, texture or Blender installation is needed to rebuild.
"""
from __future__ import annotations

import argparse
from dataclasses import dataclass
from pathlib import Path
from itertools import combinations
import json

import manifold3d as md
import numpy as np

M = md.Manifold
OUT = Path(__file__).resolve().parents[1] / "project/assets/joinery.json"
PITCH, LIFT, DEPTH = 30, 21, 137
# Read from the transverse section, from the base to the top. The centre
# timber on the top row is a position-based interpretation of the drawing.
ROWS = [
    ["泥道栱"], ["瓜子栱", "慢栱", "瓜子栱"],
    ["令栱", "慢栱", "柱头枋", "慢栱", "令栱"],
    ["算桯枋", "罗汉枋", "压槽枋", "罗汉枋", "橑檐枋"],
]
ARMS = {"泥道栱": (62, 4, 3.5), "瓜子栱": (62, 4, 4),
        "慢栱": (92, 4, 3), "令栱": (72, 5, 4)}


@dataclass
class Member:
    title: str
    kind: str
    pivot: tuple
    solid: M
    row: int = 0
    col: int = 0

    @property
    def step(self):
        return {"gong": 1, "fang": 1, "dou": 2, "cap": 4}.get(self.kind, 3)


def block(x0, x1, y0, y1, z0=-5, z1=5):
    assert x1 > x0 and y1 > y0 and z1 > z0
    return M.cube((x1-x0, y1-y0, z1-z0)).translate((x0, y0, z0))


def profile(points, near=-5, far=5, transverse=False):
    """Extrude an XY (or ZY) profile. Accept either winding."""
    p = np.asarray(points, dtype=np.float64)
    if np.sum(p[:, 0] * (np.roll(p[:, 1], -1) - np.roll(p[:, 1], 1))) < 0:
        p = p[::-1]
    section = md.CrossSection(p)
    assert section.area() > 0
    part = section.extrude(far-near).translate((0, 0, near))
    return part.mirror((1, 0, -1)) if transverse else part


def together(*bodies):
    return M.batch_boolean(bodies, md.OpType.Add)


def minus(body, *cutters):
    return M.batch_boolean([body, *cutters], md.OpType.Subtract)


def rolls(end, y, n=4, length=4):
    # Progressively shorter, steeper facets, leaving 6 above the 9-fen roll.
    return [(end - length*n + length*i*(2*n+1-i)/(n+1),
             y + 9*i*(i+1)/(n*(n+1))) for i in range(n+1)]


def reflected(points):
    return [(-x, y) for x, y in reversed(points)]


def arm(name, x, y):
    span, n, step = ARMS[name]
    r = span/2
    end = rolls(r, y, n, step)
    seats = [(r, y+15), (r-13, y+15), (r-15, y+12),
             (10, y+12), (8, y+15)]
    path = reflected(end) + end + seats + reflected(seats)
    stock = profile(path, x-5, x+5, True)
    # At the first outer bay the rising ang needs the bottom of this slow
    # arm. Preserve its central bridge instead of cutting through both faces.
    stop = 12 if (x, y) == (30, 42) else 5
    return stock - block(x-6, x+6, y+stop, y+17, -4, 4)


def cross_members():
    result = []
    for row, names in enumerate(ROWS):
        for i, name in enumerate(names):
            col = i - len(names)//2
            x, y = PITCH*col, LIFT*row
            if name in ARMS:
                kind, body = "gong", arm(name, x, y)
            else:
                kind = "fang"
                if name == "压槽枋":
                    y = 75.5
                    path = [(-10.5, y), (10.5, y), (10.5, 96.5), (-10.5, 96.5)]
                else:
                    hi = y + (30 if name == "橑檐枋" else 15)
                    path = [(x-5, y), (x+5, y), (x+5, hi-(5 if name == "橑檐枋" else 0)), (x-5, hi)]
                body = profile(path, -DEPTH/2, DEPTH/2)
                if name == "柱头枋":
                    body -= block(-6, 6, 47, 59, -4, 4)
            height = body.bounding_box()[4]
            pivot = (x, (y+height)/2, 0)
            result.append(Member(name, kind, pivot, body, row, col))
    return result


def bearing(name, col, row, z=0):
    # 32x32, 16x18, 16x16 and 14x16. Interlocking dou have four ears.
    x, y = col*PITCH, row*LIFT
    scale = 2 if name == "栌枓" else 1
    a, b = {"栌枓": (16, 16), "交互枓": (8, 9), "齐心枓": (8, 8), "散枓": (7, 8)}[name]
    s = scale

    def cheek(h):
        side = [(h-2*s, -6*s), (h-1.82*s, -4.87*s), (h-1.43*s, -3.84*s),
                (h-.82*s, -2.86*s), (h, -2*s), (h, 4*s)]
        return reflected(side)+side

    stock = profile(cheek(a), -18, 18) ^ profile(cheek(b), -18, 18, True)
    stock -= block(-5, 5, 0, 10, -18, 18)
    if name in ("栌枓", "交互枓"):
        stock -= block(-18, 18, 0, 10)
    return Member(name, "dou", (x, y-3*s, z), stock.translate((x, y, z)), row, col)


def bearings(cross):
    pieces = [bearing("栌枓", 0, 0)]
    for row in (1, 2, 3):
        for col in range(-min(row, 2), min(row, 2)+1):
            if (col, row) != (0, 3):
                pieces.append(bearing("交互枓" if row < 3 else "齐心枓", col, row))
    for piece in cross:
        if piece.kind == "gong":
            for sign in (1, -1):
                z = sign*(ARMS[piece.title][0]/2-6)
                pieces.append(bearing("散枓", piece.col, piece.row+1, z))
    return pieces


def lap(body, x, y, half=5):
    # Vol. 4: shoulder below, narrow cheek above. Combined with each
    # transverse 8x10 upper mortise, this leaves the interlocking tongue.
    body -= block(x-half, x+half, y-1, y+5, -6, 6)
    for a, b in [(-6, -4), (4, 6)]:
        body -= block(x-5, x+5, y+5, y+15, a, b)
    return body


def first_arm():
    end = rolls(36, 0)
    top = [(36, 15), (24, 15), (23.75, 16.52), (23.06, 17.89), (22, 19), (22, 21)]
    return lap(profile(reflected(end)+end+top+reflected(top)), 0, 0, 10)


def soffit(x):
    # Nominal draft, measured angle ~19.45 degrees. This is not a universal
    # Song slope. Matched faces are cut from this same equation.
    return 45.5-.353*x


def crown(x):
    return soffit(x)+15.75


def second_arm():
    # The inner arm and outer huatouzi are ONE stock (vol. 17), ending
    # nine fen beyond the outer edge of the 16-wide bearing. Two rolls.
    tip = [(38, 21), (39, 21), (40.65, 21.19), (42.03, 21.89), (43, 23),
           (44.53, 23.37), (45.85, 24.37), (46.7, 25.94), (47, 27.6),
           (47, soffit(47)), (10, 42)]
    path = reflected(rolls(66, 21)) + tip + [(-52, 42), (-52, 40),
            (-53.06, 38.89), (-53.75, 37.52), (-54, 36), (-66, 36)]
    body = profile(path)
    for x in (-30, 0, 30):
        body = lap(body, x, 21)
    return body


def descending_arm():
    # Level seat 54..66 at Y36, radiused lip, rounded 23-fen point.
    # Mill the angled bearing and the matching sloping socket together.
    toe_y = soffit(83)
    path = [(-63, soffit(-63)), (-63, 78), ((61.25-78)/.353, 78),
            (52, crown(52)), (52, 40), (52.82, 39.14), (53.43, 38.16),
            (53.82, 37.13), (54, 36), (66, 36), (67.3, 35.9),
            (68.3, 35.48), (69.75, 32.35), (71.5, 29.46), (73.7, 26.58),
            (76.4, 23.64), (79.55, 20.78), (83, toe_y+2), (83, toe_y)]
    stock = profile(path)
    key = profile([(12, soffit(12)+.45), (20, soffit(20)+.45),
                   (19, soffit(19)-1.8), (13, soffit(13)-1.8)], -4, 4)
    stock += key
    # Small shoulders keep a strip of bearing beneath the inclined housing.
    for x, y in [(-30, 57), (30, 36)]:
        stock -= block(x-9, x-3, y-6, y+2.35, -6, 6)
    return stock - block(25, 35, 50, 58, -6, 6)


def shuatou():
    # Cut both halves by the ang after shaping the shoulders. The facets of
    # the end and the diagonal plan chamfers meet at the projecting point.
    end = [(77, 42), (81, 44), (85, 55.75), (82.6, 57),
           (66, 57), (65.5, 59.04), (64.1, 60.8), (63.7, 63)]
    stock = profile(end+reflected(end))
    for sign in (-1, 1):
        for side in (-1, 1):
            cut = profile([(80, 5), (86, 1.4), (87, 1.4), (87, 7), (80, 7)], -68, -40)
            stock -= cut.rotate((90, 0, 0)).scale((sign, 1, side))
    for x in (-60, -30, 0, 60):
        stock = lap(stock, x, 42)
    return stock


def lining():
    # Vols. 5 & 17: a 90-fen member ending on the ang back and extending
    # forward to the eave beam. The 3-fen stub fits a blind mortise.
    body = block(-32, 55, 63, 78) + block(55, 58, 67, 74, -3, 3)
    body -= block(-36, -25, 75.5, 80, -6, 6)
    body = lap(body, 30, 63)
    return body


def boards():
    # Two level planks + two inclined planks, fitted in one operation.
    sloped = [(5, 57), (25, 78), (25, 79.5), (3.65, 57)]
    outlines = [[(-65, 78), (-25, 78), (-25, 79.5), (-65, 79.5)],
                reflected(sloped), sloped, [(25, 78), (55, 78), (55, 79.5), (25, 79.5)]]
    return together(*(profile(p, -DEPTH/2, DEPTH/2) for p in outlines))

def assemble():
    cross = cross_members()
    dou = bearings(cross)
    # Only the centre-line dou can meet the longitudinal members.
    supports = [p.solid for p in dou if p.pivot[2] == 0]
    hua = minus(first_arm(), *supports)
    ang = descending_arm()
    # Use the keyed transverse laps wherever there is standard stock.
    # Scribe the lower face of the outer slow arm to the angled timber.
    for i in [2, 3, 5, 6]:
        ang -= cross[i].solid
    for i in [7, 9, 10]:
        cross[i].solid -= ang
    for b in dou:
        if b.pivot[2] == 0:
            b.solid -= ang
    supports = [p.solid for p in dou if p.pivot[2] == 0]
    nose = minus(second_arm(), ang, *supports)
    # The inner half stops against the post beam. Remove the isolated
    # offcut beyond that shoulder, beneath the ang (X=5..9.92).
    shua = minus(shuatou(), block(-5, 10, 41, 47, -6, 6), ang, *supports, *(m.solid for m in cross[4:9]))
    chen = minus(lining(), ang, *supports)
    # Housings cut with the actual mating part. No slot through the back
    # of the eave beam. Retain an upper bridge at the inward luohan fang.
    for i in [10, 11, 12, 13]:
        cross[i].solid -= chen
    cap = minus(boards(), ang, shua, chen, *(m.solid for m in cross))
    longitudinal = [
        Member("华栱", "hua", (15, 10, 0), hua),
        Member("衬枋头", "chen", (42, 71, 0), chen),
        Member("华头子", "nose", (40, 25, 0), nose),
        Member("下昂", "ang", (60, 30, 0), ang),
        Member("耍头", "shua", (76, 50, 0), shua),
        Member("盖斗板", "cap", (15, 68, 10), cap),
    ]
    # Retain the teaching axes (X,Y) even where a notch now occupies
    # the centre plane. Move the grab point into the adjacent cheek in Z.
    for part in cross:
        part.pivot = (*part.pivot[:2], 7.0)
    for part in dou:
        if part.pivot in ((30, 39, 0), (-30, 60, 0)):
            part.pivot = (*part.pivot[:2], 6.25)
    return cross+dou+longitudinal



def check(catalogue):
    assert [sum(p.step == k for p in catalogue) for k in range(5)] == [0, 14, 29, 5, 1]
    solids = [p.solid for p in catalogue]
    for i, p in enumerate(catalogue):
        assert p.solid.status() == md.Error.NoError and p.solid.volume() > 1, p
        assert len(p.solid.decompose()) == (2 if p.kind in ("shua", "cap") else 1), (i, p)
        x, y, z = p.pivot
        local = block(x-.1, x+.1, y-.1, y+.1, z-.1, z+.1)
        assert (local ^ p.solid).volume() > .00799, ("empty anchor", i, p.pivot)
    contacts = set()
    for (i, a), (j, b) in combinations(enumerate(solids), 2):
        if a.min_gap(b, .01) > 1e-6:
            continue
        overlap = (a ^ b).volume()
        assert abs(overlap) < 1e-5, (i, j, overlap)
        contacts.add((i, j))
    assert set(range(49)) == {i for pair in contacts for i in pair}
    # The drawing can only be complete with these specific bearing contacts.
    for pair in [(0, 43), (1, 45), (2, 45), (3, 45), (4, 47), (8, 47),
                 (22, 46), (45, 46), (44, 46), (44, 47), (46, 47),
                 (11, 44), (13, 44), (44, 48), (12, 44)]:
        assert pair in contacts, ("disconnected joint", pair)
    assert (22, 45) not in contacts
    # Solid and void probes are volumetric. A painted line or subtracting
    # the notch from *both* sides cannot pass these checks.
    def occupies(member, probe, full):
        ratio = (solids[member] ^ probe).volume()/probe.volume()
        assert abs(ratio-int(full)) < 1e-5, (member, ratio, full)

    def fit(male, female, probe):
        occupies(male, probe, True)
        occupies(female, probe, False)

    fit(43, 0, block(-4.99, 4.99, 5.01, 14.99, -3.99, 3.99))
    fit(0, 43, block(-4.99, 4.99, .01, 4.99))
    fit(0, 43, block(-4.99, 4.99, 5.01, 14.99, 4.01, 4.99))
    occupies(43, block(-9.99, 9.99, .01, 4.99), False)
    occupies(43, block(10.01, 10.2, .01, 4.99), True)
    fit(46, 45, block(15.1, 15.9, 39.05, 39.45, -3.9, 3.9))
    fit(45, 46, block(15.1, 15.9, 39.05, 39.45, 4.1, 4.9))
    fit(46, 22, block(54, 66, 35.9, 36))
    fit(22, 46, block(54, 66, 36, 36.1))
    fit(44, 13, block(55, 58, 67, 74, -3, 3))
    fit(13, 44, block(58, 65, 67, 74, -3, 3))
    assert abs(solids[44].bounding_box()[3]-solids[44].bounding_box()[0]-90) < 1e-5
    print("SOLIDS", len(solids), "PAIRS", len(solids)*(len(solids)-1)//2,
          "CONTACTS", len(contacts), "OVERLAPS 0")


def flat(values, places=5):
    return [int(x) if x == int(x) else float(x)
            for x in np.round(np.asarray(values, dtype=float).ravel(), places)]


def encode(p):
    # Store indexed geometry and the projection of the *same* final solid.
    # Godot reconstructs hard normals, edge ink and pick triangles on load.
    body = p.solid.as_original().simplify(1e-5)
    mesh = body.to_mesh64()
    vertices, faces = mesh.vert_properties[:, :3], mesh.tri_verts
    v = np.round(vertices, 5).astype(np.float32)
    triangles = v[faces]
    normals = np.cross(triangles[:, 1]-triangles[:, 0], triangles[:, 2]-triangles[:, 0])
    assert np.min(np.linalg.norm(normals, axis=1)) > 1e-5
    assert len(np.unique(v, axis=0)) == len(v)
    # The open centre between the two halved ends and between the pairs of
    # boards is significant. Never join them with an artificial bridge.
    # The sloping key is recessed behind the cheek of the huatouzi.
    # Suppress that hidden line in the conventional fixed side drawing.
    visible = body
    if p.kind == "ang":
        visible = body - profile([(10, soffit(10)), (22, soffit(22)), (22, 28), (10, 28)], -6, 6)
    outlines = visible.project().simplify(.015).to_polygons()
    assert len(outlines) == (2 if p.kind in ("cap", "shua") else 1)
    return dict(name=p.title, kind=p.kind, row=p.row, col=p.col, step=p.step,
                pivot=p.pivot, bounds=flat(body.bounding_box()),
                profiles=[flat(path, 4) for path in sorted(outlines, key=lambda t: min(t[:, 0]))],
                vertices=flat(vertices), faces=faces.ravel().tolist())


def main():
    args = argparse.ArgumentParser(description=__doc__)
    args.add_argument("--check", action="store_true", help="verify the cache without writing")
    check_only = args.parse_args().check
    if not __debug__:
        raise RuntimeError("Run without Python optimization; checks use assertions")
    catalogue = assemble()
    check(catalogue)
    data = [encode(p) for p in catalogue]
    text = "[\n"+",\n".join(json.dumps(p, ensure_ascii=False, separators=(",", ":"))
                              for p in data)+"\n]\n"
    if check_only:
        if OUT.read_text("utf-8") != text:
            raise SystemExit("Cache differs from cutting schedule. Regenerate and inspect the diff.")
    else:
        OUT.write_text(text, "utf-8", newline="\n")
    print("JOINERY_OK", len(data), "members", sum(len(p["faces"])//3 for p in data), "triangles")


if __name__ == "__main__":
    main()
