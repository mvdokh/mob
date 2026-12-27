"""Makes the close-up ground textures from scratch and writes them to textures/.

Run it from the project folder: python3 tools/make_textures.py   (needs numpy and Pillow)
Each picture repeats without a seam. Red is how bright the ground is, green shifts its color
from green or cool (dark) to dry or warm (light), and blue is its height, for the bumps.
"""
from pathlib import Path

import numpy as np
from PIL import Image

SIZE = 1024
OUT = Path(__file__).resolve().parent.parent / "textures"
rng = np.random.default_rng(8)
rows, cols = np.mgrid[0:SIZE, 0:SIZE].astype(np.float32)


def noise(low, high, falloff=1.0):
    """Cloudy noise with detail between `low` and `high` cycles per tile, from 0 to 1."""
    f = np.fft.fftfreq(SIZE, 1 / SIZE)
    radius = np.hypot(*np.meshgrid(f, f))
    keep = np.where((radius >= low) & (radius <= high), np.maximum(radius, 1) ** -falloff, 0)
    field = np.fft.ifft2(np.fft.fft2(rng.standard_normal((SIZE, SIZE))) * keep).real
    lo, hi = np.percentile(field, [1, 99])
    return np.clip((field - lo) / (hi - lo), 0, 1).astype(np.float32)


def blur(field, radius):
    f = np.fft.fftfreq(SIZE)
    soft = np.exp(-2 * (np.pi * radius) ** 2 * (f[:, None] ** 2 + f[None, :] ** 2))
    return np.fft.ifft2(np.fft.fft2(field) * soft).real.astype(np.float32)


def patch(x, y, reach):
    """Rows and columns around a point, wrapping at the edges, and offsets from it."""
    r = int(np.ceil(reach)) + 1
    dy, dx = np.mgrid[-r:r + 1, -r:r + 1].astype(np.float32)
    iy, ix = int(y), int(x)
    return (np.arange(iy - r, iy + r + 1) % SIZE)[:, None], (np.arange(ix - r, ix + r + 1) % SIZE)[None, :], dx - (x - ix), dy - (y - iy)


class Ground:
    def __init__(self, bright, tint, height):
        self.bright, self.tint, self.height = bright.copy(), tint.copy(), height.copy()

    def blade(self, x, y, angle, length, width, bright, tint, lift, bend=0.0):
        """One blade, needle or twig: brighter along the middle, darker at its root."""
        yy, xx, dx, dy = patch(x, y, length / 2 + width + abs(bend) * length)
        along = dx * np.cos(angle) + dy * np.sin(angle)
        t = along / length + 0.5
        across = -dx * np.sin(angle) + dy * np.cos(angle) - bend * length * (t - 0.5) ** 2 * 4
        half = width / 2 * np.clip(1.25 - t, 0.15, 1) * np.clip(t * 8, 0, 1)
        cover = np.clip(half - np.abs(across) + 0.5, 0, 1) * ((t > 0) & (t < 1))
        shade = bright * (0.55 + 0.45 * np.clip(t * 1.6, 0, 1)) * (1.0 - 0.35 * np.clip(np.abs(across) / (half + 0.3), 0, 1))
        self._lay(yy, xx, cover, shade, tint, lift * (0.5 + 0.5 * t))

    def stone(self, x, y, radius, bright, tint, lift):
        yy, xx, dx, dy = patch(x, y, radius * 1.4)
        turn, squash = rng.uniform(0, np.pi), rng.uniform(0.65, 1.0)
        u = dx * np.cos(turn) + dy * np.sin(turn)
        v = (-dx * np.sin(turn) + dy * np.cos(turn)) / squash
        angle = np.arctan2(v, u)
        wobble = 1 + 0.10 * np.sin(angle * 3 + turn * 7) + 0.06 * np.sin(angle * 5 + turn * 3)
        d = np.hypot(u, v) / (radius * wobble)
        dome = np.sqrt(np.clip(1 - d ** 2, 0, 1))
        # A soft dark edge where it meets the ground.
        ring = np.clip(1 - np.abs(d - 1.08) / 0.22, 0, 1) * (d > 1.0)
        self.bright[yy, xx] *= 1 - 0.45 * ring
        self._lay(yy, xx, np.clip((1 - d) * radius, 0, 1), bright * (0.72 + 0.34 * dome), tint, lift * dome)

    def leaf(self, x, y, angle, length, bright, tint, lift):
        yy, xx, dx, dy = patch(x, y, length / 2 + 2)
        t = (dx * np.cos(angle) + dy * np.sin(angle)) / length + 0.5
        across = -dx * np.sin(angle) + dy * np.cos(angle)
        half = length * 0.27 * np.sin(np.pi * np.clip(t, 0, 1)) ** 0.8
        cover = np.clip(half - np.abs(across) + 0.5, 0, 1) * ((t > 0) & (t < 1))
        vein = np.clip(1.4 - np.abs(across), 0, 1) * 0.25 + 0.10 * (np.sin((t * 9 + np.abs(across) / length * 9) * 2 * np.pi) > 0.8)
        self._lay(yy, xx, cover, bright * (0.85 + 0.25 * across / (half + 1)) - vein * 0.3, tint, lift * (0.6 + 0.4 * np.abs(across) / (half + 1)))

    def _lay(self, yy, xx, cover, bright, tint, height):
        self.bright[yy, xx] += (bright - self.bright[yy, xx]) * cover
        self.tint[yy, xx] += (tint - self.tint[yy, xx]) * cover
        self.height[yy, xx] += (height - self.height[yy, xx]) * cover

    def save(self, name, average=0.5, contrast=1.0):
        """The average brightness is always the same, so the land keeps its colors."""
        crevice = np.clip((self.height - blur(self.height, 6)) * 0.9, -0.22, 0.12)
        bright = np.clip(self.bright + crevice, 0, 1)
        for _ in range(6):
            bright = np.clip((bright - bright.mean()) * (contrast if _ == 0 else 1) + average, 0.02, 1)
        height = self.height - self.height.min()
        layers = np.stack([bright, np.clip(self.tint, 0, 1), height / height.max()], axis=-1)
        OUT.mkdir(exist_ok=True)
        Image.fromarray((layers * 255 + 0.5).astype(np.uint8)).save(OUT / f"{name}.webp", quality=93, method=6)
        print(name, round((OUT / f"{name}.webp").stat().st_size / 1024), "KB")


