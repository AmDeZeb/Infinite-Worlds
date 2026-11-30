# PS3 Port Changelog

Changes needed to run the PC large-world patches on PS3. Each entry is one PS3 patch (checkpoint), newest first.

**Conventions**
- PS3 patch N contains all earlier PS3 patches, and is based on a named PC patch.
- Every entry uses the same sections, and any section with nothing to report is omitted:
  **Scope**, **Platform gating**, **Compiler compatibility**, **Memory budget**, **Behaviour changes**, **Platform fixes**, **Diagnostics**, **Excluded from this patch**, **Not ported / differs from PC**, **Known issues**.
- Tunable values live in the **Memory budget** table of each entry. A later entry only lists the rows that changed (patch 1 lists the full set).
- Next entry: copy the template at the bottom of this file.

---

## PS3 Patch 2 (checkpoint 2)

**Based on:** PC checkpoint 6 (v0.2.0), carried over from patch 1. The patch itself does not name a newer PC base, so confirm this if the PC side moved.

**Theme:** frame-hitch profiling, save-file and region-file hardening, a second double-precision sweep, and retuned view distance, render grid and chunk caches.

### Scope

| | PS3 patch 1 | PS3 patch 2 |
|---|---|---|
| Files touched | 116 (115 modified + `MemLog.h`) | 150 (148 modified + `FileLog.h` + `MemLog.h`) |
| Unchanged since patch 1 | n/a | 82 (81 modified + `MemLog.h`) |
| Changed since patch 1 | n/a | 31 |
| Newly touched | n/a | 37 (36 modified + new `FileLog.h`) |
| Dropped | n/a | 3 |

Method: per-file blob hashes compared first, then added and removed lines per file. `PS3_GAME/` (1176 files) is identical in both patches and is not counted, as in patch 1. The PC patch was not supplied for this entry, so the "identical to PC / differs / PS3-only" split from patch 1 is not recomputed.

**Changed since patch 1 (31):**
- **Rendering and client loop:** `LevelRenderer.cpp/.h`, `GameRenderer.cpp`, `Minecraft.cpp`, `TileRenderer.cpp`, `Chunk.cpp`, `ClientConnection.cpp`, `Consoles_App.cpp`.
- **Chunk caches and levels:** `ServerChunkCache.cpp/.h`, `MultiPlayerChunkCache.cpp/.h`, `MultiPlayerLevel.cpp`, `Level.cpp`, `LevelChunk.cpp/.h`, `SparseDataStorage.cpp`.
- **Server and players:** `MinecraftServer.cpp`, `PlayerList.cpp`, `ServerPlayer.cpp`, `Player.cpp`.
- **Platform and save:** `Ps3Stubs.cpp`, `PS3_Minecraft.cpp`, `ConsoleSaveFileOriginal.cpp`.
- **World and entities:** `LiquidTileDynamic.cpp`, `HeavyTile.cpp`, `EggTile.cpp`, `PrimedTnt.cpp`, `TeleportEntityPacket.cpp`, `BiomeSource.cpp`, `IslandLayer.cpp`.

**Newly touched (37):**
- **Save and region storage:** `RegionFile.cpp`, `RegionFileCache.cpp/.h`, `McRegionChunkStorage.cpp/.h`, `ConsoleSaveFileInputStream.cpp`, `ConsoleSaveFileOutputStream.cpp`.
- **Double-precision sweep (24 files):** `FallingTile.cpp`, `LiquidTile.cpp`, `MobSpawner.cpp/.h`, `Path.cpp`, `PathFinder.cpp`, `TorchTile.cpp`, `DiodeTile.cpp`, `FurnaceTile.cpp`, `NotGateTile.cpp`, `BedItem.cpp`, `BedTile.cpp`, `BoatItem.cpp`, `BucketItem.cpp`, `Blaze.cpp`, `Ghast.cpp`, `Zombie.cpp`, `DoorInteractGoal.cpp`, `EnchantmentTableEntity.cpp`, `SpikeFeature.cpp`, `AddExperienceOrbPacket.cpp`, `AddGlobalEntityPacket.cpp`, `FallingTileRenderer.cpp`, `ItemFrameRenderer.cpp`.
- **Client and networking:** `Connection.cpp`, `SoundEngine.cpp`, `UIController.cpp`, `Options.cpp`, `Console_Utils.cpp`.
- **New file:** `FileLog.h`.

