#!/usr/bin/env python3
"""生成三种丧尸 GLB（低多边形，贴合 Kenney 方块风）：walker / runner / brute"""
import struct, json, math, os

VERTS = None

def _xf(v, pivot, rx, rz):
    x, y, z = v
    x -= pivot[0]; y -= pivot[1]; z -= pivot[2]
    if rx:
        c, s = math.cos(rx), math.sin(rx)
        y, z = y * c - z * s, y * s + z * c
    if rz:
        c, s = math.cos(rz), math.sin(rz)
        x, y = x * c - y * s, x * s + y * c
    return (x + pivot[0], y + pivot[1], z + pivot[2])

def add_box(P, I, mat, c, s, pivot=None, rx=0.0, rz=0.0):
    """c=中心, s=尺寸"""
    cx, cy, cz = c; sx, sy, sz = s
    hx, hy, hz = sx / 2, sy / 2, sz / 2
    base = len(P[mat])
    corners = [
        (cx - hx, cy - hy, cz - hz), (cx + hx, cy - hy, cz - hz),
        (cx + hx, cy - hy, cz + hz), (cx - hx, cy - hy, cz + hz),
        (cx - hx, cy + hy, cz - hz), (cx + hx, cy + hy, cz - hz),
        (cx + hx, cy + hy, cz + hz), (cx - hx, cy + hy, cz + hz),
    ]
    if pivot and (rx or rz):
        corners = [_xf(v, pivot, rx, rz) for v in corners]
    P[mat].extend(corners)
    faces = [(0,1,2,3),(4,6,5,7),(0,4,5,1),(1,5,6,2),(2,6,7,3),(3,7,4,0)]
    for f in faces:
        a,b,c2,d = [base + k for k in f]
        if (f[0],f[1],f[2],f[3]) in [(4,6,5,7),(0,4,5,1),(1,5,6,2),(2,6,7,3),(3,7,4,0)]:
            idx = [a,b,c2, a,c2,d]
        else:
            idx = [a,c2,b, a,d,c2]
        I[mat].extend(idx)

