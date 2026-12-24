# Reads every texture of Sub Rebellion straight from CDDATA.DIG and gives it the name PCSX2's renderer gives it in a texture pack
# (XXH3-64 of the texture as it lies in GS memory, of its palette, and the format bits), so a pack can cover the whole game without
# playing it. The game keeps each texture as raw GS memory pieces ("blt": a CT32 picture w x h) after a header of draw settings
# (racImg: n settings of 80 bytes, n infos of 20, m pieces of 16). The pieces are put into a model of GS memory the way the game's
# racGlmStoreVertualMemory does (a CT32 upload, buffer width ceil(w / 64)), then read back the way PCSX2 hashes and decodes them.
# usage: python texnames.py CDDATA.DIG out_folder [TEXA as TA0,TA1,AEM]   (writes <name>.png of the plain texture + list.tsv)
import json, os, struct, sys
import numpy as np
import xxhash
from PIL import Image

T = {k: np.array(v) for k, v in json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'tables.json'))).items()}
BT32 = T['_blockTable32'].reshape(4, 8); BT8 = T['_blockTable8'].reshape(4, 8); BT4 = T['_blockTable4'].reshape(8, 4)
BT16 = T['_blockTable16'].reshape(8, 4)
CT32 = T['columnTable32'].reshape(8, 8); CT8 = T['columnTable8'].reshape(16, 16); CT4 = T['columnTable4'].reshape(16, 32)
CLUT32_I8 = T['clutTableT32I8']; CLUT32_I4 = T['clutTableT32I4']; CLUT16_I4 = T['clutTableT16I4']; CLUT16_I8 = T['clutTableT16I8']
MEM = 4 * 1024 * 1024
PSMCT32, PSMCT24, PSMCT16, PSMT8, PSMT4 = 0, 1, 2, 0x13, 0x14
BLOCK = {PSMCT32: (8, 8), PSMCT24: (8, 8), PSMCT16: (16, 8), PSMT8: (16, 16), PSMT4: (32, 16)}
PAGE = {PSMCT32: (64, 32), PSMCT24: (64, 32), PSMCT16: (64, 64), PSMT8: (128, 64), PSMT4: (128, 128)}


