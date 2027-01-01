# Xbox 360 Port Changelog

Based on PS3 checkpoint 6 (v1.0.0-beta). The patch contains everything and applies to the clean source.

## Xbox 360 Patch 1 - (checkpoint 1, v0.9.0-beta): First playable build

Only tested in the Xenia emulator so far: main menu, a new world, and a teleport to X = 2,000,000,000.

### Port
- Compiles the game and the mod with the Xbox 360 compiler: no `thread_local`, `<atomic>` or PS3 system calls.
- Allocates the 32 KB chunk work buffers on the heap, as they do not fit in the per-thread space of the Xbox.
- Carries over the PS3 limits on packet handling (30 ms), server catch-up (5 ticks) and freeing chunks (25 ms).
- Does not wait for the storage to be idle as on PS3: the Xbox saves from its own compressed copy.

### Building
- `build360.py` compiles, links and packs `default.xex` without Visual Studio. It needs the Xbox 360 SDK.
- `make_xboxmedia.py` rebuilds the missing `XboxMedia` folder.

### Diagnostics
- Writes `infinite_log.txt` next to `default.xex`, including the call stack of a crash.

### Known issues
- **Not tested:** real consoles, saving and loading, the nether and the end, multiplayer, long sessions.
- **Menus:** the mod's menu changes are not in this version yet.