### Platform gating
- `MinecraftServer::stopServer` now waits for the storage manager to go idle on PS3 too (`_DURANGO || __ORBIS__ || __PSVITA__ || __PS3__`) before levels are destroyed.
- `ServerChunkCache`: the new save paths for parked (unloaded) chunks sit inside `_LARGE_WORLDS || __PS3__`.

### Compiler compatibility
- **Thread-local scratch buffers:** `LC_TLS_BUF` in `LevelChunk.h` is `static __thread` on PS3 and `static thread_local` elsewhere. `LevelChunk.cpp` uses it for the block-ID scratch buffer.
- **Allocation pairs:** `delete [] inData.data` and `delete[] compData` now match their `new[]`. `ConsoleSaveFileOriginal` also deletes `allFilesInSave`.
- **Declarations:** `ServerChunkCache.h` no longer re-declares `tick`, `shouldSave` and `gatherStats` in the large-world block (patch 1 had added them).
- **Signatures:** `MobSpawner::finalizeMobSettings` takes `double xx, yy, zz` (header and source).
- **Format specifiers:** the new timing logs print 64-bit values with `%llu` and explicit `unsigned long long` casts.
- **`nullptr`:** one more `nullptr` became `NULL` in `Consoles_App.cpp`.

### Memory budget
Only rows that changed since patch 1. All other rows from patch 1 are unchanged, including the 40 MB command buffer, 1 concurrent rebuild, 64×64 `XZSIZE` and `MAX_VIEW_DISTANCE` 16.

| Setting | PS3 patch 1 | PS3 patch 2 |
|---|---|---|
| `UNLOADED_KEEP_MS` (PS3) | 1000 | 20000 (same as non-PS3) |
| `UNWATCHED_DROP_RADIUS` (PS3) | 12 | 18 (non-PS3 is 24) |
| `purgeUnloaded` minimum interval | 1000 ms | 2000 ms |
| `MultiPlayerChunkCache::MAX_CACHED_CHUNKS` | 64 | 196 |
| `EVICT_RADIUS` | 24 | 14 |
| `DROPPED_EVICT_DELAY_MS` | 2000 | 5000 |
| `EVICT_SCAN_INTERVAL_MS` | 500 | 2000 |
| `MAX_EVICTIONS_PER_SCAN` | 128 | 8 |
| `GRAVEYARD_GRACE_MS` | 2000 | 3000 |
| Render grid (overworld / nether / end) | 16 / 16 / 16 | 34 / 22 / 16 |
| `PLAYER_VIEW_DISTANCE` (`_LARGE_WORLDS` / PS3) | 4 / 16 | 6 / 6 |
| `PLAYER_RENDER_AREA` (PS3) | 256 | 144 (`6 * 6 * 4`) |
| `PlayerList` default view distance | 4 | 6 |
| `MultiPlayerChunkCache` fast cache (new) | n/a | 64×64 = 4096 chunk pointers |

### Behaviour changes
- **`ServerChunkCache` saving:**
  - A chunk is saved only if `shouldSave(false)` is true (`save()`, `saveEntities()`, `setUnsaved(false)`), and the save now happens just before the chunk is deleted from the unloaded cache (destructor, `purgeUnloaded`) or unloaded from the drop queue.
  - The drop queue is processed in a loop of up to 4 chunks per tick, with the pop done under `m_csLoadCreate`.
  - The flush path also saves entities for parked chunks (`m_unloadedSince`), and the save-all progress count is clamped to at least 1 so progress cannot divide by zero.
  - The "Compressing lighting/blocks" PIX marker is removed, along with the `[SCC-CREATE]` and `[SCC] client cache` logs.
