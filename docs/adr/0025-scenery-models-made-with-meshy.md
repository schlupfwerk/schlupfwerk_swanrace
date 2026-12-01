# 0025. Scenery models made with Meshy, recolored in code

- **Status:** Proposed
- **Date:** 2026-12-01

## Context

All the scenery is built in code from primitives (`MeshKit`: spheres,
cylinders and boxes merged into one vertex-colored mesh) and drawn hundreds of
times with MultiMesh. It keeps the game light and the look consistent, but the
most repeated pieces (palms, pines, round trees, rocks) look plain up close.

The owner has a Meshy Pro plan, which makes 3D models from a text prompt
through an API (and an MCP server for Claude Code). The game must stay light
on phones, keep its smooth cartoon look with toon shading, and work offline.

A pilot on the Desert Island (2026-12-01) compared Meshy models with the
current meshes side by side and measured FPS along the track:

- Meshy's "smart topology" mode makes clean meshes at a chosen face count
  (1,000 to 2,000 triangles for a tree, 400 for a rock), split into parts (a
  trunk and each frond, a rock and its moss), with no colors.
- Prompts must ask for **a few big smooth shapes** ("big smooth round puffs,
  no leaves, no petals, no spikes"). Canopies made of many small pieces come
  out faceted, like crystals, and clash with the rest of the game (the first
  flowering tree and the cherry tree were rejected for this).
- Triangles matter where a piece repeats a lot: a 1,300-triangle pine cost
  the Alps 18% FPS (Mobile renderer, PC); the same pine at 590 triangles cost
  nothing. A 2,200-triangle leafy tree cost the dense Black Forest 14%, and a
  lighter version looked worse, so that forest keeps its procedural trees.

## Decision

1. **Some repeated scenery pieces are Meshy models**, kept as `.glb` in
   `assets/models/<map or common>/` (Git LFS). Only pieces that look clearly
   better replace the procedural ones; the rest stays in code.
2. **`ModelKit` turns a model into a mesh like MeshKit's**: smooth normals,
   vertex colors, standing on y = 0 and scaled to the size the old mesh had
   (rocks keep the footprint of their collision circles). The same toon
   material, MultiMesh tint, scenery detail setting and grid of instances
   apply. Models carry no textures or materials.
3. **Colors stay in code**: parts touching the ground take a base color
   (trunk, stone) and the others a top color (leaves, flowers, moss), each
   part a little lighter or darker; optional snow on upward faces and ice on
   the tip. One model serves several species and maps (yellow, purple and
   pink flowering trees; snowy and green pines).
4. **Generation settings:** `meshy-t2`, smart topology, no texture, GLB,
   5 credits a model. The models are made by Schlupfwerk and listed under
   "Made with AI tools" in `assets/CREDITS.md` (Meshy gives paid plans the
   ownership of what they generate); they are licensed like the other assets.
5. **Animals keep a texture** (eyes, noses and spots need more than two
   colors): `ModelKit.textured` normalizes the model and gives it a soft toon
   material with its texture, compressed (VRAM) and limited to 1024 px (cow)
   or 512 px (pets) in the texture's `.import`. Prompts ask for "flat cartoon
   colors, no lighting painted in". The animals of the Alps and the Black
   Forest (cow, goat, deer, wild boar), the puppy and kitten in the swan's pet
   bags, and the Sidereal Circuit's planets, space station and the homemade
   wooden rocket that flies past now and then use them (one moon model,
   tinted, serves three planets).
6. The swan and its outfits stay built in code (their animation and cloth
   need it). [0015](0015-swan-customization-and-equal-abilities.md) still
   holds: the pet bags are the same items, their pet is just a better model.

## Consequences

- Now from Meshy: palms, boulders and flowering trees on the island; pines and
  rocks in the Alps; the stone lanterns of Tokyo (remeshed to 314 triangles;
  their windows are painted lit, as before). Kept in code: the whole Black
  Forest (its pines and leafy trees: the Meshy pine cost about 6% FPS there on
  the Android emulator), the street trees of São Paulo and Paris (2,200
  triangles x about 80 trees cost about 10% on a Galaxy S23), Tokyo's cherry
  trees, Rio's palms (already detailed) and the rest of the scenery.
- On a real phone (Galaxy S23) runs vary a lot with heat and order: compare
  old and new builds alternated (old, new, old, new), never one block after
  the other (a first, blocked run showed false 30-44% drops).
- Android emulator (arm64, Mac mini M4, 6 swans, average FPS over 45 s of
  race, after → before): island 34.1 → 31.2, Alps 34.4 → 33.7, São Paulo
  31.8 → 31.4, Paris 33.6 → 32.4, Tokyo 34.9 → 31.3. The emulator varies by
  about ±10% between runs; the Black Forest drop showed in all three runs.
- Measured on PC (average FPS along the course, 1080p, before → after):
  island 183 → 193 with the Mobile renderer (100 → 105 Forward+); Alps, Black
  Forest and Tokyo the same; São Paulo and Paris about 3% lower with the
  Mobile renderer (1% with Forward+).
- Each model is loaded and split into parts once (`ModelKit` caches it), then
  recolored per variant; building a map takes up to about 0.1 s longer.
- New models must be imported by Godot before they load (`.import` next to
  each `.glb`, committed).
- A model that looks wrong can always go back to the procedural mesh: the
  callers only ask for a `Mesh`.
