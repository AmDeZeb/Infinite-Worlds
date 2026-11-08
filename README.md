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

## Patch 1 - Sliding Window + Modular Indexing

- Converts `MultiPlayerChunkCache` and `ServerChunkCache` to a fixed 1024×1024 sliding window using bitmask indexing
- Rewrites `LevelRenderer` global chunk indexing to use modular arithmetic
- Raises concurrent chunk rebuild limit and command buffer size
- Adds a critical section around structure feature caching for thread safety
- Uses `VirtualAlloc` for the large cache arrays + some null safety fixes

Issues:
- Actual 64-bit coordinates
- Perlin noise / generation fixes | Fixed |
- Far Lands stability 
- Physics and rendering pipelines

## Patch 2 - Server and Client Chunk Cache & 64bit Migration

- Migrates the server to a wrapped ring-buffer and the client to an LRU cache (`std::unordered_map`) to eliminate memory overhead and collisions.
- Updates world dimensions in `LevelData`, data types (`__int64`), NBT saving, and coordinate limits to support values up to 2,000,000,000 blocks.
- Resovles infinite generation loop in structures, fixed the negative lighting bounds, and eliminated rendering and network crashes past 32 million xz coordinates (hardcoded by Notch in a very early build).
- Removes the vanilla 32-million hard limit check, updated login/respawn packets, and added safe coordinate clamping.

Issues: 
- Physics and rendering pipelines
- Tick skew increasing with coordinates

## Requirements

You need a clean copy of the LCE source that matches the base this patch was generated against.
Currently tested against the one in this repo, any will do with working Windows 32-bit.

## Applying the Patch

```bash
# 1. Get any  clean copy of the matching base source that supports Windows 

# 2. Dry-run the patch
git apply ./name.patch

# 3. Apply it (with Terminal active in your base source folder)
git apply ./name.patch
