#!/usr/bin/env python3
"""Classic Home .ovrscene (glTF + ASTC KTX) -> Oculus Go friendly glTF: static (no skins/animations),
decimated with UV-aware quadric collapse, textures shrunk. Personal-use conversion of an asset you own."""
import json, struct, sys, os, io, numpy as np
from PIL import Image
import texture2ddecoder, pymeshlab

SRC = sys.argv[1]            # folder with models.gltf, buffer.bin, *.ktx
OUT = sys.argv[2]            # output folder
KEEP = float(sys.argv[3]) if len(sys.argv) > 3 else 0.4
BIG, SMALL = 1024, 512
os.makedirs(OUT, exist_ok=True)
j = json.load(open(f"{SRC}/models.gltf"))
buf = open(f"{SRC}/buffer.bin", "rb").read()
acc, bvs = j["accessors"], j["bufferViews"]
CT = {5126: "<f4", 5123: "<u2", 5125: "<u4", 5121: "u1", 5122: "<i2", 5120: "i1"}
NC = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}

def get(ai):
    a = acc[ai]; bv = bvs[a["bufferView"]]
    n = NC[a["type"]]; dt = np.dtype(CT[a["componentType"]])
    off = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
    stride = bv.get("byteStride", 0)
    if stride and stride != dt.itemsize * n:
        raw = np.frombuffer(buf, dtype=np.uint8, count=stride * a["count"], offset=off).reshape(a["count"], stride)
        return np.frombuffer(raw[:, : dt.itemsize * n].tobytes(), dtype=dt).reshape(a["count"], n).astype(np.float64 if dt.kind == "f" else np.int64)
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

nodes = j["nodes"]
world = {}
def walk(i, parent):
    world[i] = parent @ local(nodes[i])
    for c in nodes[i].get("children", []): walk(c, world[i])
for r in j["scenes"][j.get("scene", 0)]["nodes"]: walk(r, np.eye(4))

# ---- textures
tex_img = {}
def tex_file(ti):
    return j["images"][j["textures"][ti]["source"]]["uri"]
