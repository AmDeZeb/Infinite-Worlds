# LCE - Larger Worlds

Source patches for Legacy Console Edition that remove the original world-size limits and make worlds effectively unbounded up to ±2.147.483.647blocks (the int tile-coordinate limit). Includes biome-generation tweaks so the world isn't mostly ocean. The 4J codebase is an absolute disaster to work with. I do not blame 4J at allsince Java to C++ direct translation WILL 100% no doubt cause a lot of unintended artifacts. If anything it's a miracle this even ran at 60fps on a PS3. The codebase was kind of taped together, and that was only possible due to the world size limit. Without that limit, you need to rewrite every single storage element, memory calling, guards, etc. which is what we aim to do here.

True signed 64-bit coordinates are deferred: tile positions, chunk keys and packets are all 32-bit int, so ±2³¹ is the practical ceiling for now.

#### Changelogs can be found in changelogs

## Current Status

Patch 5 marks the first official playable build on Windows!

Patch 6 marks the first proof of concept for XBOX360/PS3 porting!

Patch 1 - PS3 marks the first playable build on PS3!

| Goal | Status |
|------|--------|
Remove original world boundaries (>5120×5120) |	Done
Survive around the signed 32-bit coordinate limit without major artifacts | Done (limit set at ±2,000,000,000)
Float-precision fixes (camera, chunk geometry, culling) up to the limit |	Done
Fix Perlin noise overflow / generation issues |	Done
Fix world wide ticking and updates | Done
Stable Far Lands | Done (through gen. mods) |
Play game start-to-finish w/ no bugs | Done |
PS3 / other consoles |	Done |


### Known Issues
1. Shorter effective view distance at roughly 50,000+ blocks (cause not yet found, no idea what it is)
2. Frame-time cost at coordinates in the billions (needs profiling, possibly `MultiPlayerChunkCache`).
3. Some tile renderers may still convert world coordinates to float (piston arms known); symptom is parts of blocks displaced by multiples of 128.
4. Tick skew increasing with coordinates, so updates happen slowly while the world seems to run fine.
5. Entity position packets may still use fixed-point `int` encodings that overflow far below 2·10⁹ (unverified).
6. Entity spawning at large coordinates
7. Possibly structure spawning as well I have not yet found any evidence of structures past the larger coordinates.


### Issue Status
| Issue | Status |
|------|--------|
1 |	Fixed (patch 4)
2 | Fixed (patch 4)
3 |	Fixed (patch 3)
4 |	Fixed (patch 5)
5 | Fixed (patch 4)
6 | Fixed (patch 4)
7 |	Works (Stronghold, Jungle temple, Village)

## Requirements

You need a clean copy of the LCE source that matches the base this patch was generated against.
Currently tested against the one in this repo, any will do with working Windows 32-bit.

## Applying the Patch

```bash
# 1. Get any  clean copy of the matching base source that supports Windows 

# 2. Dry-run the patch
git apply --check ./name.patch

# 3. Apply it (with Terminal active in your base source folder of course)
git apply -p2 ./name.patch
