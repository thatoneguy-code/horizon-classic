#!/usr/bin/env python3
"""Big .glb environment -> Oculus Go friendly .glb: transforms baked, normals dropped (the app draws unshaded), optional
UV-aware decimation to a triangle budget, textures shrunk (the biggest few keep 1024, the rest 512), real cut-out
transparency kept as glTF alphaMode MASK.  Then import the result in the Godot 3.2.2 editor and run
tools/optimize_environment.gd (or convert_environment.gd) to get the .scn.
usage: glb_prep.py in.glb out.glb [triangle_budget] [n_big_textures] [big_px] [small_px]
Personal-use conversion of assets the developer supplied."""
import io, json, struct, sys
import numpy as np
from PIL import Image

src, dst = sys.argv[1], sys.argv[2]
BUDGET = int(sys.argv[3]) if len(sys.argv) > 3 else 10**9
NBIG = int(sys.argv[4]) if len(sys.argv) > 4 else 8
BIGPX = int(sys.argv[5]) if len(sys.argv) > 5 else 1024
SMALLPX = int(sys.argv[6]) if len(sys.argv) > 6 else 512

raw = open(src, "rb").read()
jl, = struct.unpack("<I", raw[12:16])
j = json.loads(raw[20:20 + jl])
bl, = struct.unpack("<I", raw[20 + jl:24 + jl])
buf = raw[28 + jl:28 + jl + bl]
acc, bvs = j["accessors"], j["bufferViews"]
CT = {5126: "<f4", 5123: "<u2", 5125: "<u4", 5121: "u1", 5122: "<i2", 5120: "i1"}
NC = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}

def get(ai):
    a = acc[ai]; bv = bvs[a["bufferView"]]
    n = NC[a["type"]]; dt = np.dtype(CT[a["componentType"]])
    off = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
    stride = bv.get("byteStride", 0)
    if stride and stride != dt.itemsize * n:
        r = np.frombuffer(buf, dtype=np.uint8, count=stride * a["count"], offset=off).reshape(a["count"], stride)
        return np.frombuffer(r[:, :dt.itemsize * n].tobytes(), dtype=dt).reshape(a["count"], n).astype(np.float64 if dt.kind == "f" else np.int64)
    return np.frombuffer(buf, dtype=dt, count=a["count"] * n, offset=off).reshape(a["count"], n).copy()

def local(n):
    if "matrix" in n:
        return np.array(n["matrix"], dtype=np.float64).reshape(4, 4).T
    T = np.eye(4); R = np.eye(4); S = np.eye(4)
    if "translation" in n: T[:3, 3] = n["translation"]
    if "scale" in n: S[0, 0], S[1, 1], S[2, 2] = n["scale"]
    if "rotation" in n:
        x, y, z, w = n["rotation"]
        R[:3, :3] = [[1-2*(y*y+z*z), 2*(x*y-z*w), 2*(x*z+y*w)], [2*(x*y+z*w), 1-2*(x*x+z*z), 2*(y*z-x*w)], [2*(x*z-y*w), 2*(y*z+x*w), 1-2*(x*x+y*y)]]
    return T @ R @ S

nodes = j["nodes"]; world = {}
def walk(i, parent):
    world[i] = parent @ local(nodes[i])
    for c in nodes[i].get("children", []): walk(c, world[i])
for r in j["scenes"][j.get("scene", 0)]["nodes"]: walk(r, np.eye(4))

# ---- textures: decide sizes by original pixel count
def image_bytes(ii):
    bv = bvs[j["images"][ii]["bufferView"]]
    return buf[bv.get("byteOffset", 0): bv.get("byteOffset", 0) + bv["byteLength"]]
sizes = {}
for ii in range(len(j["images"])):
    with Image.open(io.BytesIO(image_bytes(ii))) as im:
        sizes[ii] = im.size
