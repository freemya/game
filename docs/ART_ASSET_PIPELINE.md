# Four-Island Art Asset Pipeline (Godot 4.3)

The route remains four connected islands. The shared art pass is intentionally procedural and deterministic; it adds low-cost ground scatter, themed edge accents, layered rim silhouettes, and a restrained local accent light to every island.

## External model hand-off

The repository currently contains GDScript-generated island scenes, but no committed external GLB/GLTF model files yet. Add approved source models under:

- `assets/islands/island_01/` — Sky Sanctuary
- `assets/islands/island_02/` — Ancient Cliff Ruins
- `assets/islands/island_03/` — Autumn Woodland
- `assets/islands/island_04/` — Frozen Citadel
- `assets/shared/` — reusable props (rocks, plants, lamps, modular pieces)

Recommended names:

- `landmark.glb` — primary focal building or monument
- `floating_body.glb` — island underside / cliff silhouette
- `tree_*.glb` — themed hero vegetation
- `bridge_*.glb` — walkable bridge modules
- `prop_*.glb` — lamps, statues, crystals and small set dressing

## Model authoring rules

1. Use metres as the authoring unit; 1 Blender unit should equal 1 Godot metre.
2. Put the model origin at the ground contact point (or the centre of a modular piece).
3. Apply rotation and scale before export; keep forward direction consistent (+Z in the source DCC, then verify the Godot import orientation).
4. Prefer glTF 2.0 binary (`.glb`) with embedded textures.
5. Use PBR base-colour, roughness, metallic and normal maps. Avoid unnecessarily large 4K textures for small props.
6. Create simplified collision meshes separately; do not use detailed render meshes as gameplay collision.
7. Supply LODs for large landmarks and vegetation when practical; use impostors or MultiMesh for repeated distant foliage.
8. Keep a stylized material language: broad readable colour blocks, hand-authored bevels, controlled roughness variation, and restrained emission.

## Integration checklist

- Copy the model into its island folder.
- Open the project in Godot 4.3 and allow the glTF importer to finish.
- Check the imported scene for missing textures, scale, orientation, material transparency and shadow behaviour.
- Instance the imported PackedScene in the matching island builder at a deliberate landmark position.
- Add a simplified StaticBody3D/CollisionShape3D only where the player can touch or walk on it.
- Test from the actual third-person camera and confirm the route and jump clearances remain unchanged.

## Performance guardrails

- Keep the four island route and chunk positions unchanged.
- Reuse materials and meshes; use MultiMesh for repeated small props.
- Keep shadow casting on hero assets, not every blade of grass.
- Prefer baked/static-looking detail over many dynamic lights.
- Test on the project's configured Godot 4.3 Compatibility renderer before increasing shader complexity.