def spots(count):
    return rng.uniform(0, SIZE, (count, 2))


# Meadow: short blades over earth, thickest in tufts, with a few dry ones and clover.
earth = noise(3, 400, 0.9)
g = Ground(0.20 + 0.22 * earth, 0.55 + 0.2 * noise(4, 30), 0.25 * earth)
clumps = noise(3, 14, 0.6)
for x, y in spots(26000):
    tuft = clumps[int(y), int(x)]
    if rng.random() > 0.30 + 0.9 * tuft:
        continue
    dry = rng.random() < 0.13
    g.blade(x, y, rng.uniform(0, 2 * np.pi), rng.uniform(22, 58), rng.uniform(2.2, 4.4),
            rng.uniform(0.42, 0.86) * (0.72 + 0.4 * tuft), rng.uniform(0.75, 1.0) if dry else rng.uniform(0.1, 0.5),
            rng.uniform(0.35, 1.0), rng.uniform(-0.25, 0.25))
for x, y in spots(240):
    for k in range(3):
        a = rng.uniform(0, 6.28) + k * 2.09
        g.leaf(x + np.cos(a) * 6, y + np.sin(a) * 6, a, 13, rng.uniform(0.5, 0.75), 0.15, 0.9)
g.save("meadow", 0.5, 1.15)

# Forest floor: dark earth under needles, twigs and fallen leaves.
earth = noise(4, 500, 0.8)
g = Ground(0.18 + 0.22 * earth, 0.55 + 0.25 * noise(3, 20), 0.3 * earth)
for x, y in spots(15000):
    g.blade(x, y, rng.uniform(0, 6.28), rng.uniform(16, 34), rng.uniform(1.4, 2.2), rng.uniform(0.25, 0.65), rng.uniform(0.5, 1.0), rng.uniform(0.2, 0.55), rng.uniform(-0.15, 0.15))
for x, y in spots(1500):
    g.leaf(x, y, rng.uniform(0, 6.28), rng.uniform(20, 42), rng.uniform(0.38, 0.80), rng.uniform(0.45, 1.0), rng.uniform(0.5, 0.9))