order = sorted(sizes, key=lambda i: -sizes[i][0] * sizes[i][1])
big = set(order[:NBIG])
out_img = {}   # image index -> (png bytes, has_alpha_cutout)
for ii in range(len(j["images"])):
    im = Image.open(io.BytesIO(image_bytes(ii))); im.load()
    px = BIGPX if ii in big else SMALLPX
    if max(im.size) > px:
        s = px / max(im.size)
        im = im.resize((max(1, int(im.size[0] * s)), max(1, int(im.size[1] * s))), Image.LANCZOS)
    cut = False
    if im.mode in ("RGBA", "LA", "P"):
        im = im.convert("RGBA")
        a = np.array(im)[..., 3]
        cut = (a < 128).mean() > 0.005
        # soft picture (fog, glow): a hard cut-out turns it into flat blobs, so it stays a real alpha blend
        if cut and ((a >= 10) & (a <= 245)).mean() >= 0.25: cut = "blend"
        if not cut and a.min() > 250: im = im.convert("RGB")
    else:
        im = im.convert("RGB")
    b = io.BytesIO(); im.save(b, "PNG", optimize=True)
    out_img[ii] = (b.getvalue(), cut)
    print(f"image {ii}: {sizes[ii]} -> {im.size} {cut if cut else ''} {len(b.getvalue())//1024} KB")

def tex_img(mi):
    m = j["materials"][mi]
    bc = m.get("pbrMetallicRoughness", {}).get("baseColorTexture")
    if bc is None: return None
    return j["textures"][bc["index"]]["source"]

# ---- meshes
import os
# DROP_MAT: regex on the material name; matching meshes are left out (Oceanarium's sea life is "vertex animation texture"
# data: the base-colour slot holds animation data, not colour, so it can only be drawn as magenta shards, and it can't animate here)
import re
DROP_MAT = os.environ.get("DROP_MAT", "")
dropped = 0
prims = []
tot_in = 0
for ni, n in enumerate(nodes):
    if "mesh" not in n: continue
    for p in j["meshes"][n["mesh"]]["primitives"]:
        if DROP_MAT and re.search(DROP_MAT, j["materials"][p.get("material", 0)].get("name", "")):
            dropped += len(get(p["indices"])) // 3 if "indices" in p else 0
            continue
        at = p["attributes"]
        V = get(at["POSITION"]).astype(np.float64)
        UV = get(at["TEXCOORD_0"]).astype(np.float64) if "TEXCOORD_0" in at else np.zeros((len(V), 2))
        F = get(p["indices"]).reshape(-1, 3).astype(np.int64) if "indices" in p else np.arange(len(V)).reshape(-1, 3)
        V = (world[ni] @ np.c_[V, np.ones(len(V))].T).T[:, :3]
        tot_in += len(F)
        prims.append([n.get("name", f"n{ni}"), V, F, UV, tex_img(p.get("material", 0))])
print("triangles in", tot_in, "(dropped by DROP_MAT:", dropped, ")")

# Stage YX.1: decimation with meshoptimizer's attribute-aware simplifier. The old pymeshlab path fell back to a geometry-only
# collapse whenever the texture-aware one could not reach the target (baked atlas meshes are all UV seams), and that fallback
# kept each surviving vertex's own UV, so collapsed seams smeared textures: black patches, shards, stretched streaks.
# meshoptimizer only ever keeps ORIGINAL vertices (with their own UVs) and treats seams as seams, so textures stay put. It stops
# at an error limit instead of wrecking a mesh: a mesh that can't reach its target keeps the extra triangles.
import ctypes
import meshoptimizer.simplifier as _mos
# (the pip wrapper's simplify_with_attributes() fails on its float arguments, so the C function is called directly)
_mo_f = _mos.lib.meshopt_simplifyWithAttributes
_mo_f.restype = ctypes.c_size_t
_mo_f.argtypes = [ctypes.c_void_p, ctypes.c_void_p, ctypes.c_size_t, ctypes.c_void_p, ctypes.c_size_t, ctypes.c_size_t,
                  ctypes.c_void_p, ctypes.c_size_t, ctypes.c_void_p, ctypes.c_size_t, ctypes.c_void_p, ctypes.c_size_t,
                  ctypes.c_float, ctypes.c_uint, ctypes.c_void_p]