def ct32_words(bp, bw, w, h):
    """word addresses of a CT32 picture w x h at block bp, buffer width bw (units of 64 pixels)"""
    y, x = np.mgrid[0:h, 0:w]
    page = (y >> 5) * bw + (x >> 6)
    return (bp * 64 + page * 2048 + BT32[(y >> 3) & 3, (x >> 3) & 7] * 64 + CT32[y & 7, x & 7]) % (MEM // 4)


def blocks_of(psm, tbp, tbw, tw, th):
    """block numbers of a texture in PCSX2's hashing order (rows of blocks)"""
    bx, by = BLOCK[psm]
    pw, ph = PAGE[psm]
    per_row = max(1, tbw * 64 // pw)
    out = []
    for y in range(0, th, by):
        for x in range(0, tw, bx):
            page = (y // ph) * per_row + x // pw
            if psm in (PSMCT32, PSMCT24):
                b = BT32[(y >> 3) & 3, (x >> 3) & 7]
            elif psm == PSMT8:
                b = BT8[(y >> 4) & 3, (x >> 4) & 7]
            elif psm == PSMT4:
                b = BT4[(y >> 4) & 7, (x >> 5) & 3]
            else:
                b = BT16[(y >> 3) & 7, (x >> 4) & 3]
            out.append((tbp + page * 32 + b) % (MEM // 256))
    return out


def texels(mem, psm, tbp, tbw, tw, th):
    """the texture as PCSX2's rtx/rtxP reads it: indices (T8, T4) or RGBA words (CT32, CT24)"""
    y, x = np.mgrid[0:th, 0:tw]
    pw, ph = PAGE[psm]
    page = (y // ph) * max(1, tbw * 64 // pw) + x // pw
    if psm == PSMT8:
        a = tbp * 256 + page * 8192 + BT8[(y >> 4) & 3, (x >> 4) & 7] * 256 + CT8[y & 15, x & 15]
        return mem[a % MEM]
    if psm == PSMT4:
        n = tbp * 512 + page * 16384 + BT4[(y >> 4) & 7, (x >> 5) & 3] * 512 + CT4[y & 15, x & 31]
        n %= MEM * 2
        return (mem[n >> 1] >> ((n & 1) * 4)) & 15
    words = mem.view(np.uint32)
    a = (tbp * 64 + page * 2048 + BT32[(y >> 3) & 3, (x >> 3) & 7] * 64 + CT32[y & 7, x & 7]) % (MEM // 4)
    return words[a]


def clut32(mem, psm, cbp, cpsm, csa, texa):
    words = mem.view(np.uint32)
    half = mem.view(np.uint16)
    if cpsm in (PSMCT32, PSMCT24):
        if psm == PSMT8:
            i = np.arange(256)
            idx = (CLUT32_I8[i & 0x70] | (i & 0x80)) + CLUT32_I4[i & 15]
            return words[(cbp * 64 + idx) % (MEM // 4)].astype(np.uint32)
        return words[(cbp * 64 + (csa & 15) * 16 + CLUT32_I4) % (MEM // 4)].astype(np.uint32)
    # 16-bit palette, expanded with TEXA
    if psm == PSMT8:
        i = np.arange(256)
        # WriteCLUT_T16_I8_CSM1: 16-bit entries through clutTableT16I8 in groups of 32
        idx = np.array([CLUT16_I8[j & 31] + (j >> 5) * 32 for j in range(256)])  # verified only against T4 data
        c = half[(cbp * 128 + idx) % (MEM // 2)]
    else:
        c = half[(cbp * 128 + CLUT16_I4) % (MEM // 2)]
    c = c.astype(np.uint32)
    ta0, ta1, aem = texa
    rgb = ((c & 0x1f) << 3) | (((c >> 5) & 0x1f) << 11) | (((c >> 10) & 0x1f) << 19)
    alpha = np.where(c & 0x8000, ta1, np.where((rgb == 0) & bool(aem), 0, ta0)).astype(np.uint32)
    return rgb | (alpha << 24)


def parse_images(D):
    imgs = [tuple(map(int, l.split()[:3])) for l in open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'imgs.txt'))]
    for base, ne, nb in imgs:
        envs = [struct.unpack_from('<10Q', D, base + 16 + 80 * i) for i in range(ne)]
        ti = base + 16 + 80 * ne
        infos = [struct.unpack_from('<4h2h4B2h', D, ti + 20 * i) for i in range(ne)]
        bi = ti + 20 * ne
        blts = []
        for i in range(nb):
            _, off, w, h, blocks, _ = struct.unpack_from('<IIHHHH', D, bi + 16 * i)
            blts.append((bi + 16 * i + off, w, h, blocks))
        yield base, envs, infos, blts


def main():
    D = open(sys.argv[1], 'rb').read()
    out = sys.argv[2]
    texa = tuple(int(v, 0) for v in sys.argv[3].split(',')) if len(sys.argv) > 3 else (0x80, 0x80, 0)
    os.makedirs(out, exist_ok=True)
    rows = []
    seen = set()
    for base, envs, infos, blts in parse_images(D):
        mem = np.zeros(MEM, np.uint8)
        words = mem.view(np.uint32)
        bps = []
        bp = 0
        for at, w, h, blocks in blts:
            bp = (bp + 31) // 32 * 32
            bps.append(bp)
            data = np.frombuffer(D, np.uint32, w * h, at).reshape(h, w)
            words[ct32_words(bp, (w + 63) // 64, w, h)] = data
            bp += max(blocks, 1)
        for k, (env, info) in enumerate(zip(envs, infos)):
            tex0 = env[8]
            psm = (tex0 >> 20) & 0x3f
            tbw = (tex0 >> 14) & 0x3f
            tw, th = (tex0 >> 26) & 15, (tex0 >> 30) & 15
            cpsm, csa = (tex0 >> 51) & 15, (tex0 >> 56) & 31
            if psm not in BLOCK or info[0] < 0 or info[0] >= len(blts):
                continue
            tbp = bps[info[0]]
            W, H = 1 << tw, 1 << th
            bx, by = BLOCK[psm]
            palette = psm in (PSMT8, PSMT4)
            fmsk_full = psm not in (PSMCT24, PSMCT16)
            h = xxhash.xxh3_64()
            if W < bx or H < by or not fmsk_full:
                t = texels(mem, psm, tbp, tbw, W, H)
                if palette:
                    h.update(t.astype(np.uint8).tobytes())
                else:
                    v = t.astype(np.uint32)
                    if psm == PSMCT24:   # rtx of CT24 sets alpha from TEXA (TA0, or 0 for black with AEM)
                        v = (v & 0xFFFFFF) | (np.where(((v & 0xFFFFFF) == 0) & bool(texa[2]), 0, texa[0]).astype(np.uint32) << 24)
                    h.update(v.tobytes())
            else:
                for b in blocks_of(psm, tbp, tbw, W, H):
                    h.update(mem[b * 256:b * 256 + 256].tobytes())
            tex_hash = h.intdigest()
            bits = psm | (tw << 6) | (th << 10)
            if psm == PSMCT24:
                bits |= (texa[0] << 15) | (texa[2] << 23) | (texa[1] << 24)
            if palette:
                if not (((info[5] >> 8) & 0xff) and 0 <= info[4] < len(blts)):
                    continue
                clut = clut32(mem, psm, bps[info[4]], cpsm, csa, texa)
                clut_hash = xxhash.xxh3_64_intdigest(clut.astype('<u4').tobytes())
                name = f'{tex_hash:x}-{clut_hash:x}-{bits:08x}'
                rgba = clut[texels(mem, psm, tbp, tbw, W, H).astype(np.int64)]
            else:
                name = f'{tex_hash:x}-{bits:08x}'
                rgba = texels(mem, psm, tbp, tbw, W, H).astype(np.uint32)
                if psm == PSMCT24:
                    rgba = (rgba & 0xFFFFFF) | (texa[0] << 24)
            rows.append((name, base, k, psm, W, H))
            if name in seen:
                continue
            seen.add(name)
            img = rgba.astype('<u4').view(np.uint8).reshape(H, W, 4)
            Image.fromarray(img, 'RGBA').save(os.path.join(out, name + '.png'), compress_level=1)
    with open(os.path.join(out, 'list.tsv'), 'w') as f:
        for r in rows:
            f.write('\t'.join(map(str, r)) + '\n')
    print(f'{len(rows)} textures, {len(seen)} different')


if __name__ == '__main__':
    main()