for x, y in spots(6000):
    g.blade(x, y, rng.uniform(0, 6.28), rng.uniform(18, 40), rng.uniform(2.0, 3.6), rng.uniform(0.35, 0.65), rng.uniform(0.0, 0.35), rng.uniform(0.5, 1.0), rng.uniform(-0.3, 0.3))
for x, y in spots(110):
    g.blade(x, y, rng.uniform(0, 6.28), rng.uniform(70, 170), rng.uniform(5, 9), rng.uniform(0.35, 0.55), 0.8, 1.0, rng.uniform(-0.06, 0.06))
g.save("forest", 0.5, 1.1)

# Trodden earth: grit and pebbles pressed into it.
earth = noise(3, 500, 0.75)
g = Ground(0.42 + 0.30 * (earth - 0.5) + 0.18 * (noise(60, 500, 0.2) - 0.5), 0.5 + 0.3 * (noise(3, 40) - 0.5), 0.35 * earth)
for x, y in spots(5200):
    g.stone(x, y, rng.uniform(1.2, 3.4), rng.uniform(0.35, 0.85), rng.uniform(0.3, 0.7), rng.uniform(0.3, 0.6))
for x, y in spots(620):
    g.stone(x, y, rng.uniform(4, 15) ** 1.0, rng.uniform(0.42, 0.85), rng.uniform(0.2, 0.7), rng.uniform(0.6, 1.0))
g.save("earth", 0.5, 1.0)

# Sand: wind ripples, single grains, and a few shells and pebbles.
bend = blur(noise(1, 6, 0.5), 8)
ripples = 0.5 + 0.5 * np.sin(2 * np.pi * (rows / SIZE * 14 + bend * 1.3))
grains = noise(120, 512, 0.0)
g = Ground(0.50 + 0.09 * (ripples - 0.5) + 0.30 * (grains - 0.5), 0.5 + 0.35 * (noise(80, 500, 0.1) - 0.5), 0.55 * ripples + 0.12 * grains)
for x, y in spots(420):
    g.stone(x, y, rng.uniform(1.5, 5.5), rng.uniform(0.35, 0.95), rng.uniform(0.2, 0.8), rng.uniform(0.6, 1.0))
g.save("sand", 0.5, 1.0)

# Rock: layered, split by cracks, and speckled.
points = rng.uniform(0, SIZE, (46, 2))
near = np.full((SIZE, SIZE), 1e9, np.float32)
second = near.copy()
warp_x, warp_y = (noise(2, 40, 1.5) - 0.5) * 80, (noise(2, 40, 1.5) - 0.5) * 80
block = np.zeros((SIZE, SIZE), np.float32)
for i, (px, py) in enumerate(points):
    dx = np.abs(cols + warp_x - px) % SIZE
    dy = np.abs(rows + warp_y - py) % SIZE
    d = np.hypot(np.minimum(dx, SIZE - dx), np.minimum(dy, SIZE - dy) * 1.5)
    closer = d < near
    second = np.where(closer, near, np.minimum(second, d))
    block = np.where(closer, (i * 0.618) % 1, block)
    near = np.where(closer, d, near)
crack = np.clip((second - near) / 9, 0, 1)
rough = noise(4, 500, 0.95)
pits = noise(40, 400, 0.3)
face = 0.55 * rough + 0.25 * block + 0.20 * pits
g = Ground((0.25 + 0.5 * face) * (0.35 + 0.65 * crack), 0.35 + 0.35 * noise(2, 20) + 0.15 * block, (0.25 + 0.75 * face) * (0.2 + 0.8 * crack))
speck = noise(150, 512, 0.0)
g.bright += 0.30 * np.clip(speck - 0.72, 0, 1) - 0.25 * np.clip(0.25 - speck, 0, 1)
g.save("rock", 0.5, 1.15)


# --- For things people build: a plain picture to multiply a color with, and its bumps ---

