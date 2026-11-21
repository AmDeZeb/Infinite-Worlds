# PS3 Port Changelog

Changes needed to run the PC large-world patches on PS3. Each entry is one PS3 patch (checkpoint), newest first.

**Conventions**
- PS3 patch N contains all earlier PS3 patches, and is based on a named PC patch.
- Every entry uses the same sections, and any section with nothing to report is omitted:
  **Scope**, **Platform gating**, **Compiler compatibility**, **Memory budget**, **Behaviour changes**, **Platform fixes**, **Diagnostics**, **Excluded from this patch**, **Not ported / differs from PC**, **Known issues**.
- Tunable values live in the **Memory budget** table of each entry. A later entry only lists the rows that changed.
- Next entry: copy the template at the bottom of this file.

---

## PS3 Patch 1 (checkpoint 1)

**Based on:** PC checkpoint 6 (v0.2.0)

### Scope

| | PC cp6 | PS3 patch 1 |
|---|---|---|
| Files touched | 88 (87 modified + `MemLog.h`) | 116 (115 modified + `MemLog.h`) |
| Identical code to PC | n/a | 55 of PC's 88 files |
| Differs from PC | n/a | 33 of PC's 88 files |
| PS3-only edits | n/a | 28 files |

Method: added lines compared per file, ignoring comments and whitespace.

**Carried over from PC unchanged:**
- **Rendering and geometry:** `Tesselator.cpp/.h`, `TileRenderer.cpp/.h`, `TntRenderer.cpp`, which is the whole double-precision work from PC patches 3 and 5.
- **Entity networking and tracking:** `TrackedEntity.cpp`, `ServerPlayer.cpp`, `ClientConnection.cpp`.
- **Biome and structures:** `BiomeCache.cpp`, `StructureFeature.cpp/.h`.
- **World and entities:** `Region.cpp`, `Mob.cpp`, `HangingEntity.cpp`, `ItemEntity.cpp`, `PistonBaseTile`, `SparseLightStorage.cpp`.
- **Smaller one-liners:** about 30 more, such as the `__int64`/`double` fixes in the Nether, Stronghold and Village pieces.

### Platform gating
- The 119 `#ifdef _LARGE_WORLDS` gates across 47 modified files became `#if defined(_LARGE_WORLDS) || defined(__PS3__)`, so PS3 compiles the large-world paths.
- Areas covered:
  - **Chunk caches:** `ServerChunkCache`, `ChunkSource`, `Level`, `LevelChunk`, `PlayerChunkMap`.
  - **Packets:** `AddEntityPacket`, `AddMobPacket`, `ChunkTilesUpdatePacket`, `LoginPacket`, `RespawnPacket`, `TileUpdatePacket`, `TeleportEntityPacket`.
  - **Save and storage:** `ConsoleSaveFileOriginal/Split`, `DirectoryLevelStorage`, `MapItem`, `MapItemSavedData`.
  - **Features, rendering and client:** `Stronghold`, `NetherBridge`, `Village`, `GameRenderer`, `Minimap`, `Textures`, `Minecraft.cpp`, `PlayerConnection`, `UIScene_CreateWorldMenu`.
- `UIScene_LaunchMoreOptionsMenu`: the world-size selector is hidden on PS3. The gate is now `_LARGE_WORLDS && !__PS3__`, wrapped in a new `LMO_WORLD_SIZE_UI` macro.
- `LCE_CHUNK_RELATIVE_CAMERA` is defined unconditionally in `LevelRenderer.h`. PC switches it off for PS3, Vita, Orbis and Xbox.
- `LevelRenderer.cpp` tracks the last region (`lastRX/RY/RZ`) and calls `RenderManager.CBuffCall(list, newRegion)`. PC always passes `true`.
- The SPU rebuild paths are disabled with `#if defined __PS3__ && !defined DISABLE_SPU_CODE && 0`.

### Compiler compatibility
- **Lambdas became `static inline` helpers:**
  - `isSafePtr` and `isValidStoragePtr` in `LevelChunk.cpp`.
  - `isBadPtr` in `CompressedTileStorage.cpp` and `SparseDataStorage.cpp`.
  - `isLiquidTile` in `StructurePiece.cpp`.
- **`auto`:** replaced by `AUTO_VAR(...)` or explicit types such as `CacheIter`.
- **Local structs:** moved to anonymous namespaces (`EvictCandidate`, `EvictFarthest`, `UnloadedCand`).
- **`nullptr`:** became `NULL` in `LevelChunk` and `Consoles_App`.
- **64-bit types:**
  - `__int64` became `int64_t`/`__uint64`, with `<stdint.h>` on PS3 (`<cstdint>` elsewhere).
  - `std::min`/`max` calls in `LevelData` got `(__int64)` casts.
  - `_int64` in `DerivedLevelData::getXZSize` was corrected to `__int64`.
