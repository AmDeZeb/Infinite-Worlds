# LCE Large Worlds (64-bit goal)

Source patches for Minecraft Legacy Console Edition aimed at removing the original world size limits and eventually supporting signed 64-bit coordinates, making the worlds essentially infinite. With added biome generation tweaks to prevent the world just being an ocean.

## Current Status

| Goal | Status |
|------|--------|
| Remove original world boundaries (>5120×5120) | Done |
| Survive past signed 32-bit limits without major artifacts | In progress |
| True signed 64-bit world coordinates | Planned |
| Fix Perlin noise overflow / generation issues | Planned |
| Stable Far Lands | Planned |

## Patch 1 – Sliding Window + Modular Indexing

- Converts `MultiPlayerChunkCache` and `ServerChunkCache` to a fixed 1024×1024 sliding window using bitmask indexing
- Rewrites `LevelRenderer` global chunk indexing to use modular arithmetic
- Raises concurrent chunk rebuild limit and command buffer size
- Adds a critical section around structure feature caching for thread safety
- Uses `VirtualAlloc` for the large cache arrays + some null safety fixes

Issues:
- Actual 64-bit coordinates
- Perlin noise / generation fixes | Fixed |
- Far Lands stability | Fixed |
- Physics and rendering pipelines

## Requirements

You need a clean copy of the LCE source that matches the base this patch was generated against.
Currently tested against the one in this repo, any will do with working Windows 32-bit.

## Applying the Patch

```bash
# 1. Get a clean copy of the matching base source

# 2. Dry-run the patch
git apply --check path/to/this/repo/patches/name.patch

# 3. Apply it
git apply path/to/this/repo/patches/name.patch