def convert_texture(name, size):
    p = f"{OUT}/{os.path.splitext(name)[0]}.png"
    if os.path.exists(p): return os.path.basename(p)
    d = open(f"{SRC}/{name}", "rb").read()
    e, gt, gts, gf, gif, gbf, w, h, dd, na, nf, nm, kv = struct.unpack("<13I", d[12:64])
    fmt = {0x93b0: (4,4), 0x93b1: (5,4), 0x93b2: (5,5), 0x93b3: (6,5), 0x93b4: (6,6), 0x93b5: (8,5), 0x93b6: (8,6), 0x93b7: (8,8)}[gif if gif in (0x93b0,0x93b1,0x93b2,0x93b3,0x93b4,0x93b5,0x93b6,0x93b7) else gif - 0x20 if gif - 0x20 in (0x93b0,0x93b1,0x93b2,0x93b3,0x93b4,0x93b5,0x93b6,0x93b7) else gif]
    off = 64 + kv; size0, = struct.unpack("<I", d[off:off+4]); data = d[off+4: off+4+size0]
    raw = texture2ddecoder.decode_astc(data, w, h, fmt[0], fmt[1])   # BGRA
    im = Image.frombytes("RGBA", (w, h), raw, "raw", "BGRA")
    if max(w, h) > size: im = im.resize((size, size * h // w), Image.LANCZOS)
    has_alpha = np.array(im)[..., 3].min() < 250
    if not has_alpha: im = im.convert("RGB")
    im.save(p, optimize=True)
    return os.path.basename(p)

big_names = ("architecture", "floor", "lounge", "dining", "sidearea", "gardenarea", "DMP_Main", "patio_r", "patio_l_main")
mat_tex = {}
for mi, m in enumerate(j["materials"]):
    bc = m.get("pbrMetallicRoughness", {}).get("baseColorTexture")
    if bc is None: continue
    nm = tex_file(bc["index"])
    size = BIG if any(nm.startswith(b) for b in big_names) else SMALL
    mat_tex[mi] = convert_texture(nm, size)
print("textures", sorted(set(mat_tex.values())))

# ---- meshes: bake to world, rest-pose skinning, decimate
out_prims = []   # (name, V, F, UV, tex)
tot_in = tot_out = 0
for ni, n in enumerate(nodes):
    if "mesh" not in n: continue
    m = j["meshes"][n["mesh"]]
    for pi, p in enumerate(m["primitives"]):
        at = p["attributes"]
        V = get(at["POSITION"]).astype(np.float64)
        UV = get(at["TEXCOORD_0"]).astype(np.float64)
        F = get(p["indices"]).reshape(-1, 3).astype(np.int64) if "indices" in p else np.arange(len(V)).reshape(-1, 3)
        if "skin" in n and "JOINTS_0" in at:
            sk = j["skins"][n["skin"]]
            ibm = get(sk["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1)
            J = get(at["JOINTS_0"]).astype(int); W = get(at["WEIGHTS_0"]).astype(np.float64)
            Vh = np.c_[V, np.ones(len(V))]
            res = np.zeros((len(V), 3))
            for k in range(4):
                mats = np.array([world[sk["joints"][jj]] @ ibm[jj] for jj in range(len(sk["joints"]))])
                res += W[:, k:k+1] * np.einsum("nij,nj->ni", mats[J[:, k]], Vh)[:, :3]
            V = res
        else:
            V = (world[ni] @ np.c_[V, np.ones(len(V))].T).T[:, :3]
        tot_in += len(F)
        mat = p.get("material", 0)
        out_prims.append([m.get("name", f"m{ni}"), V, F, UV, mat_tex.get(mat), mat])

def decimate(V, F, UV, keep):
    target = max(200, int(len(F) * keep))
    if len(F) <= 400 or keep >= 0.99: return V, F, UV
    # split vertices by uv so seams stay seams: use wedge tex coords
    ms = pymeshlab.MeshSet()
    mesh = pymeshlab.Mesh(vertex_matrix=V, face_matrix=F.astype(np.int32), v_tex_coords_matrix=UV)
    ms.add_mesh(mesh)
    ms.apply_filter("compute_texcoord_transfer_vertex_to_wedge")
    try:
        ms.meshing_decimation_quadric_edge_collapse_with_texture(targetfacenum=target, qualitythr=0.5, extratcoordw=1.0, preserveboundary=True, boundaryweight=2.0, preservenormal=True, optimalplacement=True)
    except Exception as ex:
        print("  decimate failed", ex); return V, F, UV
    m2 = ms.current_mesh()
    V2 = m2.vertex_matrix(); F2 = m2.face_matrix(); wt2 = m2.wedge_tex_coord_matrix()
    # weld wedge UVs back to per-vertex arrays
    key = {}; nv = []; nu = []; nf = np.zeros_like(F2)
    for fi in range(len(F2)):
        for k in range(3):
            vi = F2[fi, k]; u = wt2[fi * 3 + k]
            kk = (vi, round(u[0], 5), round(u[1], 5))
            if kk not in key:
                key[kk] = len(nv); nv.append(V2[vi]); nu.append(u)
            nf[fi, k] = key[kk]
    return np.array(nv), nf, np.array(nu)

final = []
for name, V, F, UV, tex, mat in out_prims:
    keep = KEEP
    if "palm" in name.lower() or "frond" in name.lower(): keep = KEEP * 0.6
    if len(F) < 3000: keep = max(KEEP, 0.7)
    V2, F2, UV2 = decimate(V, F, UV, keep)
    tot_out += len(F2)
    final.append((name, V2, F2, UV2, tex, mat))
    print(f"{name[:44]:44s} {len(F):6d} -> {len(F2):6d}")
print("TOTAL", tot_in, "->", tot_out)

# ---- write simple glTF (separate .bin, png textures)
bin_data = bytearray(); bviews = []; accs = []; meshes = []; mats = []; images = []; textures = []; nodes_out = []
tex_index = {}
mat_index = {}
def add_view(arr, target):
    off = len(bin_data); b = arr.tobytes(); bin_data.extend(b)
    while len(bin_data) % 4: bin_data.append(0)
    bviews.append({"buffer": 0, "byteOffset": off, "byteLength": len(b), "target": target}); return len(bviews) - 1
for name, V, F, UV, tex, mat in final:
    V = V.astype("<f4"); UV = UV.astype("<f4"); idx = F.astype("<u4").ravel()
    a_pos = len(accs); accs.append({"bufferView": add_view(V, 34962), "componentType": 5126, "count": len(V), "type": "VEC3", "min": V.min(0).tolist(), "max": V.max(0).tolist()})
    a_uv = len(accs); accs.append({"bufferView": add_view(UV, 34962), "componentType": 5126, "count": len(UV), "type": "VEC2"})
    a_ix = len(accs); accs.append({"bufferView": add_view(idx, 34963), "componentType": 5125, "count": len(idx), "type": "SCALAR"})
    if tex not in tex_index and tex is not None:
        images.append({"uri": tex}); textures.append({"source": len(images) - 1}); tex_index[tex] = len(textures) - 1
    key = tex
    if key not in mat_index:
        om = j["materials"][mat]
        d = {"name": "m_" + str(len(mats)), "doubleSided": True, "pbrMetallicRoughness": {"metallicFactor": 0, "roughnessFactor": 1}}
        if tex is not None: d["pbrMetallicRoughness"]["baseColorTexture"] = {"index": tex_index[tex]}
        if tex and tex.startswith(("gardenPath_leaves", "patio_l_leaves", "palmsAnimated", "OSE")):
            d["alphaMode"] = "MASK"; d["alphaCutoff"] = 0.5
        mats.append(d); mat_index[key] = len(mats) - 1
    meshes.append({"name": name, "primitives": [{"attributes": {"POSITION": a_pos, "TEXCOORD_0": a_uv}, "indices": a_ix, "material": mat_index[key]}]})
    nodes_out.append({"name": name, "mesh": len(meshes) - 1})
g = {"asset": {"version": "2.0", "generator": "oldui-go classic_prep"}, "scene": 0, "scenes": [{"nodes": list(range(len(nodes_out)))}], "nodes": nodes_out, "meshes": meshes, "materials": mats, "textures": textures, "images": images, "accessors": accs, "bufferViews": bviews, "buffers": [{"uri": "classichome.bin", "byteLength": len(bin_data)}]}
json.dump(g, open(f"{OUT}/classichome.gltf", "w"))
open(f"{OUT}/classichome.bin", "wb").write(bin_data)
print("wrote", OUT)