UVW = float(os.environ.get("UV_WEIGHT", "1.0"))
ERR = float(os.environ.get("SIMP_ERROR", "0.08"))
# ERR_ABS (metres): the biggest distance a surface may move. meshoptimizer wants it relative to the mesh extent, so a
# 150 m environment mesh with the default 8 % limit could shift walls by 12 m (Crystal Atrium's bent balconies).
ERR_ABS = float(os.environ.get("ERR_ABS", "0"))
SIMP_OPTS = int(os.environ.get("SIMP_OPTS", "8"))   # meshopt_Simplify* option bits (8 = prune tiny islands, 32 = permissive seams)
def _decimate(V, F, UV, keep):
    target = max(300, int(len(F) * keep))
    if len(F) <= 400 or keep >= 0.99: return V, F, UV
    used, inv = np.unique(F.ravel(), return_inverse=True)
    Vc = np.ascontiguousarray(V[used], dtype=np.float32)
    Uc = np.ascontiguousarray(UV[used], dtype=np.float32)
    Fc = np.ascontiguousarray(inv.reshape(-1, 3), dtype=np.uint32).ravel()
    w = np.array([UVW, UVW], dtype=np.float32)
    err = ERR
    if ERR_ABS > 0:
        extent = float(max(np.ptp(Vc[:, 0]), np.ptp(Vc[:, 1]), np.ptp(Vc[:, 2]), 1e-6))
        err = min(ERR, max(1e-5, ERR_ABS / extent))
    dst = np.zeros(len(Fc), dtype=np.uint32)
    res = ctypes.c_float(0)
    n = _mo_f(dst.ctypes.data, Fc.ctypes.data, len(Fc), Vc.ctypes.data, len(Vc), Vc.strides[0], Uc.ctypes.data, Uc.strides[0],
              w.ctypes.data, 2, None, target * 3, err, SIMP_OPTS, ctypes.addressof(res))
    F2 = dst[:n].reshape(-1, 3).astype(np.int64)
    u2, inv2 = np.unique(F2.ravel(), return_inverse=True)
    return Vc[u2].astype(np.float64), inv2.reshape(-1, 3), Uc[u2].astype(np.float64)


# pymeshlab can segfault on odd meshes (Crystal Atrium did): every decimation runs in a forked child, and a mesh whose
# child dies is kept whole instead of taking the whole conversion down
import pickle, os as _os
def decimate(V, F, UV, keep):
    if len(F) <= 400 or keep >= 0.99:
        return V, F, UV
    r, w = _os.pipe()
    pid = _os.fork()
    if pid == 0:
        try:
            _os.close(r)
            out = pickle.dumps(_decimate(V, F, UV, keep), protocol=4)
            with _os.fdopen(w, "wb") as fw:
                fw.write(out)
            _os._exit(0)
        except BaseException:
            _os._exit(3)
    _os.close(w)
    with _os.fdopen(r, "rb") as fr:
        data = fr.read()
    _, status = _os.waitpid(pid, 0)
    if status != 0 or not data:
        print("  decimation crashed (status %d): mesh of %d triangles kept whole" % (status, len(F)))
        return V, F, UV
    return pickle.loads(data)

