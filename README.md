# LCE - Larger Worlds: Source patches that remove the world-size limits in Legacy Console Edition

## Links

- Visit the **[changelogs](./changelogs/)** folder for what changed in each patch.
- Visit the **Releases** page to download the latest patch. *(add link)*

## FAQ

**How big can worlds get?**
Worlds are effectively unbounded up to ±2,147,483,647 blocks (the `int` tile-coordinate limit). The practical limit is currently set at ±2,000,000,000.

**Are true 64-bit coordinates supported?**
Not yet. Tile positions, chunk keys and packets are all 32-bit `int`, so ±2³¹ is the practical ceiling for now.

**Does it work on PS3?**
Yes.

## Why did you make this?

Legacy Console Edition was built around a hard world-size limit, and the 4J codebase was taped together on the assumption that the limit would never go away. That isn't a criticism of 4J. A direct Java-to-C++ translation will inevitably cause unintended artifacts, and it's a miracle the game ran at 60fps on a PS3 at all.

Remove the limit, though, and you have to rewrite nearly every storage element, memory call and guard. That's what this project does. It also includes biome-generation tweaks so the world isn't mostly ocean.

## Goals

- **Boundless worlds.** Remove the original world boundaries (>5120×5120).
- **Stability at the edge.** Survive around the signed 32-bit coordinate limit without major artifacts.
- **Precision.** Fix float-precision problems (camera, chunk geometry, culling) all the way to the limit.
- **Correct generation.** Fix Perlin noise overflow and other generation issues.
- **Living worlds.** Keep world-wide ticking and updates working at any distance.
- **Far Lands.** Keep them stable (through generation mods).
- **Playability.** Play the game start to finish with no bugs.
- **True 64-bit coordinates.** Deferred until tile positions, chunk keys and packets move beyond 32-bit `int`.

## What's the current state of development?

All of the main goals are complete.

| Goal | Status |
|------|--------|
| Remove original world boundaries (>5120×5120) | Done |
| Survive around the signed 32-bit limit without major artifacts | Done (limit set at ±2,000,000,000) |
| Float-precision fixes (camera, chunk geometry, culling) | Done |
| Fix Perlin noise overflow / generation issues | Done |
| Fix world-wide ticking and updates | Done |
| Stable Far Lands | Done (through generation mods) |
| Play game start to finish with no bugs | Done |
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

You need a clean copy of the LCE source that matches the base these patches were generated against. They are currently tested against the source in this repo; any copy that builds on 32-bit Windows will do.

## Applying the patch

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

## Credits

- 4J Studios, for the original Legacy Console Edition codebase
- All past, present, and future contributors to this project
- *(add anyone else you want to thank)*

## License

*(Add your license here and state the terms for reading, distributing and modifying the patches. Also say whether people may host their own downloads.)*