- **`MultiPlayerChunkCache`:** a direct-mapped fast cache (`x & 63`, `z & 63`) is checked before the locked map lookup. It is cleared on eviction, graveyard moves and removal, and published with `__lwsync()` on PS3. The periodic `lastAccessTick` refresh in lookups is gone.
- **`MultiPlayerLevel`:**
  - The re-entry loop now erases processed entries and skips removed entities.
  - `entityRemoved` clears `reEntries`, `forced` and `entitiesById` for removed non-player entities.
  - `doSetTileAndData` drops the 4J comments but keeps the host-only `sendTileUpdated` and `tileUpdated` calls for visually important changes.
- **`Connection::tick`:** incoming packets are popped one at a time under `incoming_cs` (patch 1 batched them into a vector). On PS3, once the game has started, the client-side listener is limited to 8 ms of packet handling per tick (`LCE_PACKET_BUDGET_US`); the rest waits for the next tick. `ClientConnection` sets `g_lcePacketBudgetEnabled = app.GetGameStarted()`.
- **Lighting (`Level.cpp`):**
  - The per-thread light cache is rewritten around position-tagged entries with write-back on eviction, plus cached blocking and emission values.
  - `checkLight` propagation is reworked to push neighbours with the brightness they were queued at, and the cache origin is stored in a meta slot.
  - There is an early-out for `block >= 15`.
  - `LevelChunk` reads block IDs once into a thread-local buffer instead of calling `get()` per block, in the emissive scan and the chest-orientation fix-up.
- **Water flow (`LiquidTileDynamic`):** the slope search is replaced by a depth-pruned search capped at depth 4 (`getSlopeDistancePruned`, `isBlockedOrSource`). Flow checks return false outside loaded chunks and the build height.
- **Falling blocks:**
  - `FallingTile` gets a client-side landing scan between `yo` and `y`.
  - It honours `cancelDrop`, drops with the block's aux value, and saves the `Time` tag clamped to 255.
  - `HeavyTile::isFree` returns false for out-of-range or NULL tile IDs, and `checkSlide` requires `y > 0`.
- **Fixed-point packets:** `AddExperienceOrbPacket`, `AddGlobalEntityPacket` and `TeleportEntityPacket` convert `coord * 32` through `toWrappedFixedPoint` (floor in 64-bit, then wrap to 32-bit) instead of an `int` conversion that overflows far from the origin.
- **Second double-precision sweep:** `0.5f`-style offsets and `float` locals became `double` in 24 newly touched files (list under Scope). `TileRenderer` now has the same treatment for torch, stem, stem-direction, row-texture and flower-pot tesselation. `ItemFrameRenderer` and `FallingTileRenderer` compute their translate offsets in `double`.
- **Rendering:**
  - Fog start distance is `renderDistance` (was a fixed `5.0f`), and `GL_FOG_END` is scaled by 0.8 or 0.5 in the two branches.
  - `LevelRenderer` clamps the requested render distance to `MAX_LEVEL_RENDER_SIZE[dim]`.
  - Rebuilds can run on SPU through `rebuild_SPU()` when `g_lceSpuRebuild` is set, and sleep `g_lceRebuildSleepMs` after a rebuild when no chunk is very near.
  - Under `_CRITICAL_CHUNKS`, dirty-chunk pushes carry a non-critical bit (`0x10000000`).
  - The `[DUP]` SPU debug and the `RELATIVE_CAMERA` `printf`s are removed.
- **World generation:**
  - `IslandLayer` land chance goes from `nextRandom(6) == 0` (1 in 6, patch 1) to `nextRandom(5) < 2` (2 in 5).
  - `BiomeSource::getIsMatch` allows up to 50% ocean (was 15%). The 0.0015 biome-presence threshold is unchanged from patch 1.
- **Server shutdown and saves:** `stopServer` calls `McRegionChunkStorage::WaitForAllSaves()` after `saveAllChunks()`. `McRegionChunkStorage`'s destructor and `flush()` also wait.
- **Defaults:** `Options` default `flySpeed` goes from 1 to 8.0f. This is not PS3-gated, so it applies to every platform in a shared tree.

