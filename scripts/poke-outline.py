#!/usr/bin/env python3
"""Prepare silhouette/depth/order maps for GLORY's outline-first wallpaper transition.

Derived from wallfx's outline-map pipeline by Diego Malagrida, GPL-3.0:
https://github.com/diegoMalagrida/pocket-dots
The QML/GLSL port here is separately implemented. This helper uses rembg/BiRefNet-General-Lite,
OpenCV and NumPy. Generated data is cached per image path, size and mtime.

    poke-outline.py IMAGE [--force]
    poke-outline.py IMAGE --cached     never computes: prints "pending" (exit 4) if not cached yet
    poke-outline.py --warm [DIR]       precompute every wallpaper in DIR (one model load, one at a time)
prints: MAP_PATH LINE_PATH (exit 0) when a clear character is found,
       : no-outline (exit 3) for scenery/ambiguous masks.
"""
import hashlib
import json
import os
import sys

HOME = os.path.expanduser("~")
CACHE = os.path.join(HOME, ".cache", "glory", "outlines")
MODELS = os.path.join(HOME, ".local", "share", "glory")  # rembg appends /models/<model-name>
WALLS = os.path.join(HOME, "Pictures", "wallpapers")
MAX_SIDE = 1280
MAP_VERSION = 2
SD_RANGE = 16.0
WIDE = 48.0


def key(path):
    st = os.stat(path)
    return hashlib.sha1(f"v{MAP_VERSION}|{os.path.realpath(path)}|{st.st_size}|{int(st.st_mtime)}".encode()).hexdigest()[:16]


_session = None


def mask_for(image):
    # CPU on purpose: per-process CUDA start-up made the GPU slower (~10 s) than
    # the CPU (~5 s), and it took ~2.7 GB of VRAM the desktop and games need.
    global _session
    os.environ["U2NET_HOME"] = MODELS
    from rembg import new_session, remove
    if _session is None:
        _session = new_session("birefnet-general-lite", providers=["CPUExecutionProvider"])
    return remove(image, session=_session, only_mask=True)


def cached(path):
    """(exit code, output) from the cache, or None when this image needs computing."""
    base = os.path.join(CACHE, key(path))
    try:
        with open(base + ".json") as f:
            meta = json.load(f)
    except (OSError, ValueError):
        return None
    if meta.get("map_version") != MAP_VERSION:
        return None
    if not meta.get("ok"):
        return 3, "no-outline"
    if os.path.exists(base + "-field.png") and os.path.exists(base + "-line.png"):
        return 0, f"{base}-field.png {base}-line.png"
    return None


def warm(folder):
    if not os.path.isdir(folder):
        return 0
    import fcntl
    os.makedirs(CACHE, exist_ok=True)
    with open(os.path.join(CACHE, ".warm.lock"), "w") as lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except OSError:
            return 0  # another warm-up is already on it
        exts = (".jpg", ".jpeg", ".png", ".webp")
        for name in sorted(os.listdir(folder)):
            path = os.path.join(folder, name)
            if not (name.lower().endswith(exts) and os.path.isfile(path)) or cached(path):
                continue
            try:
                import contextlib, io
                with contextlib.redirect_stdout(io.StringIO()):
                    code = main(path)
                print(("outline " if code == 0 else "scenery ") + name, flush=True)
            except Exception as e:  # one bad file must not stop the rest
                print(f"error   {name}: {e}", file=sys.stderr, flush=True)
        return 0


