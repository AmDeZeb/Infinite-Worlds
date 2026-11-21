# Changelog

Each patch contains all previous patches (patch 2 includes patch 1, patch 3 includes patches 1 and 2, and so on).

## Patch 6 (v0.2.0): Chunk eviction logic (first PoC for console ports)

- Hooks the cache cleanup into the game loop. `Level::tick(shared_ptr<Entity>)` now calls `dimension->biomeSource->update()`, so the biome cache decay and eviction actually run during play. This stops biome data growing forever while you walk. Before this, nothing in these diffs drove `BiomeCache::update()` from the tick path. It was only a few KB per chunk, but the less allocated and reserved RAM, the better, and it was an easy fix.
- Fixes `LevelChunk` initialisation. `sharingTilesAndData = false;` is now set at the top of `LevelChunk::init()` (next to `isDeleted = false;`) and at the start of the "load from save" constructor, both under `#ifdef SHARING_ENABLED`. Previously it was only set at the end of the byteArray blocks constructor, so chunks built through the other paths had an uninitialised flag. That could trigger wrong share/unshare behaviour in `unload()`, the destructor and `setBlocksAndData()`. Two commented-out skyLight/blockLight lines were also removed.
- Re-enables the command-buffer debug print. In `LevelRenderer::updateDirtyChunks()` the `/* ... */` around the throttled `CBuffSize` `DebugPrintf` is removed. It prints the command buffer size in MB every 100 calls. Diagnostic only, no behavioural change. You can re-comment it for release builds (release builds strip it anyway).

## Patch 5 (v0.1.0): Entity coordinate wrapping, precision fixes and further hardening

### Networking
- Fixes entity networking at large coordinates. Entity positions are now encoded as wrapped 32-bit fixed-point values, with unsigned arithmetic for relative movement deltas. The client unwraps received X/Z coordinates relative to the local player's position so entities spawn, move and teleport correctly across the coordinate wrap. Applies to players, regular entities, experience orbs and global entities. True 64-bit entity packets will **not** be implemented.
- `ChunkTilesUpdatePacket` now uses 32-bit integers instead of 16-bit shorts for chunk X/Z coordinates, and packet size calculations are updated.
- `ChunkPos` hashing is replaced with a 64-bit mixing function to improve distribution across large positive and negative coordinates.

### Precision
- Extends double-precision fixes throughout entity positioning, structure generation and rendering. `Tesselator` offsets are now `double`; tile vertex coordinates, piston arm geometry and `Tile::setShape()` use double precision.
- Fixes remaining float-based calculations in falling blocks, minecart placement, TNT, hanging entities, player positioning and structure sphere generation.

### World and chunk handling
- Increases the overworld render grid to 40×40 chunks, sets the maximum concurrent chunk rebuild count to 4, and increases the configured End dimension width to 50.
- Portal and Nether structure boundary calculations now use `__int64`.
- Reworks lighting access in `Level`: removes the per-coordinate lighting cache paths and routes brightness lookups through `getChunk()` instead of indexing the old fixed chunk cache directly.
- Adds more tile-ID bounds checks across collision, material, liquid and rendering-related queries.
- Rewrites nearby chunk polling to use deduplicated `ChunkPos` entries, avoiding duplicate chunk work when multiple players are close together.
- Re-implements chunk eviction for future console support and to keep long play sessions from using excessive memory. Target: 256 MB maximum.

### Hardening
- Further hardens `SparseDataStorage` with Y-bound checks, invalid-pointer checks, exception handling and validation of serialized plane counts.
- Adds more null and tile-ID checks to structure generation and chunk operations.

### Server tick
- Prevents duplicate chunk polling, adds bounds checks to the update-thread chunk list, and makes pending tile tick processing safer.
- Adds periodic `[ticks]` diagnostics (processed and dropped ticks, processing time) and a `[TPS]` logger (average and maximum tick intervals, loaded chunk counts).

## Patch 4 (v0.0.4): Hardening, memory safety and bug fixes