### Platform fixes
- **`ConsoleSaveFileOriginal`:**
  - Heap commits are bounds-checked against `MAX_PAGE_COUNT` and fail to NULL instead of asserting.
  - A failed or corrupt decompress now zeroes the heap and writes a fresh header.
  - Seek, read and write are clamped and checked (negative offsets, past-end writes, overflow of the needed heap size).
  - Writes and reads wait for storage to go idle through a new `WaitForStorageIdleLocked` helper, which releases the save lock while it sleeps.
  - The destructor waits for storage idle, decommits the heap and frees the file list.
- **`RegionFile`:**
  - Null and size guards throughout, and `close()` is idempotent.
  - `write()` holds save access and releases it on every early exit.
  - Sector scans and frees are bounds-checked.
  - `writeFile` results are checked when growing the file, with `insertInitialSectors()` for an empty file.
  - `compData` is freed on all paths.
- **`RegionFileCache`:** a global critical section guards `_getRegionFile` and `_clear`. `Lock`, `Unlock` and `ScopedLock` are exposed, and a NULL save file returns NULL (size delta 0).
- **`ConsoleSaveFileInputStream` / `OutputStream`:** byte counters are initialised and zero-length and NULL buffers are handled. The buffer argument is now `b.data` (it was `&b.data`), and the `assert` is now `offset <= b.length && length <= b.length - offset`.
- **`Ps3Stubs.cpp`:**
  - `DeleteCriticalSection` ignores NULL. On `0x8001000a` (busy) it locks for up to 50 ms, unlocks and retries instead of asserting.
  - `VirtualAlloc` failures are also written through `FileLog`.
- **`SoundEngine`:**
  - The `m_bHeardTrackA` memset is fixed (`sizeof(bool) * (iEndMax + 1)`).
  - Music paths are built in one place with a `PS3_MUSIC_SUBDIR` macro (default `"music/"`).
  - A stream that fails to open logs, waits 5 s and returns to idle.
  - The stream is closed only if it is open.
- **`ServerPlayer`:** the `flags` bitset is zeroed (`memset(flags, 0, (2048 / 32) * sizeof(unsigned int))`).

### Diagnostics
- **`FileLog.h` (new):** `FileLog(fmt, ...)` writes to tty (`SYS_TTYP_USER1`) and appends to the first writable of `/dev_hdd0/tmp/mc_log.txt`, `/dev_usb000/mc_log.txt`, `/dev_hdd0/mc_log.txt`. Override with `FILELOG_PATHS`. Each call opens, appends and closes the file. Non-PS3 builds use `fopen` on the same paths.
- **`FileLog` call sites:** startup checkpoints in `PS3_Minecraft.cpp` (`main start`, license check and loop), `[MEM after loadLevel]` in `MinecraftServer`, and `VirtualAlloc` failures.
- **Hitch timers (PS3 only, via `app.DebugPrintf`):**

  | Tag | Where | Threshold |
  |---|---|---|
  | `[MAIN-HITCH]`, `[MAIN-PERF]` | `PS3_Minecraft.cpp` main loop | `g_lceHitchMs`, plus a 2 s average/max report |
  | `[RUN-HITCH]`, `[RUN-PERF]` | `Minecraft::run` | `g_lceHitchMs`, plus a 2 s report |
  | `[TICK-HITCH]` | `Minecraft::tick` | 10 ms |
  | `[CS-STALL]` | `m_setLevelCS` lock | 2 ms |
  | `[GR-HITCH]`, `[SKYCULL]` | `GameRenderer` | `g_lceHitchMs` / 10 ms |
  | `[MPLVL-HITCH]` | `MultiPlayerLevel::tick` | 10 ms |
  | `[CONN-HITCH]`, `[CONN-FREE]`, `[CC-HITCH]`, `[TILEUPD-HITCH]` | `Connection` / `ClientConnection` | 10 ms / 5 ms / 10 ms / 10 ms |
  | `[LIGHT-HITCH]` | `Level::checkLight` | 5 ms |
  | `[UITICK-HITCH]`, `[UI-HITCH]` | `UIController`, main loop | 10 ms / 5 ms |
  | `[MUSIC-HITCH]`, `[RUNMIDDLE-CALL]`, `[PAUSECHK-HITCH]` | main loop | 2 ms / 20 ms / 2 ms |

