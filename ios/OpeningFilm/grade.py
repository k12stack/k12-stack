"""Finishing pass: bloom, filmic tone, slight vignette. EXR in, 16-bit PNG out. Usage: grade.py IN OUT [w h]"""
import sys, os, glob, numpy as np, OpenEXR, cv2
from concurrent.futures import ProcessPoolExecutor
def one(a):
    src, dst, size = a
    c = OpenEXR.File(src).channels()
    im = c['RGB'].pixels.astype(np.float32) if 'RGB' in c else np.stack([c[k].pixels for k in 'RGB'], -1).astype(np.float32)
    h, w = im.shape[:2]; k = w / 1080
    im = np.nan_to_num(np.clip(im, 0, 60))
    hi = np.clip(im - .85, 0, 14)
    lo = cv2.resize(hi, (w // 6, h // 6), interpolation=cv2.INTER_AREA)     # the wide glows are soft enough to work small
    bloom = .20 * cv2.GaussianBlur(hi, (0, 0), 5 * k) + cv2.resize(
        sum(g * cv2.GaussianBlur(lo, (0, 0), s * k / 6) for s, g in ((18, .13), (60, .075), (170, .035))), (w, h), interpolation=cv2.INTER_CUBIC)
    im = im + bloom
    # filmic shoulder that keeps the brand hues: compress by the brightest channel, then let hot spots whiten a little
    m = im.max(-1, keepdims=True) + 1e-6
    t = np.where(m < .6, m, .6 + .4 * (1 - np.exp(-(m - .6) / .75)))
    out = im * t / m
    over = np.clip((m - 1.) / 9, 0, 1) ** .7
    out = out + (t - out) * over * .85
    yy, xx = np.mgrid[0:h, 0:w]; d = np.hypot((xx / w - .5) * .75, (yy / h - .47))
    out *= (1 - .38 * np.clip((d - .28) / .4, 0, 1) ** 1.6)[..., None]
    out = np.where(out <= .0031308, out * 12.92, 1.055 * np.clip(out, 1e-6, None) ** (1 / 2.4) - .055)
    if size: out = cv2.resize(out, size, interpolation=cv2.INTER_LANCZOS4)
    f = int(os.path.basename(src)[:4]); n = np.random.default_rng(f).normal(0, .0035, out.shape[:2])[..., None]   # fine grain against banding
    cv2.imwrite(dst, (np.clip(out + n, 0, 1)[..., ::-1] * 65535).astype(np.uint16))
if __name__ == '__main__':
    i, o = sys.argv[1:3]; size = tuple(map(int, sys.argv[3:5])) if len(sys.argv) > 4 else None
    os.makedirs(o, exist_ok=True)
    with ProcessPoolExecutor(4) as ex: list(ex.map(one, [(p, f'{o}/{os.path.basename(p)[:4]}.png', size) for p in sorted(glob.glob(i + '/*.exr'))]))
