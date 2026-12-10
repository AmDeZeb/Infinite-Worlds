# LCE - Infinite Worlds: Source patches that remove the world-size limits in Legacy Console Edition by AmDeZeb

## Links

- Visit the **[changelogs](./changelogs/)** folder for what changed in each patch.
- Visit the **[Releases](./Releases/)** page to download the latest .BIN/.xex file, make sure to rename (case sensitive) the file to EBOOT.BIN/default.xex. 
## FAQ

**How big can worlds get?**
Worlds are effectively unbounded up to ±2,147,483,647 blocks (the `int` tile-coordinate limit). 

**Are true 64-bit coordinates supported?**
No. Tile positions, chunk keys and packets are all 32-bit `int`, so ±2³¹ is the practical ceiling for now. Also there is no reason to increase it

**What platforms will this be supported on**
For now, we have Windows and PS3 working, with XBOX360 being in the works right now. A challenge will be getting it on XBOX ONE and PS4.



## Why did you make this?
Legacy Console Edition was built around a hard world-size limit, and the 4J codebase was taped together on the assumption that the limit would never go away. That isn't a criticism of 4J. A direct Java-to-C++ translation will inevitably cause unintended artifacts, and it's a miracle the game ran at 60fps on a PS3 at all. 4J also was forced by Sony to prevent save file sizes to be crazy large since it has license agreements with every game how much it can take up. That combined with the rest was just a logical conclusion to make capped worlds.

Remove the limit, though, and you have to rewrite nearly every storage element, memory call and guard. That's what this project does. It also includes biome-generation tweaks so the world isn't mostly ocean.

## Current goals
 - **Trying to port 1.08 to 1.84 update to confirm portability to different versions**

## Goal archive

- **Boundless worlds.** Remove the original world boundaries (>5120×5120 (864×864 for old-gen).
- **Stability at the edge.** Survive around the signed 32-bit coordinate limit without major artifacts.
- **Precision.** Fix float-precision problems (camera, chunk geometry, culling, entity, pathfinders, dynamic blocks) all the way to the limit.
- **Correct generation.** Fix Perlin noise overflow and other generation issues.
- **Living worlds.** Keep world-wide ticking and updates working at any distance (same performance at spawn vs xz 2000000000).
- **Far Lands.** Keep them stable (just one modulo wrapper that is changed).
- **Playability.** Play the game start to finish with no bugs.


## What's the current state?

All of the main goals are complete.

| Goal | Status |
|------|--------|
| Remove original world boundaries (>5120×5120) | Done |
| Survive around the signed 32-bit limit without major artifacts | Done |
| Float-precision fixes (camera, chunk geometry, culling) | Done |
| Fix Perlin noise overflow / generation issues | Done |
| Fix world-wide ticking and updates | Done |
| Stable Far Lands | Done (through generation mods) |
| PS3 | Done |

### Known issues (historical)

These were all found during development and have since been addressed.

| # | Issue | Status |
|---|-------|--------|
| 1 | Shorter effective view distance at roughly 50,000+ blocks (cause unknown at the time) | Fixed (patch 4) |
| 2 | Frame-time cost at coordinates in the billions (possibly `MultiPlayerChunkCache`) | Fixed (patch 4) |
| 3 | Some tile renderers converted world coordinates to float (piston arms; parts of blocks displaced by multiples of 128) | Fixed (patch 3) |
| 4 | Tick skew increasing with coordinates, so updates ran slowly while the world seemed fine | Fixed (patch 5) |
| 5 | Entity position packets possibly using fixed-point `int` encodings that overflow far below 2·10⁹ (unverified) | Fixed (patch 4) |
| 6 | Entity spawning at large coordinates | Fixed (patch 4) |
| 7 | Possible lack of structure spawning at large coordinates | Works (Stronghold, Jungle Temple, Village) |

## Requirements

You need a clean copy of the LCE source that matches the base these patches were generated against. They are currently tested against the v1.08 source circulating around.

## Applying EBOOT.BIN to PS3/XBOX360

```bash
1. Download the matching EBOOT.BIN (PS3) from Releases, along with the required USRDIR files linked in NECESSARY.txt.
2. Then make sure your console is running PS3 CFW/HEN
3. Copy the modded executable and required USRDIR files to a USB drive, or transfer them over Ethernet (Wifi is too slow) via webMAN MOD FTP (PS3) / Xbox FTP.
4. Copy the NPEB01899 contents and overwrite EBOOT.BIN inside /dev_hdd0/game/NPEB01899/USRDIR/.
   If you want to keep existing install side-by-side, copy the full game folder to a separate TITLE_ID directory (e.g., /dev_hdd0/game/NPEB02423/), update TITLE_ID inside PARAM.SFO to match (NPEB02423), and run Rebuild Database so both versions appear separately on the XMB. Check the optional steps under here.
5. Enable HEN (if applicable) and launch the game.
```

### Optional: Run Under a Custom TITLE_ID (e.g., NPEB02423)

EBOOT.BIN is NPDRM-signed for NPEB01899, so changing the folder and PARAM.SFO alone will error on boot. You need to:
```bash
1. Put the modded files in /dev_hdd0/game/NPEB02423/ and set TITLE_ID to NPEB02423 in PARAM.SFO Editor.
2. Put EBOOT.BIN in TrueAncestor SELF Resigner, run resigner.exe, and pick Decrypt EBOOT.BIN only (1).
  (Note: first enter "o" 2 times to select output method to 3.xx, since 4.xx will not work!)
3. Move or delete the old EBOOT.BIN from the TrueAncestor folder so it doesn't reuse NPEB01899.
4. Pick Resign to NPDRM EBOOT (3) and enter EP4433-NPEB02423_00-MINECRAFTPS30000.
5. Copy the new EBOOT.BIN to /dev_hdd0/game/NPEB02423/USRDIR/ and run Rebuild Database on your PS3.
   Note: it doesn't have to be 02423, it can be any 5-digit number that is not already used as a TITLE_ID in your game folders.
```
## Applying a patch to the source folder (if installed) if you want to test

```bash
# 1. Get a clean copy of the matching base source (one that supports Windows)

# 2. Dry-run the patch
git apply --check ./name.patch

# 3. Apply it (run from the root of your base source folder)
git apply -p2 ./name.patch
```


## How can I help?

- Test far-out worlds and report any artifacts, especially float-precision glitches in tile renderers.
- Profile frame-time and tick behavior at coordinates in the billions.
- Help verify entity packet encodings and structure generation at extreme distances.
- Code contributions through PRs are welcome. For large changes, discuss your plans first so work isn't wasted.