- **`LevelRenderer` profiler:** `LCE_PERF_SCOPE` counters (cull, render check, entities, sky, clouds, dirty, rebuild) and `[HITCH]`/`[PERF]` reports. A config reader for `/dev_hdd0/game/NPEB01899/USRDIR/lce_cfg.txt` (path overridable with `LCE_CFG_FILE`) takes `spu_rebuild=`, `rebuild_sleep_ms=` and `hitch_ms=`. Defaults are 0, 0 and 40. Also prints the command-buffer size.

### Excluded from this patch
Three files from patch 1 are not in patch 2. Their patch 1 edits were whitespace or comment only, and they are back to the base: `Common/GameRules/ConsoleGenerateStructure.cpp`, `Windows64/Miles/include/mss.h`, `EnderDragon.cpp`.

### Known issues
- **All `app.DebugPrintf` output is off.** Both `CMinecraftApp::DebugPrintf` overloads and `DebugPrintf` in `Console_Utils.cpp` now start with an unconditional `return;`. Every `[…-HITCH]` and `[…-PERF]` line above prints nothing. The `FileLog("%s", buf)` added inside `CMinecraftApp::DebugPrintf` comes after the `return` and is unreachable. Only direct `FileLog()` calls reach the log, so the profiling in this patch needs a switch (a macro, say) before it is useful.
- **Config file is never read.** `LcePerfReport()` and `LcePerfFrameGap()` are marked `unused` and have no call sites in the patch. `lce_cfg.txt` is therefore not read, `g_lceSpuRebuild` and `g_lceRebuildSleepMs` stay 0, `g_lceHitchMs` stays 40, and the `[PERF]` summary never prints.
- **`DoorInteractGoal::tick` typo.** `newDoorDirX` is computed from `doorZ` instead of `doorX`. This was introduced by the double-precision sweep and skews the door-passing dot product.
- **`PlayerList.cpp` view-distance block (since patch 1).** The `#if` is `defined(__PSVITA__) && defined(__PS3__)`, which can never be true, and the `#else` branch reads `viewDistance 10;` with no `=`. That branch does not compile on any build that reaches it. If PS3 builds do not define `_LARGE_WORLDS`, the new value of 6 never applies to them. Probably meant `||`.
- **`MultiPlayerLevel.cpp` includes `<sys/sys_time.h>` unguarded.** It is a PS3-only header, so a shared or PC build breaks.
- **`FileLog.h` include paths are inconsistent** (`"../../FileLog.h"`, `"..\Minecraft.Client\FileLog.h"`, `"FileLog.h"`). Check they resolve in a clean build without relying on extra include directories.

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
- **`MultiPlayerLevel`:** the PC patch comments out the unshare and compress loops. PS3 keeps the compress loop active: it scans up to 64 positions per tick and calls `compressLighting()`, `compressBlocks()` and `compressData()` on the first loaded chunk it finds. The unshare check is removed.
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

### Diagnostics
- `MemLog.h` added (the `MemLog()` helper used by the chunk-cache logging).

---

## Template for the next entry

Copy this block above Patch 2 and delete any section with nothing to report.

```
## PS3 Patch N (checkpoint N)

**Based on:** PC checkpoint X (vA.B.C)

### Scope
| | PS3 patch N-1 | PS3 patch N |
|---|---|---|
| Files touched | | |
| Unchanged since previous patch | n/a | |
| Changed since previous patch | n/a | |
| Newly touched | n/a | |
| Dropped | n/a | |

### Platform gating
### Compiler compatibility
### Memory budget
Only rows that changed since the previous entry.

| Setting | PS3 patch N-1 | PS3 patch N |
|---|---|---|

### Behaviour changes
### Platform fixes
### Diagnostics
### Excluded from this patch
### Not ported / differs from PC
### Known issues
```
