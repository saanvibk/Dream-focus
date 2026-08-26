from pathlib import Path
from PIL import Image
import numpy as np
from collections import Counter, deque

ROOT = Path("assets/world")
BACKUP = Path("assets/world_before_checker")

def get_bg_colors(img):
    arr = np.array(img.convert("RGB"))
    h, w = arr.shape[:2]

    # Sample small patches from all 4 corners
    patches = [
        arr[:max(10, h//12), :max(10, w//12)],
        arr[:max(10, h//12), -max(10, w//12):],
        arr[-max(10, h//12):, :max(10, w//12)],
        arr[-max(10, h//12):, -max(10, w//12):],
    ]

    pixels = np.concatenate([p.reshape(-1, 3) for p in patches], axis=0)

    # Checkerboard is usually neutral gray.
    neutral = pixels[np.max(pixels, axis=1) - np.min(pixels, axis=1) <= 10]

    counts = Counter(map(tuple, neutral.tolist()))
    common = [c for c, _ in counts.most_common(8)]

    if len(common) < 2:
        return []

    return common[:2]


def similar(a, b, tolerance=18):
    return np.max(np.abs(a.astype(int) - np.array(b))) <= tolerance


def clean(path):
    img = Image.open(path).convert("RGBA")
    arr = np.array(img)

    h, w = arr.shape[:2]
    bg_colors = get_bg_colors(img)

    if len(bg_colors) < 2:
        print("Skipped:", path)
        return

    candidate = np.zeros((h, w), dtype=bool)

    for y in range(h):
        for x in range(w):
            rgb = arr[y, x, :3]

            if any(similar(rgb, c) for c in bg_colors):
                candidate[y, x] = True

    # Flood fill only from the image edges.
    q = deque()
    visited = np.zeros((h, w), dtype=bool)

    for x in range(w):
        if candidate[0, x]:
            q.append((x, 0))
        if candidate[h - 1, x]:
            q.append((x, h - 1))

    for y in range(h):
        if candidate[y, 0]:
            q.append((0, y))
        if candidate[y, w - 1]:
            q.append((w - 1, y))

    while q:
        x, y = q.popleft()

        if not (0 <= x < w and 0 <= y < h):
            continue

        if visited[y, x] or not candidate[y, x]:
            continue

        visited[y, x] = True
        arr[y, x, 3] = 0

        for nx, ny in (
            (x + 1, y),
            (x - 1, y),
            (x, y + 1),
            (x, y - 1),
        ):
            if 0 <= nx < w and 0 <= ny < h:
                if not visited[ny, nx] and candidate[ny, nx]:
                    q.append((nx, ny))

    Image.fromarray(arr).save(path)
    print("Cleaned:", path)


# Backup once
if not BACKUP.exists():
    import shutil
    shutil.copytree(ROOT, BACKUP)

# TEST ONLY ON ONE FILE FIRST
test_file = ROOT / "nature" / "pond.png"

if test_file.exists():
    clean(test_file)
else:
    print("Test file not found:", test_file)
