# Makes an HD texture pack for Sub Rebellion from the game's own textures (texnames.py writes them, named as PCSX2's renderer looks
# them up). Each one is enlarged 4 times by Real-ESRGAN general x4v3 (BSD-3-Clause, xinntao) run with onnxruntime on the CPU, and
# saved as a BC7 DDS file with mip levels (a quarter of the memory of PNG, loaded faster). The picture is wrapped around its edges first, so a texture
# that repeats has no seam. Alpha (0x80 = opaque, as the PS2 has it) is enlarged smoothly on its own. Letter sheets and other pictures
# with see-through gaps are left out: PS2_SHARP_TEXT redraws those from the game's own shapes. So are pure grey pictures (light,
# glow and caustic patterns), whose softness is part of the look.
# usage: python makepack.py <textures folder> <pack folder> [only-these-names file]
import os, struct, sys, time
import numpy as np
from PIL import Image
import onnxruntime as ort
import etcpak

import argparse, cv2
ap = argparse.ArgumentParser()
ap.add_argument('src'); ap.add_argument('dst'); ap.add_argument('only', nargs='?')
ap.add_argument('--model', default='x4v3.onnx')
ap.add_argument('--lock', type=float, default=0.0, help='keep the original colour and brightness below this size (pixels of the original)')
ap.add_argument('--detail', type=float, default=1.0, help='how much of the enlarger\'s detail to keep (1 = all, 0 = a plain smooth enlargement)')
args = ap.parse_args()
src, dst = args.src, args.dst
only = set(open(args.only).read().split()) if args.only else None
here = os.path.dirname(os.path.abspath(__file__))
os.makedirs(dst, exist_ok=True)
session = ort.InferenceSession(os.path.join(here, args.model), providers=['CPUExecutionProvider'])
PAD = 8


def enlarge(rgb):
    h, w = rgb.shape[:2]
    pad = min(PAD, h, w)
    x = np.pad(rgb, ((pad, pad), (pad, pad), (0, 0)), mode='wrap').astype(np.float32) / 255.0
    y = session.run(None, {'x': x.transpose(2, 0, 1)[None]})[0][0].transpose(1, 2, 0)
    y = np.clip(y, 0, 1)
    if args.lock > 0 or args.detail != 1.0:
        # the same picture enlarged smoothly (bicubic, also wrapped) is the reference for colour and for how much detail is added
        smooth = cv2.resize(x, (x.shape[1] * 4, x.shape[0] * 4), interpolation=cv2.INTER_CUBIC)
        if args.lock > 0:
            sigma = args.lock * 4
            y = y + (cv2.GaussianBlur(smooth, (0, 0), sigma) - cv2.GaussianBlur(y, (0, 0), sigma))
        y = smooth + args.detail * (y - smooth)
    y = y[pad * 4:pad * 4 + h * 4, pad * 4:pad * 4 + w * 4]
    return (np.clip(y, 0, 1) * 255 + 0.5).astype(np.uint8)


def dds_bc7(path, rgba):
    """BC7 DDS with all mip levels down to 4 x 4, so the enlarged texture does not shimmer far away"""
    h, w = rgba.shape[:2]
    levels = []
    image = Image.fromarray(rgba, 'RGBA')
    while True:
        a = np.ascontiguousarray(np.asarray(image))
        levels.append(etcpak.compress_bc7(a.tobytes(), image.width, image.height))
        if image.width <= 4 or image.height <= 4:
            break
        image = image.resize((image.width // 2, image.height // 2), Image.BOX)
    header = struct.pack('<4s7I44x', b'DDS ', 124, 0x1 | 0x2 | 0x4 | 0x1000 | 0x20000 | 0x80000, h, w, len(levels[0]), 0, len(levels))
    pixelformat = struct.pack('<2I4s5I', 32, 0x4, b'DX10', 0, 0, 0, 0, 0)
    caps = struct.pack('<5I', 0x1000 | 0x8 | 0x400000, 0, 0, 0, 0)
    dx10 = struct.pack('<5I', 98, 3, 0, 1, 0)   # DXGI_FORMAT_BC7_UNORM, 2D texture
    with open(path + '.tmp', 'wb') as f:
        f.write(header + pixelformat + caps + dx10 + b''.join(levels))
    os.replace(path + '.tmp', path)


done = skipped = 0
start = time.time()
names = sorted(n for n in os.listdir(src) if n.lower().endswith('.png') and (only is None or n[:-4] in only))
for n, name in enumerate(names):
    out = os.path.join(dst, name[:-4] + '.dds')
    if os.path.exists(out):
        continue
    a = np.asarray(Image.open(os.path.join(src, name)).convert('RGBA'))
    h, w = a.shape[:2]
    alpha = a[:, :, 3]
    # pure grey pictures are light, glow and caustic patterns: their softness is the look, so they stay as the game has them
    grey = float(np.ptp(a[:, :, :3].astype(np.int16), axis=2).mean()) < 1.0
    if w < 8 or h < 8 or grey or np.count_nonzero(alpha == 0) * 8 >= w * h:
        skipped += 1
        continue
    rgb = enlarge(a[:, :, :3])
    if alpha.min() == alpha.max():
        big_alpha = np.full((h * 4, w * 4), alpha[0, 0], np.uint8)
    else:
        big_alpha = np.asarray(Image.fromarray(alpha).resize((w * 4, h * 4), Image.BICUBIC))
    dds_bc7(out, np.dstack([rgb, big_alpha]))
    done += 1
    if done % 25 == 0:
        print(f'{n + 1}/{len(names)}: {done} enlarged, {skipped} left out, {time.time() - start:.0f} s', flush=True)
print(f'finished: {done} enlarged, {skipped} left out, {time.time() - start:.0f} s', flush=True)