# Stage YX: the spot where the viewer stands (the glTF origin) must keep its floor. Decimating a big floor can leave a
# hole right under the spawn (Winter Lodge had no floor at (0,0) after the first conversion). So every near-horizontal
# triangle whose box reaches within SPAWN_R metres of the origin and that lies within the floor band (SPAWN_Y0..SPAWN_Y1)
# is copied through untouched; walls, furniture and everything else are decimated as usual.
import os
SPAWN_R = float(os.environ.get("SPAWN_R", "9"))
# meshes under 3000 triangles are reduced at most to this fraction (scenes made of hundreds of small props need lower)
SMALLKEEP = float(os.environ.get("SMALLKEEP", "0.7"))
SPAWN_Y0 = float(os.environ.get("SPAWN_Y0", "-0.3"))
SPAWN_Y1 = float(os.environ.get("SPAWN_Y1", "0.3"))
def protected_mask(V, F):
    T = V[F]                                   # (n, 3, 3)
    lo = T.min(axis=1)
    hi = T.max(axis=1)
    # nearest point of the triangle's box to the origin, horizontally
    dx = np.where(lo[:, 0] > 0, lo[:, 0], np.where(hi[:, 0] < 0, hi[:, 0], 0.0))
    dz = np.where(lo[:, 2] > 0, lo[:, 2], np.where(hi[:, 2] < 0, hi[:, 2], 0.0))
    near = np.hypot(dx, dz) <= SPAWN_R
    flat = (lo[:, 1] >= SPAWN_Y0) & (hi[:, 1] <= SPAWN_Y1)
    return near & flat
prot_total = sum(int(protected_mask(pr[1], pr[2]).sum()) for pr in prims)
print("protected triangles near the spawn", prot_total)
keep = min(1.0, max(BUDGET - prot_total, 1) / max(tot_in - prot_total, 1))
print("keep ratio", round(keep, 3))
# Stage YX.1: adaptive error. Start with a near-lossless 1 cm limit (ERR_ABS, default 0.01 m) and raise it step by step
# (x2.5) only until the result fits TRI_CAP (default 200000), so every environment keeps as much of its original
# geometry as the cap allows instead of every mesh being squeezed by the same fixed percentage.
TRI_CAP = int(os.environ.get("TRI_CAP", "200000"))
srcs = [(pr[1], pr[2], pr[3]) for pr in prims]
masks = [protected_mask(pr[1], pr[2]) for pr in prims]
ea = ERR_ABS if ERR_ABS > 0 else 0.01
# (error limit in metres, UV-seam weight). The first rungs keep UV seams locked (textures never smear); the later rungs
# (an earlier version also relaxed the seam weight; it removed almost nothing and risked smearing, so it was dropped).
# Option 8 (prune) also drops disconnected fragments smaller than the error limit. The first rung that fits the cap wins;
# if none does, the smallest result is used.
# LADDER_X (YZ.7): comma list of multipliers for maps that need more rungs, e.g. LADDER_X=1,2.5,6,15,30
LADDER = [(ea * float(x), UVW) for x in os.environ.get("LADDER_X", "1,2.5,6").split(",")]
best = None
for attempt, (ea, uvw_now) in enumerate(LADDER):
    ERR_ABS = ea
    UVW = uvw_now
    res = []
    tot_out = 0
    for pr, (Vo, Fo, UVo), pm in zip(prims, srcs, masks):
        Fp, Fr = Fo[pm], Fo[~pm]
        k = keep if len(Fr) >= 3000 else max(keep, SMALLKEEP)
        if len(Fr) > 0:
            V2, F2, UV2 = decimate(Vo, Fr, UVo, k)
        else:
            V2, F2, UV2 = Vo[:0], Fr, UVo[:0]
        if len(Fp) > 0:
            used, inv = np.unique(Fp.ravel(), return_inverse=True)
            Fp2 = inv.reshape(-1, 3) + len(V2)
            V2 = np.vstack([V2, Vo[used]]) if len(V2) else Vo[used]
            UV2 = np.vstack([UV2, UVo[used]]) if len(UV2) else UVo[used]
            F2 = np.vstack([F2, Fp2]) if len(F2) else Fp2
        tot_out += len(F2)
        res.append((V2, F2, UV2, len(Fp)))
    print("error limit %.3f m, UV weight %.1f -> %d triangles (cap %d)" % (ea, uvw_now, tot_out, TRI_CAP))
    if best is None or tot_out < best[0]:
        best = (tot_out, res, ea, uvw_now)
    if tot_out <= TRI_CAP:
        break
