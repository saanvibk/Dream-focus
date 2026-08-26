from pathlib import Path
from PIL import Image
import numpy as np

ROOT = Path("assets/world")

# Typical gray checkerboard values.
# We only remove neutral gray pixels that match the checker pattern.
BG_COLORS = [
    np.array([204, 204, 204]),
    np.array([238, 238, 238]),
    np.array([192, 192, 192]),
    np.array([224, 224, 224]),
]

TOL = 12


def is_gray_background(rgb):
    rgb = np.asarray(rgb[:3], dtype=np.int16)

    # Must be approximately neutral gray.
    if max(rgb) - min(rgb) > 8:
        return False

    return any(np.max(np.abs(rgb - c)) <= TOL for c in BG_COLORS)


def clean(path):
    img = Image.open(path).convert("RGBA")
    arr = np.array(img)

    h, w = arr.shape[:2]
    alpha = arr[:, :, 3]

    # Candidate checkerboard pixels
    candidate = np.zeros((h, w), dtype=bool)

    for y in range(h):
        for x in range(w):
            candidate[y, x] = is_gray_background(arr[y, x])

    # Only remove candidate pixels connected to the image boundary.
    # This protects gray details inside the actual object.
    from collections import deque

    visited = np.zeros((h, w), dtype=bool)
    q = deque()

    # Start from all border pixels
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

        if x < 0 or x >= w or y < 0 or y >= h:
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


for png in ROOT.rglob("*.png"):
    clean(png)
