# LCE Large Worlds

Source patches for Legacy Console Edition that remove the original world-size limits and make worlds effectively unbounded up to ±2.147.483.647blocks (the int tile-coordinate limit). Includes biome-generation tweaks so the world isn't mostly ocean. The 4J codebase is an absolute disaster to work with. I do not blame 4J at allsince Java to C++ direct translation WILL 100% no doubt cause a lot of unintended artifacts. If anything it's a miracle this even ran at 60fps on a PS3. The codebase was kind of taped together, and that was only possible due to the world size limit. Without that limit, you need to rewrite every single storage element, memory calling, guards, etc. which is what we aim to do here.

True signed 64-bit coordinates are deferred: tile positions, chunk keys and packets are all 32-bit int, so ±2³¹ is the practical ceiling for now.

## Current Status

Patch 5 marks the first official playable build on Windows!

Patch 6 marks the first proof of concept for XBOX360/PS3 porting!

| Goal | Status |
|------|--------|
Remove original world boundaries (>5120×5120) |	Done
Survive around the signed 32-bit coordinate limit without major artifacts | Done (limit set at ±2,000,000,000)
Float-precision fixes (camera, chunk geometry, culling) up to the limit |	Done
Fix Perlin noise overflow / generation issues |	Done
Fix world wide ticking and updates | Done
Stable Far Lands | Done (through gen. mods) |
Play game start-to-finish w/ no bugs | Done |
PS3 / other consoles |	In progress |

## Patches

The n-th patches contain their previous patches as well (so patch 2 includes patch 1, patch 3 includes patch 1 and 2 etc.).

### Patch 1 (v0.0.1): Sliding window + modular indexing
Converts MultiPlayerChunkCache and ServerChunkCache to a fixed 1024×1024 sliding window using bitmask indexing.

Rewrites LevelRenderer global chunk indexing to use modular arithmetic.

Raises the concurrent chunk-rebuild limit and command-buffer size.

Adds a critical section around structure-feature caching for thread safety.

Uses VirtualAlloc for the large cache arrays, plus some null-safety fixes.


### Patch 2 (v0.0.2): Server/client chunk cache and 64-bit data migration
Server uses a wrapped ring buffer; client uses an LRU cache (`std::unordered_map`) to cut memory overhead and collisions.

Updates world dimensions in `LevelData`, data types (`__int64`), NBT saving and coordinate limits to support values up to 2,000,000,000 blocks.

Resolves an infinite generation loop in structures, fixes negative lighting bounds, and removes rendering and network crashes past 32 million XZ, the old hard-coded limit by Notch to prevent DoS attacks in a very early version of the game. 
4J used that old build as their reference.

Removes the vanilla 32-million limit check, updates login/respawn packets, and adds safe coordinate clamping.


### Patch 3 (v0.0.3): Large-world camera, geometry and culling precision (PC)

A `float` has 128-block resolution near 2·10⁹. This patch does the camera/chunk subtraction in double before narrowing to float:

Chunk command buffers are baked relative to a 1024-block region (x & 1023); the draw loop applies (`regionOrigin - camera`) as a per chunk translation.

Tesselator vertex/offset functions and `xo/yo/zo` use `double`; `TileRenderer` world-space geometry uses `double`.

Gated by `LCE_CHUNK_RELATIVE_CAMERA` (defined in `LevelRenderer.h`; off for PS3, Vita, Orbis and Xbox).

Manual step: in `TileRenderer.h`, change float x, float y, float z to double x, double y, double z in `tesselateTorch`, `tesselateCrossTexture`, `tesselateStemTexture`, `tesselateStemDirTexture`, `tesselateRowTexture`.

Chunk clip boxes are stored chunk relative; `LevelRenderer::cull()` builds each camera-relative box in `double`. Fixes chunks flickering and see-through terrain at coordinates in the billions.

### Patch 4 (v0.0.4): Hardening, memory safety and bug fixes
Adds null/bounds guards on `Tile::tiles[]` across `Level.cpp`, `Region.cpp`, `Entity.cpp`, `ItemEntity.cpp`, `StructurePiece.cpp`, and `Chunk::rebuild` (which also gets a debug print and local `tileIds`).

Protects `CompressedTileStorage`, `SparseDataStorage`, and `SparseLightStorage` against freed pointers via `isBad()` checks and a delayed-free queue on `read()` and destruction.

Hardens `LevelChunk` with an `isDeleted` flag, safe destructor, `NULL` checks on upper/lower storage, broken sharing pointers in `unload()`, and stops `setBlocksAndData()` from deleting server-shared storage.

Eliminates use-after-free crashes in `MultiPlayerChunkCache` by disabling eviction and moving replaced chunks to an `m_graveyard` (keeping full water-chunk setup), and comments out the unshare/compress loops in `MultiPlayerLevel`.

