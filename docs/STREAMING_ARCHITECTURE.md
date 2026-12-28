# Camera-driven streaming architecture (Godot 4.3)

## Goal

Keep the active 3D world proportional to the player's and camera's local area instead of instantiating every world object at startup.

## Runtime flow

1. Read the player position and active Camera3D position.
2. Convert both positions to integer chunk coordinates.
3. Prioritize the player's current chunk, then request chunks around the camera/player center.
4. Build only the chunk nodes that are missing.
5. Keep a wider unload radius than load radius to prevent boundary thrashing.
6. Free chunk nodes and their collision shapes once they are outside the unload radius from both anchors.
7. Use detailed decoration near the player and a cheap silhouette for farther chunks.

## Current implementation

- `scripts/world_streamer.gd` owns the loaded-chunk dictionary.
- The playable test map is a compact route of four connected floating-island chunks along the X axis. This is intentionally small but long enough to verify that old chunks unload as the player advances.
- Each chunk owns its visual meshes and StaticBody3D collision.
- Chunk creation is deterministic for its coordinate.
- Scene/texture assets can be queued through `request_asset(path)`, polled without blocking, retrieved with `get_cached_asset(path)`, and released with `release_asset(path)`.
- The resource cache uses a configurable estimated byte budget. The estimate is intentionally conservative and is not a substitute for GPU memory telemetry.

## Why the load and unload radii differ

A load radius of 1 and unload radius of 2 creates hysteresis. A chunk is not destroyed immediately when it leaves the load radius, which reduces repeated allocation and visible popping as the camera moves around a boundary.

The player chunk is always considered before camera-neighborhood chunks. A short velocity-based prediction also queues the next route chunk. The four-chunk route lets the test exercise both preloading ahead and unloading behind without creating a large map. This prevents camera orbiting from unloading the ground currently supporting the player and reduces last-second chunk creation.

## Next engineering milestones

1. **Background data decode:** parse compressed chunk descriptors and build plain mesh buffers off the main thread; create/attach Godot nodes on the main thread.
3. **Real asset streaming:** define chunk manifests for PackedScene, mesh, and texture paths; request resources asynchronously and retain only resources referenced by active chunks.
4. **Texture residency:** use appropriately sized texture variants and explicit mip/LOD policies. Godot 4.3 does not provide a turnkey virtual-texture system.
5. **Geometry LOD:** author or generate simplified meshes for distant chunks; use GeometryInstance3D visibility ranges where appropriate.
6. **Occlusion:** bake static occluders for enclosed/semi-enclosed spaces. Open floating-island scenes generally benefit more from distance LOD and chunk streaming than expensive occlusion tests.
7. **Profiling:** measure CPU frame time, draw calls, resident system memory, and GPU memory on target Windows hardware before choosing chunk sizes and cache budgets.

## Important distinction

Frustum culling decides whether already resident geometry is drawn. Chunk streaming decides whether the scene and its resources remain resident at all. They solve different problems and should be used together. Occlusion culling is not a replacement for streaming, and it does not guarantee that hidden resources are removed from memory.