tot_out, res, ea, uvw_now = best
for pr, (V2, F2, UV2, nprot) in zip(prims, res):
    print(f"  {pr[0][:40]:40s} {len(pr[2]):6d} -> {len(F2):6d}  (kept whole near spawn: {nprot})")
    pr[1], pr[2], pr[3] = V2, F2, UV2
print("error limit used (m):", round(ea, 3), "UV weight used:", uvw_now)
print("triangles out", tot_out)

# ---- write one GLB
bin_data = bytearray(); bviews = []; accs = []; meshes = []; mats = []; images = []; textures = []; nodes_out = []
tex_index = {}; mat_index = {}
def add_view(b, target=None):
    off = len(bin_data); bin_data.extend(b)
    while len(bin_data) % 4: bin_data.append(0)
    d = {"buffer": 0, "byteOffset": off, "byteLength": len(b)}
    if target: d["target"] = target
    bviews.append(d); return len(bviews) - 1
for name, V, F, UV, ii in prims:
    if len(F) == 0 or len(V) == 0:
        continue        # pruned away completely (only fragments smaller than the error limit)
    V = V.astype("<f4"); UV = UV.astype("<f4"); idx = F.astype("<u4").ravel()
    ap = len(accs); accs.append({"bufferView": add_view(V.tobytes(), 34962), "componentType": 5126, "count": len(V), "type": "VEC3", "min": V.min(0).tolist(), "max": V.max(0).tolist()})
    au = len(accs); accs.append({"bufferView": add_view(UV.tobytes(), 34962), "componentType": 5126, "count": len(UV), "type": "VEC2"})
    ax = len(accs); accs.append({"bufferView": add_view(idx.tobytes(), 34963), "componentType": 5125, "count": len(idx), "type": "SCALAR"})
    if ii is not None and ii not in tex_index:
        images.append({"bufferView": add_view(out_img[ii][0]), "mimeType": "image/png"})
        textures.append({"source": len(images) - 1}); tex_index[ii] = len(textures) - 1
    if ii not in mat_index:
        d = {"name": "m%d" % len(mats), "doubleSided": True, "pbrMetallicRoughness": {"metallicFactor": 0, "roughnessFactor": 1}}
        if ii is not None:
            d["pbrMetallicRoughness"]["baseColorTexture"] = {"index": tex_index[ii]}
            if out_img[ii][1] == "blend": d["alphaMode"] = "BLEND"
            elif out_img[ii][1]: d["alphaMode"] = "MASK"; d["alphaCutoff"] = 0.5
        mats.append(d); mat_index[ii] = len(mats) - 1
    meshes.append({"name": name, "primitives": [{"attributes": {"POSITION": ap, "TEXCOORD_0": au}, "indices": ax, "material": mat_index[ii]}]})
    nodes_out.append({"name": name, "mesh": len(meshes) - 1})
g = {"asset": {"version": "2.0", "generator": "oldui-go glb_prep"}, "scene": 0, "scenes": [{"nodes": list(range(len(nodes_out)))}], "nodes": nodes_out,
     "meshes": meshes, "materials": mats, "textures": textures, "images": images, "accessors": accs, "bufferViews": bviews, "buffers": [{"byteLength": len(bin_data)}]}
js = json.dumps(g, separators=(",", ":")).encode()
while len(js) % 4: js += b" "
bd = bytes(bin_data)
out = struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(js) + 8 + len(bd)) + struct.pack("<II", len(js), 0x4E4F534A) + js + struct.pack("<II", len(bd), 0x004E4942) + bd
open(dst, "wb").write(out)
print("wrote", dst, len(out) // 1048576, "MB")
