# Skywheel — The Floating Isles

A stylized 3D third-person platforming prototype built with **Godot 4.3**. The project now uses a camera/player-driven world streaming foundation: nearby floating-island chunks are created at runtime, distant chunks are released, and external scene/texture resources can be requested through Godot's threaded ResourceLoader.

## Run on Windows
1. Install **Godot Engine 4.3** (standard build).
2. Clone or download this repository.
3. Open the folder containing `project.godot` in Godot Project Manager.
4. Press **F5** to run the project.
5. To create a Windows executable: **Project → Export → Add… → Windows Desktop**, install export templates when prompted, then export the project.

## Controls
- **WASD / Arrow keys** — move
- **Mouse** — orbit camera
- **Space** — jump
- **Shift** — sprint
- **R** — return to the start
- **Esc** — release mouse; click to recapture

## Runtime streaming architecture

- `scripts/world_streamer.gd` tracks both the player and active camera.
- World chunks are generated only inside the load radius and removed outside the unload radius.
- The player chunk is prioritized so the ground under the player remains resident.
- Nearby chunks receive extra geometry; farther chunks use a cheaper silhouette representation.
- `request_asset(path)` queues external `res://` or `user://` resources through `ResourceLoader.load_threaded_request()`.
- Loaded resources are held in a bounded reference cache; `release_asset(path)` drops the streamer's reference.
- Chunk size, load/unload radii, maximum loaded chunks, update interval, and resource-cache budget are exported settings on the streamer.

## Important scope notes

This is the first implementation milestone of the streaming architecture, not a finished virtualized-geometry renderer. Godot's normal frustum culling and mesh rendering still handle per-frame visibility. The current test map is a compact four-island route. It uses procedural chunk meshes and collision generated at runtime so the load/unload behavior can be tested without a large world. Texture mip streaming, a disk-backed binary world format, and a GPU-driven Nanite-style geometry system are not implemented yet. Velocity-based predictive prefetch is implemented at a basic chunk level. Resource cache byte accounting is an estimate, not a measurement of actual VRAM usage.

For design details and next steps, see [docs/STREAMING_ARCHITECTURE.md](docs/STREAMING_ARCHITECTURE.md).

## Four-island material pass

The four compact test islands now use distinct procedural Godot 4.3 shader materials:
1. **Earth and grass** — mottled green/brown ground.
2. **Layered rock** — weathered stone with horizontal strata on the island body.
3. **Timber** — warm wooden floor with visible plank seams.
4. **Frozen kingdom** — pale blue ice with crack-like variation and crystal accents.

These are generated in the project at runtime; no external texture downloads are required. The shader patterns are stylized procedural surfaces, not scanned photorealistic texture maps.
