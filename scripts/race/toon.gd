class_name Toon
extends RefCounted
## The cel-shaded look shared by the swans and the scenery: light cut into two
## flat tones (lit and shade) with a crisp edge, and a thin rim of light along
## the silhouette. The flat tones hide the faces of low-poly shapes, which the
## old soft wrapped light showed one by one. Costs the same as before.
##
## The shaders of the swan (feathers, legs, cloth, cape) do the same in their
## render_mode and fragment(): keep them in step with these values.

## Width of the edge between light and shade (the toon diffuse uses the
## roughness for it): small = crisp edge.
const EDGE := 0.08
## The toon light is twice as bright as the old wrapped light on the lit side:
## every sun is scaled by this, so the lit tone keeps the old brightness.
const SUN_SCALE := 0.55
## Rim light along the silhouette, and how much it takes the surface's color.
const RIM := 0.3
const RIM_TINT := 0.35


## Turns a standard material into the toon look. Keeps its colors and textures.
## Rim light only on things seen up close (the swans): on the ground it would
## light up every distant slope seen at a grazing angle.
static func style(mat: BaseMaterial3D, rim := 0.0) -> BaseMaterial3D:
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mat.roughness = EDGE
	if rim > 0.0:
		mat.rim_enabled = true
		mat.rim = rim
		mat.rim_tint = RIM_TINT
	return mat