def build(name, cfg):
    P = {}; I = {}
    mats_n = len(cfg["materials"])
    for k in range(mats_n): P[k] = []; I[k] = []

    def B(mat, c, s, pivot=None, rx=0.0, rz=0.0):
        add_box(P, I, mat, c, s, pivot, rx, rz)

    skin, cloth, dark, eye = 0, 1, 2, 3
    h = cfg["h"]; w = cfg["w"]; lean = cfg["lean"]

    # 腿
    for sx in (-1, 1):
        B(cloth, (sx * w * 0.16, h * 0.36, 0.0), (w * 0.18, h * 0.36, w * 0.2))
        B(dark, (sx * w * 0.16, h * 0.06, 0.05), (w * 0.2, h * 0.1, w * 0.28))
    # 胯
    B(cloth, (0, h * 0.56, 0.0), (w * 0.5, h * 0.14, w * 0.3))
    # 躯干（前倾）
    B(cloth, (0, h * 0.74, 0.0), (w * 0.56, h * 0.28, w * 0.34), pivot=(0, h * 0.56, 0), rx=lean)
    # 破衣服条
    B(dark, (0, h * 0.63, w * 0.17), (w * 0.5, h * 0.08, 0.06))
    # 头
    hx = h * 0.92
    B(skin, (0, hx, w * 0.1), (w * 0.22, h * 0.16, w * 0.24), pivot=(0, h * 0.86, 0), rx=lean)
    # 下巴
    B(dark, (0, hx - h * 0.09, w * 0.2), (w * 0.16, h * 0.03, w * 0.1))
    # 眼睛
    for sx in (-1, 1):
        B(eye, (sx * w * 0.07, hx + h * 0.03, w * 0.21), (w * 0.06, h * 0.03, 0.03))
    # 手臂前伸
    for sx in (-1, 1):
        B(skin, (sx * w * 0.36, h * 0.72, w * 0.18), (w * 0.16, h * 0.26, w * 0.18),
          pivot=(sx * w * 0.3, h * 0.8, 0), rx=math.radians(52))
        B(skin, (sx * w * 0.36, h * 0.6, w * 0.44), (w * 0.14, h * 0.2, w * 0.16))
        B(dark, (sx * w * 0.36, h * 0.53, w * 0.55), (w * 0.15, h * 0.07, w * 0.14))
    # 肩
    for sx in (-1, 1):
        B(cloth, (sx * w * 0.3, h * 0.86, 0.0), (w * 0.2, h * 0.08, w * 0.26))

    # ---- 写 GLB ----
    buf = bytearray(); accessors = []; views = []
    prims = []
    for m in range(mats_n):
        if not P[m]: continue
        pts = P[m]
        # 法线（按三角面累加）
        nrm = [[0.0, 0.0, 0.0] for _ in pts]
        for t in range(0, len(I[m]), 3):
            a, b, c2 = I[m][t:t+3]
            pa, pb, pc = pts[a], pts[b], pts[c2]
            u = [pb[k]-pa[k] for k in range(3)]
            v = [pc[k]-pa[k] for k in range(3)]
            n = [u[1]*v[2]-u[2]*v[1], u[2]*v[0]-u[0]*v[2], u[0]*v[1]-u[1]*v[0]]
            for k in range(3):
                nrm[a][k] += n[k]; nrm[b][k] += n[k]; nrm[c2][k] += n[k]
        for n in nrm:
            l = math.sqrt(sum(x*x for x in n)) or 1.0
            for k in range(3): n[k] /= l
        pv = len(buf)
        for p in pts: buf += struct.pack('<fff', *p)
        pacc = len(accessors)
        accessors.append({"bufferView": len(views), "componentType": 5126, "count": len(pts), "type": "VEC3",
                          "min": [min(p[i] for p in pts) for i in range(3)], "max": [max(p[i] for p in pts) for i in range(3)]})
        views.append({"buffer": 0, "byteOffset": pv, "byteLength": len(pts) * 12})
        nv = len(buf)
        for n in nrm: buf += struct.pack('<fff', *n)
        views.append({"buffer": 0, "byteOffset": nv, "byteLength": len(nrm) * 12})
        nacc = len(accessors)
        accessors.append({"bufferView": len(views) - 1, "componentType": 5126, "count": len(nrm), "type": "VEC3"})
        # 索引
        iv = len(buf)
        idx = I[m]
        buf += struct.pack('<%dH' % len(idx), *idx)
        views.append({"buffer": 0, "byteOffset": iv, "byteLength": len(idx) * 2})
        iacc = len(accessors)
        accessors.append({"bufferView": len(views) - 1, "componentType": 5123, "count": len(idx), "type": "SCALAR"})
        prims.append({"attributes": {"POSITION": pacc, "NORMAL": nacc}, "indices": iacc, "material": m})

    materials = []
    for md in cfg["materials"]:
        materials.append({"name": md["name"], "pbrMetallicRoughness": {
            "baseColorFactor": md["color"], "metallicFactor": 0.0, "roughnessFactor": 0.85}})

    js = {
        "asset": {"version": "2.0", "generator": "deadblock-zombie-gen"},
        "scene": 0, "scenes": [{"nodes": [0]}],
        "nodes": [{"mesh": 0, "name": name}],
        "meshes": [{"name": name, "primitives": prims}],
        "materials": materials,
        "accessors": accessors,
        "bufferViews": views,
        "buffers": [{"byteLength": len(buf)}],
    }
    jsb = json.dumps(js, separators=(',', ':')).encode()
    pad = (4 - len(jsb) % 4) % 4
    jsb += b' ' * pad
    bb = bytes(buf)
    pad2 = (4 - len(bb) % 4) % 4
    bb += b'\x00' * pad2
    total = 12 + 8 + len(jsb) + 8 + len(bb)
    out = bytearray()
    out += b'glTF' + struct.pack('<II', 2, total)
    out += struct.pack('<II', len(jsb), 0x4E4F534A) + jsb
    out += struct.pack('<II', len(bb), 0x004E4942) + bb
    path = os.path.join(os.path.dirname(__file__), "models", "zombies", name + ".glb")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    open(path, 'wb').write(out)
    print("wrote", path, len(out))


SKIN = [0.42, 0.62, 0.38, 1.0]
CLOTH = [0.24, 0.26, 0.24, 1.0]
DARK = [0.12, 0.13, 0.12, 1.0]
EYE = [1.0, 0.32, 0.24, 1.0]

build("zombie_walker", {"h": 1.78, "w": 1.0, "lean": math.radians(-10),
                        "materials": [{"name": "skin", "color": SKIN}, {"name": "cloth", "color": CLOTH},
                                      {"name": "dark", "color": DARK}, {"name": "eye", "color": EYE}]})
build("zombie_runner", {"h": 1.72, "w": 0.84, "lean": math.radians(-24),
                       "materials": [{"name": "skin", "color": [0.5, 0.66, 0.4, 1.0]}, {"name": "cloth", "color": [0.3, 0.22, 0.18, 1.0]},
                                     {"name": "dark", "color": DARK}, {"name": "eye", "color": EYE}]})
build("zombie_brute", {"h": 2.45, "w": 1.6, "lean": math.radians(-6),
                      "materials": [{"name": "skin", "color": [0.36, 0.5, 0.34, 1.0]}, {"name": "cloth", "color": [0.18, 0.2, 0.2, 1.0]},
                                    {"name": "dark", "color": DARK}, {"name": "eye", "color": [1.0, 0.2, 0.1, 1.0]}]})
