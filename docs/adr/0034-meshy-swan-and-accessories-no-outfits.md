# 0034. Meshy swan body and accessories; no outfits

- **Status:** Accepted
- **Date:** 2026-12-06
- **Amends:** [0015](0015-swan-customization-and-equal-abilities.md), [0025](0025-scenery-models-made-with-meshy.md)

## Context

The swan was built from smooth primitives (ADR 0015), and accessories were
more primitives on the same model. Next to the Meshy scenery and animals (ADR
0025) it looked plain. We tried outfits (jackets, tank top, hoodie) first as
cloth layers drawn in code, then as whole dressed swans made by Meshy and cut
onto ours. Neither looked good enough on a moving, posed swan.

## Decision

- The swan's body, neck, head, beak and wings come from one Meshy model
  (`assets/models/swan/swan.glb`), cut into parts with pivots by `SwanMesh`.
  Legs, feet and eyes stay in code.
- Hats, wigs, glasses and lashes are Meshy models (smart topology, untextured,
  `assets/models/swan/accessories/`), loaded by `AccessoryMesh` and painted in
  code with the player's color. Glasses are split into frame and lenses by
  their pieces, so each takes its own color.
- Outfits are dropped: no outfit slot. Their ids (`jacket`, `winter_jacket`,
  `tank_top`, `hoodie`) are retired and never reused; old saves just lose them.
- Items still have fixed ids and stay color-only: no per-item texture.

## Consequences

- The swan matches the rest of the Meshy art.
- Each accessory model is ~4k triangles, shared by all swans (cached once per
  size); only the worn ones are drawn.
- Changing `swan.glb` may need the cut constants in `SwanMesh` retuned.