def finish(name, bright, height, depth, size):
    """Brightness averages to white-ish gray, so a painted color stays the color you picked."""
    bright = np.clip(bright / bright.mean() * 0.80, 0, 1)
    slope_x = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * depth
    slope_y = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * depth
    long = np.sqrt(slope_x ** 2 + slope_y ** 2 + 1)
    normal = np.stack([-slope_x / long, slope_y / long, 1 / long], axis=-1) * 0.5 + 0.5
    gray = np.repeat(bright[..., None], 3, axis=-1)
    for suffix, layers in (("", gray), ("_bumps", normal)):
        picture = Image.fromarray((np.clip(layers, 0, 1) * 255 + 0.5).astype(np.uint8)).resize((size, size), Image.LANCZOS)
        picture.save(OUT / f"{name}{suffix}.webp", quality=92, method=6)
        print(name + suffix, round((OUT / f"{name}{suffix}.webp").stat().st_size / 1024), "KB")


def stretched(low, high, falloff, along):
    """Noise drawn out down the picture, like the grain in a board."""
    f = np.fft.fftfreq(SIZE, 1 / SIZE)
    fx, fy = np.meshgrid(f, f)
    radius = np.hypot(fx, fy * along)
    keep = np.where((radius >= low) & (radius <= high), np.maximum(radius, 1) ** -falloff, 0)
    field = np.fft.ifft2(np.fft.fft2(rng.standard_normal((SIZE, SIZE))) * keep).real
    lo, hi = np.percentile(field, [1, 99])
    return np.clip((field - lo) / (hi - lo), 0, 1).astype(np.float32)


# Wood: long fibers, darker streaks, and a few knots.
fibers = stretched(30, 500, 0.5, 26)
streaks = stretched(3, 60, 0.9, 16)
rings = 0.5 + 0.5 * np.sin((cols / SIZE * 26 + stretched(1, 8, 1.0, 7) * 7) * 2 * np.pi)
bright = 0.62 + 0.20 * (fibers - 0.5) + 0.26 * (streaks - 0.5) + 0.10 * (rings - 0.5)
split = np.clip(0.16 - stretched(20, 200, 0.6, 40), 0, 0.16) / 0.16
bright *= 1 - 0.45 * split
for x, y in spots(5):
    yy, xx, dx, dy = patch(x, y, 60)
    d = np.hypot(dx, dy * 0.55)
    knot = np.exp(-(d / 15) ** 2)
    bright[yy, xx] *= 1 - 0.5 * knot - 0.12 * np.exp(-(d / 34) ** 2) * (np.sin(d * 0.7) > 0)
finish("wood", bright, blur(0.5 * fibers + 0.4 * streaks - 0.8 * split, 0.8), 5.0, 512)

# Masonry: rows of rough blocks in mortar.
rows_of = 8
high = np.zeros((SIZE, SIZE), np.float32)
tone = np.zeros((SIZE, SIZE), np.float32)
wobble_x, wobble_y = (noise(3, 40, 1.0) - 0.5) * 12, (noise(3, 40, 1.0) - 0.5) * 12
yy, xx = (rows + wobble_y) % SIZE, (cols + wobble_x) % SIZE
course = np.floor(yy / SIZE * rows_of).astype(int) % rows_of
for r in range(rows_of):
    cuts = np.sort((np.arange(5) + rng.uniform(-0.25, 0.25, 5)) / 5 + rng.uniform(0, 0.2))
    across = xx / SIZE
    for i in range(5):
        left, right = cuts[i], cuts[(i + 1) % 5] + (1 if i == 4 else 0)
        for wrap in (0, 1):
            u = across + wrap
            inside = (course == r) & (u >= left) & (u < right)
            edge_x = np.minimum(u - left, right - u) * SIZE
            edge_y = np.minimum(yy - r * SIZE / rows_of, (r + 1) * SIZE / rows_of - yy)
            block = np.clip((np.minimum(edge_x, edge_y) - 4) / 9, 0, 1)
            high = np.where(inside, block * rng.uniform(0.8, 1.0), high)
            tone = np.where(inside, rng.uniform(0.72, 1.1), tone)
rough = noise(6, 500, 0.8)
bright = (0.40 + 0.35 * rough) * np.where(high > 0.05, tone, 0.62) * (0.72 + 0.28 * high)
finish("masonry", bright, blur(high * 0.9 + 0.35 * rough, 1.0), 5.0, 1024)

# Plaster and anything else: fine, even grain.
grain = noise(40, 512, 0.4)
finish("grain", 0.62 + 0.16 * (grain - 0.5) + 0.14 * (noise(2, 30, 0.8) - 0.5), blur(grain, 0.7), 2.0, 512)