def main(path, force=False):
    os.makedirs(CACHE, exist_ok=True)
    base = os.path.join(CACHE, key(path))
    field_path, line_path = base + "-field.png", base + "-line.png"
    meta_path, mask_path = base + ".json", base + "-mask.png"
    if not force:
        hit = cached(path)
        if hit:
            print(hit[1]); return hit[0]
    # One cut-out per image at a time: the picker's pre-cut, a switch and the
    # folder warm-up can ask for the same image; later ones wait and reuse it.
    import fcntl
    lock = open(base + ".lock", "w")
    fcntl.flock(lock, fcntl.LOCK_EX)
    if not force:
        hit = cached(path)
        if hit:
            print(hit[1]); return hit[0]
    import cv2
    import numpy as np
    from PIL import Image

    im = Image.open(path).convert("RGB")
    im.thumbnail((MAX_SIDE, MAX_SIDE))
    if os.path.exists(mask_path) and not force:
        mask = Image.open(mask_path).convert("L")
    else:
        mask = mask_for(im).convert("L")
        mask.save(mask_path)
    m = np.asarray(mask.resize(im.size), np.float32) / 255.0
    h, w = m.shape
    binary = (m > 0.5).astype(np.uint8)
    n, labels, stats, _ = cv2.connectedComponentsWithStats(binary, connectivity=8)
    keep = np.zeros(n, bool)
    keep[1:] = stats[1:, cv2.CC_STAT_AREA] >= 0.002 * w * h
    binary = keep[labels].astype(np.uint8)
    cover = float(binary.mean())
    unsure = float(((m > 0.1) & (m < 0.9)).mean())
    # Refuse dubious masks: otherwise scenery gets a nonsense contour.
    ok = 0.008 <= cover <= 0.72 and unsure <= 0.12
    meta = {"map_version": MAP_VERSION, "image": os.path.realpath(path), "ok": ok, "cover": round(cover, 3), "uncertain": round(unsure, 3), "width": w, "height": h}
    if not ok:
        json.dump(meta, open(meta_path, "w")); print("no-outline"); return 3

    din = cv2.distanceTransform(binary, cv2.DIST_L2, 5)
    dout = cv2.distanceTransform(1 - binary, cv2.DIST_L2, 5)
    sd = dout - din
    inner = np.clip(din / max(np.percentile(din[binary > 0], 99), 1.0), 0, 1)

    # Outward arrival field: roughened distance, ranked by covered area.
    rng = np.random.default_rng(int(key(path)[:8], 16))
    def value_noise(scale):
        nx, ny = int(w / scale) + 3, int(h / scale) + 3
        lattice = rng.random((ny, nx), dtype=np.float32)
        xs, ys = np.arange(w, dtype=np.float32) / scale, np.arange(h, dtype=np.float32) / scale
        ix, iy = xs.astype(int), ys.astype(int)
        fx, fy = xs - ix, ys - iy
        fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
        top = lattice[iy[:, None], ix[None, :]] * (1 - fx)[None, :] + lattice[iy[:, None], ix[None, :] + 1] * fx[None, :]
        bot = lattice[iy[:, None] + 1, ix[None, :]] * (1 - fx)[None, :] + lattice[iy[:, None] + 1, ix[None, :] + 1] * fx[None, :]
        return top * (1 - fy)[:, None] + bot * fy[:, None]
    noise = 0.6 * value_noise(w / 9.0) + 0.4 * value_noise(w / 28.0)
    warped = dout * (0.75 + 0.5 * noise) + noise * 0.08 * max(w, h)
    outside = binary == 0
    order = np.zeros((h, w), np.float32)
    vals = warped[outside]
    ranked = np.empty(vals.size, np.float32)
    ranked[np.argsort(vals, kind="stable")] = np.arange(vals.size, dtype=np.float32) / max(vals.size - 1, 1)
    order[outside] = ranked

    # Contour traversal begins at each contour's top point and uses two pens
    # walking opposite directions; they meet at the far side.
    edge = np.zeros((h, w), np.uint8)
    param = np.zeros((h, w), np.float32)
    contours, _ = cv2.findContours(binary, cv2.RETR_LIST, cv2.CHAIN_APPROX_NONE)
    for contour in contours:
        if len(contour) < 40 or abs(cv2.contourArea(contour)) < 0.0008 * w * h:
            continue
        points = contour[:, 0, :]
        seg = np.sqrt((np.diff(points, axis=0, append=points[:1]) ** 2).sum(1))
        dist = np.concatenate([[0], np.cumsum(seg)[:-1]])
        length = dist[-1] + seg[-1]
        dist = (dist - dist[np.argmin(points[:, 1])]) % length
        p = np.minimum(dist, length - dist) / (length / 2)
        p[(points[:, 0] <= 1) | (points[:, 0] >= w - 2) | (points[:, 1] <= 1) | (points[:, 1] >= h - 2)] = -1
        edge[points[:, 1], points[:, 0]] = 1
        param[points[:, 1], points[:, 0]] = p
    line = np.zeros((h, w), np.uint8)
    if edge.any():
        _, labels = cv2.distanceTransformWithLabels(1 - edge, cv2.DIST_L2, 5, labelType=cv2.DIST_LABEL_PIXEL)
        ys, xs = np.nonzero(edge)
        table = np.concatenate([[0], param[ys, xs]])
        near = np.abs(sd) < SD_RANGE
        v = table[labels[near]]
        line[near] = np.where(v < 0, 0, np.clip(v * 255, 1, 255)).astype(np.uint8)

    # Field RGB: R outward distance / WIDE, G inward depth, B signed distance
    # in +/- SD_RANGE. Line RGB: R contour traversal parameter, G/B 16-bit
    # smooth outside-arrival field. No alpha: QML premultiplication would corrupt data.
    field = np.zeros((h, w, 3), np.uint8)
    field[..., 0] = np.clip(dout / WIDE * 255, 0, 255)
    field[..., 1] = np.clip(inner * 255, 0, 255)
    field[..., 2] = np.clip((sd + SD_RANGE) / (2 * SD_RANGE) * 255, 0, 255)
    smooth = cv2.GaussianBlur(order, (0, 0), 4.0)
    q = np.clip(smooth * 65535 + 0.5, 0, 65535).astype(np.uint16)
    line_rgb = np.zeros((h, w, 3), np.uint8)
    line_rgb[..., 0] = line
    line_rgb[..., 1] = q >> 8
    line_rgb[..., 2] = q & 255

    # Match Quickshell's centered PreserveAspectCrop on the desktop's 16:9
    # outputs, so each mask texel covers the same part of the image as the shader.
    ratio = w / h
    if ratio > 16 / 9:
        nw = int(round(h * 16 / 9)); x0 = (w - nw) // 2
        field, line_rgb = field[:, x0:x0 + nw], line_rgb[:, x0:x0 + nw]
    elif ratio < 16 / 9:
        nh = int(round(w * 9 / 16)); y0 = (h - nh) // 2
        field, line_rgb = field[y0:y0 + nh], line_rgb[y0:y0 + nh]

    Image.fromarray(field, "RGB").save(field_path)
    Image.fromarray(line_rgb, "RGB").save(line_path)
    json.dump(meta, open(meta_path, "w"))
    print(field_path, line_path)
    return 0


if __name__ == "__main__":
    args = sys.argv[1:]
    if not args:
        print(__doc__); sys.exit(2)
    if args[0] == "--warm":
        os.nice(19)
        os.environ.setdefault("OMP_NUM_THREADS", "4")  # nice 19 + 4 threads: leaves room for interactive cut-outs
        sys.exit(warm(args[1] if len(args) > 1 else WALLS))
    if "--cached" in args[1:]:
        hit = cached(args[0])
        if not hit:
            print("pending"); sys.exit(4)
        print(hit[1]); sys.exit(hit[0])
    sys.exit(main(args[0], "--force" in args[1:]))