- Adds null/bounds guards on `Tile::tiles[]` across `Level.cpp`, `Region.cpp`, `Entity.cpp`, `ItemEntity.cpp`, `StructurePiece.cpp`, and `Chunk::rebuild` (which also gets a debug print and local `tileIds`).
- Protects `CompressedTileStorage`, `SparseDataStorage` and `SparseLightStorage` against freed pointers via `isBad()` checks and a delayed-free queue on `read()` and destruction.
- Hardens `LevelChunk` with an `isDeleted` flag, a safe destructor, `NULL` checks on upper/lower storage and broken sharing pointers in `unload()`, and stops `setBlocksAndData()` from deleting server-shared storage.
- Eliminates use-after-free crashes in `MultiPlayerChunkCache` by disabling eviction and moving replaced chunks to an `m_graveyard` (keeping full water-chunk setup). Comments out the unshare/compress loops in `MultiPlayerLevel`.
- Fixes `ServerChunkCache` slot-collision unloading, postprocess neighbour checks, lock acquisition (`drop`/`dontDrop`/`tick` with a >2,000 chunk drop threshold) and unloaded-cache cleanup. Removes dead multithreaded save code.
- Resolves `ServerLevel` tick-list bugs (`tickPendingTicks`, `setTimeAndAdjustTileTicks`), adds update-thread `NULL` checks and destructor cleanup, de-duplicates `chunksToPoll`, raises `saveInterval` to 600, disables the aggressive `save()` chunk-drop loop, and adds a `[TPS]` logger to `MinecraftServer`.
- Fixes `RandomLevelSource::buildSurfaces` indexing (`x*16+z`), `PlayerChunkMap` and `TickNextTickData::hashCode` hashing, and `LevelChunk::getBrightness` sky-exposed lighting. Routes `Level::getBrightness` / `getNeighbourBrightnesses` through `getChunk()`.

## Patch 3 (v0.0.3): Large-world camera, geometry and culling precision (PC)

A `float` has 128-block resolution near 2·10⁹. This patch does the camera/chunk subtraction in `double` before narrowing to `float`.

- Chunk command buffers are baked relative to a 1024-block region (`x & 1023`); the draw loop applies `regionOrigin - camera` as a per-chunk translation.
- Tesselator vertex/offset functions and `xo/yo/zo` use `double`; `TileRenderer` world-space geometry uses `double`.
- Gated by `LCE_CHUNK_RELATIVE_CAMERA` (defined in `LevelRenderer.h`; off for PS3, Vita, Orbis and Xbox).
- Chunk clip boxes are stored chunk-relative; `LevelRenderer::cull()` builds each camera-relative box in `double`. Fixes chunks flickering and see-through terrain at coordinates in the billions.

**Manual step:** in `TileRenderer.h`, change `float x, float y, float z` to `double x, double y, double z` in `tesselateTorch`, `tesselateCrossTexture`, `tesselateStemTexture`, `tesselateStemDirTexture` and `tesselateRowTexture`.

## Patch 2 (v0.0.2): Server/client chunk cache and 64-bit data migration

- Server uses a wrapped ring buffer; client uses an LRU cache (`std::unordered_map`) to cut memory overhead and collisions.
- Updates world dimensions in `LevelData`, data types (`__int64`), NBT saving and coordinate limits to support values up to 2,000,000,000 blocks.
- Resolves an infinite generation loop in structures, fixes negative lighting bounds, and removes rendering and network crashes past 32 million XZ. That was the old hard-coded limit added by Notch to prevent DoS attacks in a very early version of the game; 4J used that old build as their reference.
- Removes the vanilla 32-million limit check, updates login/respawn packets, and adds safe coordinate clamping.

## Patch 1 (v0.0.1): Sliding window + modular indexing

- Converts `MultiPlayerChunkCache` and `ServerChunkCache` to a fixed 1024×1024 sliding window using bitmask indexing.
- Rewrites `LevelRenderer` global chunk indexing to use modular arithmetic.
- Raises the concurrent chunk-rebuild limit and command-buffer size.
- Adds a critical section around structure-feature caching for thread safety.
- Uses `VirtualAlloc` for the large cache arrays, plus some null-safety fixes.
