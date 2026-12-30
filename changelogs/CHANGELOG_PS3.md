# PS3 Port Changelog

Each patch contains all previous patches (patch 2 includes patch 1, patch 3 includes patches 1 and 2, and so on). Based on PC checkpoint 6 (v0.2.0).

## PS3 Patch 6 - (checkpoint 6): Chunk loading crash fixes, chest/mob save fix, and performance - (v1.1.0) for 1.08/TU14

Fixes the freezes and crashes under chunk loading (issue #2). Tested on a real PS3.

### Memory and crash fixes
- Frees unloaded chunks faster the further behind it is: `ServerChunkCache::purgeUnloaded` now runs every 2000, 250 or 100 ms depending on the backlog, with up to 4 dirty saves per pass (was a fixed 2 every 2000 ms). This stops memory from filling up while flying.
- Pages the open save to the internal hard drive when memory is short: the save buffer in `Ps3Stubs.cpp` only takes spare physical memory (keeping at least 8 MB resident), and `VirtualTrimPhysical()` gives some back when free memory drops below 12 MB.
- Removes the `__debugbreak()` when the save cannot grow. It stopped the thread while it held the save lock, which blocked all chunk loading and saving. The chunk is now skipped, and its old copy stays in the save.
- Frees the chunks of a dimension 15 seconds after the last player leaves it (`MultiPlayerChunkCache::tickAbandoned`). They used to stay in memory until you left the world.
- Fixes a possible deadlock when a forced save starts while an earlier save is still being written.

### World saving fixes
- Fixes chests, furnaces, mobs and dropped items disappearing from chunks that were saved after being unloaded. `OldChunkStorage` now also saves the contents of `m_unloadedEntitiesTag`.
- Fixes mobs being left out of a save when nothing had changed since the previous one, and mobs that left a chunk coming back as duplicates.
- Keeps an unloaded chunk in memory until its own save has been written, so going back to it can never load an old version (`McRegionChunkStorage::LastQueuedSave` / `IsSaveDone`).
- Fixes the Load Game menu no longer responding when the storage was still busy. The load now starts as soon as the storage is free.

### Rendering fixes
- Fixes invisible chunks after loading a world, teleporting or changing dimension: `LevelRenderer::resortChunks` now releases all old chunk positions before assigning new ones.
- Protects the chunk reference counts with `m_csChunkFlags`, as rebuild threads change other bits of the same byte.
- Fixes some placed blocks staying invisible to the host until a neighbouring block changed (`MultiPlayerLevel::doSetTileAndData`).

### Performance
- Lets the server thread run after each chunk section is drawn (`sys_ppu_thread_yield`), as both threads have the same priority.
- Limits the server to 5 catch-up ticks after a slow moment (was up to 40). World time runs slightly slower during heavy chunk loading instead.
- Grows region files by 64 to 256 KB at a time instead of only what one chunk needs, so the data stored after them is moved far less often.
- Frees at most 8 chunks per pass (was 256) and stops after about 25 ms, unless 300 or more chunks are waiting.
- Stops retrying scheduled block updates for chunks that are no longer in memory. They are saved with the chunk and continue when it loads.
- Waits about 1 minute and picks another track when a music file cannot be opened, instead of retrying the same one within a second.

### Diagnostics
- Adds a hitch log at `/dev_hdd0/tmp/mc_hitch.txt`. Lines stay in memory while playing and are written when you save or leave the world. The first write of each session replaces the old file.
- The log includes the existing hitch timers for slow frames, plus new `[SRV-HITCH]`, `[SRV]`, `[CHUNKS]`, `[SAVED]` and `[FRAMES]` lines.

### Known issues
- **Dimension changes can still freeze:** in one PS3 test, the server stalled for about 2.5 seconds when entering the nether and about 7 seconds when returning.
- **Mobs and time can run slower while exploring:** about 25% slower in the busiest moments of the same test. It recovers when you stop.
- **Open worlds are limited to about 127 MB:** once a world is full, chunks that need more space are not saved.
- **Older worlds:** chests, mobs and items already lost in an earlier patch cannot be recovered.

## PS3 Patch 5 - (checkpoint 5): Compatibility with the original 1.08 game

Mostly groundwork for running the mod alongside the original 1.08 game's own code, which needs the same class layouts and texture IDs. Also includes the small changes from checkpoint 4, which has no entry of its own.

### Class layouts
- Removes the unused `xoo`, `yoo` and `zoo` fields from `Tesselator` on PS3, so it matches the original game's layout, and adds a compile-time check that it stays 232 bytes.
- Makes `LevelChunk::isUnloaded()` non-virtual, as the extra virtual function shifted every later one.

### Textures and fonts
- Removes `TN_MISC_ADDITIONALMAPICONS` from the PS3 texture list so all texture IDs match the original game. `Minimap` now loads `misc/additionalmapicons.png` by name instead.
- Makes `Textures::IsTUImage` ignore a trailing `.png`, so fonts load from the Title Update folder.
- Makes `BufferedImage` find the `.png` extension by its dot instead of cutting off the last 4 characters.

### From checkpoint 4
- Replaces the random main menu splash texts with "Infinite Worlds by AmDeZeb" in an animated rainbow.
- Turns off `FileLog` output, so `/dev_hdd0/tmp/mc_log.txt` is no longer written.

## PS3 Patch 3 - (checkpoint 3) - v0.9.0-beta: Packet budget and view distance retune

### Changes from the Patch 2 entry
- Raises the PS3 client packet budget (`LCE_PACKET_BUDGET_US`) from 8 ms to 30 ms per tick. At least one packet is always eligible; past 30 ms, handling stops if the next packet is estimated at 256 bytes or more, and past 60 ms it stops regardless of size.
- Sets the `PlayerList` default view distance to 8 in the `_LARGE_WORLDS` branch (Patch 2 records 6).

#### Performance and threading
- Comments out the above-normal priority of the "Chunk update" thread on PS3.
- Shortens the PS3 sleep in the `updateDirtyChunks` path from 5 ms to 1 ms, and removes the per-call `Sleep(1)` from `ServerChunkCache::create`.
- Changes the `Connection` read and write thread wake timeouts from 100 ms to 2 ms.
- Ticks server connections before levels in `MinecraftServer::tick`.
- Limits non-forced chunk saves to 4 per call, sets `ServerLevel::saveInterval` to 600 ticks for large worlds and PS3, and limits each unloaded-chunk purge to 2 dirty saves and 256 frees.
- Reduces the start-region radius from 196 to 48 blocks (non-Vita) and prepares only the overworld.
- Releases spare entity-list capacity on PS3 in `LevelChunk::removeEntity` using a vector swap.

#### Mobs and spawning
- Lowers spawn limits: monsters 50 → 16, animals 50 → 8, chickens 8 → 4, wolves 8 → 4, squid 5 → 3. Raises mooshrooms 2 → 4.
- Runs `MobSpawner::tick` every 20 ticks and reduces its chunk radius from 8 to 6.
- Reduces the hard despawn distance from 128 to 84 blocks for large worlds and PS3.
- Makes random strolling more frequent (1 in 120 → 1 in 35).

#### Diagnostics
- Includes `[CONN-FREE]` (packet destruction over 5 ms), `[CC-HITCH]`, `[TILEUPD-HITCH]`, `[SKYCULL]`, `[UI-HITCH]`, `[RUNMIDDLE-CALL]`, `[PAUSECHK-HITCH]`, `[RUN-PERF]`, `[MAIN-PERF]`, `[TPS]` and `[ticks]` logging.

## PS3 Patch 2 - (checkpoint 2): Hitch profiling, save/region hardening, second precision sweep and retuned caches - (v1.0.0) for 1.08/TU14

### Rendering and precision
- Extends double-precision coordinate and offset fixes (`double` instead of `float` for `0.5f`-style offsets and locals) across 24 newly touched files, including `FallingTile`, `LiquidTile`, `MobSpawner` (`finalizeMobSettings` signature updated to `double xx, yy, zz`), `Path`, `PathFinder`, redstone/furnace tiles, beds, boats, buckets, mobs (`Blaze`, `Ghast`, `Zombie`), `DoorInteractGoal`, `EnchantmentTableEntity`, `SpikeFeature`, and entity packets.
- Applies the same double-precision treatment in `TileRenderer` (torch, stem, stem-direction, row-texture and flower-pot tesselation) and `ItemFrameRenderer` / `FallingTileRenderer` translate offsets.
- Expands the render grid from 16×16×16 to 34×34×16 (overworld), 22×22×16 (nether) and 16×16×16 (end), sets `PLAYER_VIEW_DISTANCE` to 6 (`PLAYER_RENDER_AREA` 144, `PlayerList` default view distance 6), and clamps requested render distance to `MAX_LEVEL_RENDER_SIZE[dim]`.
- Sets fog start distance to `renderDistance` (was `5.0f`) and scales `GL_FOG_END` by 0.8 or 0.5 in the two branches.
- Adds SPU chunk rebuild routing via `rebuild_SPU()` when `g_lceSpuRebuild` is set, sleeps `g_lceRebuildSleepMs` after non-urgent rebuilds, marks non-critical dirty chunks with `0x10000000` under `_CRITICAL_CHUNKS`, and removes `[DUP]` SPU and `RELATIVE_CAMERA` `printf` spam.

### World, chunk handling and networking
- Rewrites `ServerChunkCache` unloading and saving (gated under `_LARGE_WORLDS || __PS3__`): saves dirty chunks (`shouldSave(false)`) just before deleting them from the unloaded cache or drop queue, processes up to 4 dropped chunks per tick under `m_csLoadCreate`, saves entities for parked chunks on flush, and clamps save-all progress counts to at least 1. Increases `UNLOADED_KEEP_MS` from 1000 to 20000, `UNWATCHED_DROP_RADIUS` from 12 to 18, and `purgeUnloaded` interval from 1000 ms to 2000 ms.
- Adds a lockless 64×64 direct-mapped fast cache (`x & 63`, `z & 63`, published with `__lwsync()`) in front of `MultiPlayerChunkCache`'s locked map, removes periodic `lastAccessTick` refreshes, and retunes cache limits (`MAX_CACHED_CHUNKS` 64 → 196, `EVICT_RADIUS` 24 → 14, `DROPPED_EVICT_DELAY_MS` 2000 → 5000, `EVICT_SCAN_INTERVAL_MS` 500 → 2000, `MAX_EVICTIONS_PER_SCAN` 128 → 8, `GRAVEYARD_GRACE_MS` 2000 → 3000).
- Updates `MultiPlayerLevel` so the re-entry loop erases processed entries and skips removed entities, `entityRemoved` cleans up `reEntries` / `forced` / `entitiesById`, and `doSetTileAndData` keeps host-only `sendTileUpdated` and `tileUpdated` calls.
- Rewrites `Level.cpp` per-thread lighting cache around position-tagged entries with write-back on eviction, cached blocking/emission values, queued-brightness propagation in `checkLight`, and an early-out for `block >= 15`. `LevelChunk` now reads block IDs once into a `static __thread` scratch buffer (`LC_TLS_BUF`) during emissive scans and chest-orientation fix-ups.
- Replaces `LiquidTileDynamic` slope search with a depth-pruned search capped at depth 4 (`getSlopeDistancePruned`, `isBlockedOrSource`) and guards flow checks outside loaded chunks and build height.
- Adds client-side landing scans (`yo` to `y`), `cancelDrop` support, aux-value drops and 255-clamped `Time` NBT tags to `FallingTile`, plus bounds/NULL guards in `HeavyTile::isFree` and `y > 0` checks in `checkSlide`.
- Converts `coord * 32` via `toWrappedFixedPoint` (64-bit floor wrapped to 32-bit) in `AddExperienceOrbPacket`, `AddGlobalEntityPacket` and `TeleportEntityPacket` to prevent integer overflow far from origin.
- Raises `IslandLayer` land chance from 1 in 6 to 2 in 5 (`nextRandom(5) < 2`), allows up to 50% ocean in `BiomeSource::getIsMatch` (was 15%), and raises `Options` default `flySpeed` from 1 to 8.0f.
- Pops incoming packets one by one under `incoming_cs` in `Connection::tick` and caps client-side packet handling on PS3 to 8 ms per tick (`LCE_PACKET_BUDGET_US`) once `app.GetGameStarted()` is true.

### Save, region and platform hardening
- Hardens `ConsoleSaveFileOriginal`: bounds-checks heap commits against `MAX_PAGE_COUNT` (returning `NULL` instead of asserting), zeroes the heap and writes a fresh header on corrupt decompress, clamps seek/read/write offsets, waits for storage idle via `WaitForStorageIdleLocked` (releasing the save lock while sleeping), and cleans up memory and `allFilesInSave` in the destructor.
- Hardens `RegionFile` and `RegionFileCache`: adds a global critical section (`Lock`, `Unlock`, `ScopedLock`) around `_getRegionFile` and `_clear`, makes `close()` idempotent, guards `write()` save access on all early exits, bounds-checks sector scans/frees, verifies `writeFile` growth with `insertInitialSectors()`, and frees `compData` on all paths.
- Fixes `ConsoleSaveFileInputStream` and `OutputStream` byte counters, zero-length/NULL buffer checks, `b.data` buffer passing (was `&b.data`), and slice bounds assertions.
- Updates `MinecraftServer::stopServer` to wait for storage idle on PS3 (`__PS3__`) and call `McRegionChunkStorage::WaitForAllSaves()` (also called in `McRegionChunkStorage` destructor and `flush()`).
- Fixes `Ps3Stubs.cpp` `DeleteCriticalSection` to ignore `NULL` and retry busy mutexes (`0x8001000a`) for up to 50 ms instead of asserting, and logs `VirtualAlloc` failures to `FileLog`.
- Fixes `SoundEngine` (`m_bHeardTrackA` memset size, unified `PS3_MUSIC_SUBDIR` path building, 5 s backoff on failed stream opens, closing only open streams) and zeroes `ServerPlayer::flags`.
- Fixes `delete[]` mismatches (`inData.data`, `compData`), removes duplicate `ServerChunkCache.h` declarations, converts one remaining `nullptr` to `NULL` in `Consoles_App.cpp`, and updates 64-bit log format specifiers to `%llu`.

### Diagnostics
- Adds `FileLog.h` (`FileLog(fmt, ...)`), writing to `SYS_TTYP_USER1` and appending to `/dev_hdd0/tmp/mc_log.txt` (with USB/HDD fallbacks), hooked up at PS3 startup checkpoints, `[MEM after loadLevel]`, and `VirtualAlloc` failures.
- Adds PS3 frame-hitch and subsystem timers (`[MAIN-HITCH]`, `[RUN-HITCH]`, `[TICK-HITCH]`, `[CS-STALL]`, `[GR-HITCH]`, `[MPLVL-HITCH]`, `[CONN-HITCH]`, `[LIGHT-HITCH]`, `[UITICK-HITCH]`, `[MUSIC-HITCH]`, etc.) and `LevelRenderer` `LCE_PERF_SCOPE` counters with an `lce_cfg.txt` runtime config loader (`spu_rebuild`, `rebuild_sleep_ms`, `hitch_ms`).

### Known issues
- **DebugPrintf output is muted:** `CMinecraftApp::DebugPrintf` and `Console_Utils::DebugPrintf` currently start with an early `return;`, silencing all `[…-HITCH]`/`[…-PERF]` logs and making the trailing `FileLog` call inside `DebugPrintf` unreachable.
- **Profiler config file is unused:** `LcePerfReport()` and `LcePerfFrameGap()` are marked `unused` with no call sites, so `lce_cfg.txt` is never read and `g_lceSpuRebuild`, `g_lceRebuildSleepMs` and `g_lceHitchMs` stay at defaults (`0`, `0`, `40`).
- **`DoorInteractGoal::tick` typo:** `newDoorDirX` is computed from `doorZ` instead of `doorX`, skewing the door-passing dot product.
- **`PlayerList.cpp` view-distance preprocessor bug (since patch 1):** `#if defined(__PSVITA__) && defined(__PS3__)` can never be true, and its `#else` branch has a syntax error (`viewDistance 10;` missing `=`).
- **Unguarded PS3 header:** `MultiPlayerLevel.cpp` includes `<sys/sys_time.h>` without `#ifdef __PS3__`, breaking non-PS3 builds.
- **Inconsistent `FileLog.h` include paths:** Mixed relative paths (`"../../FileLog.h"`, `"..\Minecraft.Client\FileLog.h"`, `"FileLog.h"`) may require extra include directories in clean builds.

## PS3 Patch 1 (checkpoint 1): Initial PS3 port of PC large-world patches (v0.2.0)

### Platform gating and carried-over PC work
- Carries over 55 files unchanged from PC checkpoint 6 (v0.2.0), including double-precision `Tesselator`, `TileRenderer`, `TntRenderer`, wrapped entity networking (`TrackedEntity`, `ServerPlayer`, `ClientConnection`), `BiomeCache`, structure features, and 64-bit coordinate limits.
- Expands 119 `#ifdef _LARGE_WORLDS` gates across 47 files to `#if defined(_LARGE_WORLDS) || defined(__PS3__)` so PS3 compiles the large-world chunk cache, packet, save, structure and UI paths.
- Hides the world-size selector on PS3 in `UIScene_LaunchMoreOptionsMenu` (`LMO_WORLD_SIZE_UI` gated by `_LARGE_WORLDS && !__PS3__`).
- Enables `LCE_CHUNK_RELATIVE_CAMERA` unconditionally in `LevelRenderer.h`, tracks `lastRX/RY/RZ` in `LevelRenderer.cpp` to pass `newRegion` into `RenderManager.CBuffCall()`, and disables SPU chunk rebuild paths (`#if defined __PS3__ && !defined DISABLE_SPU_CODE && 0`).

### Compiler and PS3 SDK compatibility
- Replaces C++11 lambdas with `static inline` helpers (`isSafePtr`, `isValidStoragePtr`, `isBadPtr`, `isLiquidTile`), replaces `auto` with `AUTO_VAR(...)` or explicit types, moves local structs into anonymous namespaces, and replaces `nullptr` with `NULL`.
- Normalises 64-bit integer types (`int64_t` / `__uint64` via `<stdint.h>`), adds explicit `(__int64)` casts to `std::min`/`max` calls in `LevelData`, and fixes `_int64` to `__int64` in `DerivedLevelData::getXZSize`.
- Wraps Windows SEH `__try`/`__except` blocks in `CompressedTileStorage` and `SparseDataStorage` with `#ifndef __PS3__`, substituting pointer sanity checks.
- Replaces `thread_local` / Windows TLS with `pthread_key`/`pthread_once` for `Chunk::tileIds`, per-thread `Tesselator` initialisation (`Tesselator::CreateNewThreadStorage`), and `static __thread` fields in `BiomeDecorator`.
- Implements 32/64-bit atomics in `ServerChunkCache` via `cellAtomic*` + `__lwsync` (`ps3_compat`), maps `Sleep()` to `sys_timer_usleep`, replaces `XMemSet128` in `RandomLevelSource` with `new[]`/`memset`/`delete[]`, and updates 64-bit log format specifiers to `%lld`.

### Memory budget and cache tuning
- Shrinks `ServerChunkCache` sliding window from 1024×1024 to 64×64 (`XZSIZE`), swaps `VirtualAlloc` for `calloc`/`free` (`CHUNK_CACHE_ALLOC`/`FREE`), and lowers `UNLOADED_KEEP_MS` (20000 → 1000) and `UNWATCHED_DROP_RADIUS` (24 → 12).
- Tunes `MultiPlayerChunkCache` for PS3 RAM: `MAX_CACHED_CHUNKS` 1024 → 64, `DROPPED_KEEP_RADIUS` 20 → 10, `MAX_EVICTIONS_PER_SCAN` 512 → 128, and `GRAVEYARD_GRACE_MS` 15000 → 2000.
- Sets `MAX_COMMANDBUFFER_ALLOCATIONS` to 40 MB (large-world branch), `MAX_CONCURRENT_CHUNK_REBUILDS` to 1, render grid to 16×16×16 across all dimensions, `PLAYER_VIEW_DISTANCE` to 4 under `_LARGE_WORLDS` (16 on PS3, `PLAYER_RENDER_AREA` 256), `PlayerChunkMap::MAX_VIEW_DISTANCE` to 16, and `PlayerList` default view distance to 4.

### Behaviour changes and platform fixes
- Re-enables the per-tick chunk compression loop in `MultiPlayerLevel` (scanning up to 64 positions per tick to call `compressLighting()`, `compressBlocks()`, and `compressData()`) while keeping the unshare check removed.
- Adds `PIXBeginNamedEvent` profiling markers across `ServerChunkCache` phases, removes Windows heap-minimise calls, adds explicit declarations in `ServerChunkCache.h`, and adds `chunk != NULL` guards and `v->m_csTileEntities` locking in `MultiPlayerChunkCache`.
- Overhauls `Ps3Stubs.cpp` `VirtualAlloc`/`VirtualFree` (bitmask flag checks, 1 MB commit rounding, 128 MB virtual cap rounded to 32 MB, `NULL` return on failure instead of assert, safe commit appends, and `sys_vm_unmap` support for `MEM_RELEASE`).
- Adds `sceNpManagerGetStatus` offline fallback in `SQRNetworkManager_PS3`, direct `CheckForTrialUpgradeKey_Callback(NULL, true)` bypass in `SonyCommerce_PS3`, skips the trophy-init wait loop in `PS3_Minecraft.cpp`, disables `PS3LeaderboardManager::CloseSession()`, adds save-info logging in `UIScene_LoadOrJoinMenu`, and adds `MemLog.h`.