- **SEH:** the `__try/__except` blocks in `CompressedTileStorage::get` and `SparseDataStorage` are wrapped in `#ifndef __PS3__`. Pointer sanity checks replace them.
- **Thread-local storage:**
  - `Chunk.cpp` uses `pthread_key`/`pthread_once` for the per-thread `tileIds` buffer.
  - It creates a `Tesselator` per thread (`Tesselator::CreateNewThreadStorage`) if none exists.
  - `BiomeDecorator`'s `level`, `random`, `xo` and `zo` became `static __thread` (`thread_local` elsewhere).
- **Atomics:** `ServerChunkCache.cpp` has a `ps3_compat` namespace with 32/64-bit atomics built on `cellAtomic*` plus `__lwsync`. The `PS3_ATOMIC_INT`/`BOOL`/`INT64` macros map to `std::atomic` elsewhere.
- **Sleep:** `Sleep()` maps to `sys_timer_usleep` on PS3.
- **Allocation:** `RandomLevelSource` uses `new[]` and `memset` for the chunk block buffer on PS3, freed afterwards. PC keeps `XMemSet128`.
- **Format specifiers:** log formats use `%lld` for 64-bit values.

### Memory budget

| Setting | PC cp6 | PS3 patch 1 |
|---|---|---|
| `ServerChunkCache` window (`XZSIZE`) | 1024×1024 | 64×64 |
| Chunk cache allocation | `VirtualAlloc` | `calloc`/`free` on PS3 (`CHUNK_CACHE_ALLOC`/`FREE`) |
| `UNLOADED_KEEP_MS` | 20000 | 1000 |
| `UNWATCHED_DROP_RADIUS` | 24 | 12 |
| `MultiPlayerChunkCache::MAX_CACHED_CHUNKS` | 1024 | 64 |
| `DROPPED_KEEP_RADIUS` | 20 | 10 |
| `MAX_EVICTIONS_PER_SCAN` | 512 | 128 |
| `GRAVEYARD_GRACE_MS` | 15000 | 2000 |
| `MAX_COMMANDBUFFER_ALLOCATIONS` | 1 GiB | 40 MB (large-world branch, now taken on PS3); the `#else` branch is 160 MB |
| `MAX_CONCURRENT_CHUNK_REBUILDS` | 4 | 1 |
| Render grid (overworld / nether / end) | 40 / 44 / n/a | 16 / 16 / 16 |
| `PLAYER_VIEW_DISTANCE` | 18 (original large worlds) | 4 under `_LARGE_WORLDS`, 16 on PS3; `PLAYER_RENDER_AREA` 256 |
| `PlayerChunkMap::MAX_VIEW_DISTANCE` | 30 | 16 |
| `PlayerList` default view distance | n/a | 4 |

### Behaviour changes
- **`MultiPlayerLevel`:** the PC patch comments out the unshare/compress loops. PS3 keeps them active: a 64-iteration loop calling `compressLighting()`, `compressBlocks()` and `compressData()` on each loaded chunk.
- **`ServerChunkCache`:**
  - The slot CAS (`compare_exchange_strong`) is used only where `std::atomic` exists. PS3 uses its own path.
  - `PIXBeginNamedEvent` markers wrap the compress, recheck-gaps, lava-light, post-process and flush phases.
  - The Windows-only heap-minimise and `MemLog` tick logging are removed.
- **`ServerChunkCache.h`:** declarations are made explicit (`hasChunk`, `drop`, `create`, `getChunk`, `getChunkLoadedOrUnloaded`, `getCache`, `load`, `save`, `tick`, `shouldSave`, `gatherStats`).
- **`MultiPlayerChunkCache`:**
  - The water-chunk setup and iterator code is rewritten without `auto`.
  - `evictChunks` uses `int64_t` throughout.
  - The graveyard scan adds a `chunk != NULL` check.
  - `v->m_csTileEntities` replaces `LevelChunk::m_csTileEntities`.

### Platform fixes
- **`Ps3Stubs.cpp` `VirtualAlloc`/`VirtualFree`:**
  - Allocation flags are tested as bit masks.
  - The commit size is rounded to 1 MB.
  - The virtual size is clamped to 128 MB and rounded to 32 MB.
  - Failures return `NULL` with a logged error instead of asserting.
  - Appending memory on commit is made safe.
  - `MEM_RELEASE` is now implemented through `sys_vm_unmap`.
- **`SQRNetworkManager_PS3`:** adds an offline check using `sceNpManagerGetStatus`. It goes offline or fails initialisation if the NP status is not online.
- **`SonyCommerce_PS3`:** adds licence-callback logging. It calls `CheckForTrialUpgradeKey_Callback(NULL, true)` directly.
- **`PS3_Minecraft.cpp`:** the trophy-init wait loop is skipped (`while(false && …)`).
- **`PS3LeaderboardManager`:** `CloseSession()` is disabled by an early `return` and commented-out blocks.
- **`UIScene_LoadOrJoinMenu`:** adds save-info logging and calls `GetSavesInfo` on init.



```