Fixes `ServerChunkCache` slot-collision unloading, postprocess neighbour checks, lock acquisition (`drop`/`dontDrop`/`tick` with a >2,000 chunk drop threshold), unloaded-cache cleanup, and removes dead multithreaded save code.

Resolves `ServerLevel` tick-list bugs (`tickPendingTicks`, `setTimeAndAdjustTileTicks`), adds update-thread `NULL` checks and destructor cleanup, de-duplicates `chunksToPoll`, raises `saveInterval` to 600, disables the aggressive `save()` 
chunk-drop loop, and adds a `[TPS]` logger to `MinecraftServer`.

Fixes `RandomLevelSource::buildSurfaces` indexing (`x*16+z`), `PlayerChunkMap` and `TickNextTickData::hashCode` hashing, `LevelChunk::getBrightness` sky-exposed lighting, and routes `Level::getBrightness` / `getNeighbourBrightnesses` 
through `getChunk()`.


### Patch 5 (v0.1.0): Entity coordinate wrapping, precision fixes and further hardening

Fixes entity networking at large coordinates. Entity positions are now encoded using wrapped 32-bit fixed-point values, with unsigned arithmetic for relative movement deltas. The client unwraps received X/Z coordinates relative to the local player's position so entities spawn, move and teleport correctly across the coordinate wrap. Applies to players, regular entities, experience orbs and global entities. True 64-bit entity packets will NOT be implemented.

Changes `ChunkTilesUpdatePacket` to use 32-bit integers instead of 16-bit shorts for chunk X/Z coordinates, and updates packet size calculations. Replaces `ChunkPos` hashing with a 64-bit mixing function to improve distribution across large positive and negative coordinates.

Extends double-precision fixes throughout entity positioning, structure generation and rendering. `Tesselator` offsets are now `double`; tile vertex coordinates, piston arm geometry and `Tile::setShape()` use double precision. Also fixes remaining float-based calculations in falling blocks, minecart placement, TNT, hanging entities, player positioning and structure sphere generation.

Changes chunk and world handling: increases the overworld render grid to 40×40 chunks, sets the maximum concurrent chunk rebuild count to 4, and increases the configured End dimension width to 50. Updates portal and Nether structure boundary calculations to use `__int64`.

Reworks lighting access in `Level`: removes the per-coordinate lighting cache paths and routes brightness lookups through `getChunk()` instead of directly indexing the old fixed chunk cache. Adds additional tile-ID bounds checks across collision, material, liquid and rendering-related queries. Rewrites nearby chunk polling to use deduplicated `ChunkPos` entries, avoiding duplicate chunk work when multiple players are close together.

Further hardens `SparseDataStorage` with Y-bound checks, invalid-pointer checks, exception handling and validation of serialized plane counts. Adds additional null and tile-ID checks to structure generation and chunk operations.

Improves server tick handling by preventing duplicate chunk polling, adding bounds checks to the update-thread chunk list, and making pending tile tick processing safer. Adds periodic `[ticks]` diagnostics showing processed and dropped ticks and processing time, plus a `[TPS]` logger reporting average and maximum tick intervals and loaded chunk counts.

Re-implements chunk eviction for future console support and to make sure long play sessions do not cause excessive memory usage. We are aiming for 256MB maximum. 

### Patch 6 (v0.2.0): Introduces chunk eviction logic (First PoC for console ports!)

Hooks the cache cleanup into the game loop. `Level::tick(shared_ptr<Entity>)` now calls `dimension->biomeSource->update()`, so the biome cache decay and eviction actually run during play. This is the part that stops biome data growing forever while you walk. Before this, nothing in these diffs drives `BiomeCache::update()` from the tick path. It was only a few Kb per chunk, but the less allocated and reserved RAM, the better, besides that it was an easy fix.

Fixes `LevelChunk` initialisation. `sharingTilesAndData = false;` is now set at the top of `LevelChunk::init()` (next to `isDeleted = false;`) and at the start of the “load from save” constructor, both under `#ifdef SHARING_ENABLED`. It was previously set only at the end of the byteArray blocks constructor, so chunks built through the other paths had an uninitialised flag. That could trigger wrong share or unshare behaviour in `unload()`, the destructor and `setBlocksAndData()`. Two commented-out skyLight/blockLight lines were also removed.

Re-enables the command-buffer debug print. In LevelRenderer::updateDirtyChunks() the /* ... */ around the throttled CBuffSize DebugPrintf is removed. It prints the command buffer size in MB every 100 calls. This is a diagnostic only, with no behavioural change, and you can re-comment it for release builds, release builds take it out anyway. 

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
