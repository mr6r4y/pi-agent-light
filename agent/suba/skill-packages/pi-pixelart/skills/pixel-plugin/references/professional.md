# Professional pixel-art techniques

Work on a copy unless destructive polishing is authorized. Begin with
`get_sprite_info` and `get_palette`, then inspect the image or relevant pixels.
A default palette can contain unused colors; do not quantize merely because its
table is large. Prioritize silhouette, value contrast, clusters, and coherent
lighting before adding texture.

## Dithering and color reduction

These are different operations:
- `quantize_palette`: reduces existing art to a generated palette; optional
  `dither: true` enables Floyd–Steinberg during remapping.
- `draw_with_dither`: **fills a rectangular region** with two supplied colors
  and a chosen pattern. It is not a nondestructive filter over existing detail.

Use [palettes](palettes.md) for quantization and exact-palette limitations.
Use [dithering](dithering.md) for pattern names, density, and manual matrices.

For a smooth gradient, use restrained dithering between adjacent tones.
For a coarse retro texture, try checkerboard or Bayer 2×2. Keep the texture
subordinate to the subject; excess high-frequency noise obscures small sprites.

## Shading: two distinct APIs

Both shading tools need `sprite_path`, `layer_name`, `frame_number`,
`light_direction`, `intensity` (0..1), and `style`.

Light directions: `top_left`, `top`, `top_right`, `left`, `right`,
`bottom_left`, `bottom`, `bottom_right`.

| Tool | Extra arguments | Valid styles | Tradeoff |
| --- | --- | --- | --- |
| `apply_auto_shading` | `hue_shift` boolean | `cell`, `smooth`, `soft` | Can generate additional palette colors |
| `apply_shading` | `region: {x,y,width,height}`, `palette` ordered darkest to lightest | `hard`, `smooth`, `pillow` | Palette-constrained region treatment |

Do not interchange style enums between the two tools. Prefer directional
`cell`/`hard` shading for readable small sprites. Pillow shading is a supported
special effect, not a default recommendation for realistic lighting.
Start with a moderate intensity and inspect before another pass: repeated
shading accumulates changes.

For manual control:
1. Choose one clear light source.
2. Define shadow, base, and highlight tones with strong value separation.
3. Place coherent pixel clusters on surfaces facing away from/toward the light.
4. Shift shadows cooler and highlights warmer where the scene calls for it;
   hue shifting is an artistic choice, not a universal formula.
5. Add reflected light or specular highlights selectively.

Do not automatically forbid pure black/white; those can be intentional in a
constrained palette or a high-contrast material.

## Antialiasing and outlines

`suggest_antialiasing` needs the sprite, layer, and frame. Optional arguments:
`region`, `threshold` (0..255), `use_palette`, and `auto_apply`.
Begin with `auto_apply: false` to inspect suggestions; automatic application
changes pixels. Use palette snapping when preserving a limited palette.

Apply AA selectively to long diagonals and curves, usually one pixel wide.
Avoid smoothing intentionally crisp edges or tiny sprites until the native-size
view demonstrates a problem. AA against a particular background can create
halos when the sprite is later placed on a different background.

`apply_outline` needs the sprite, layer, frame, `color`, and `thickness`
(1..10). It operates around nontransparent pixels; allow canvas space for it and
verify edges rather than assuming expansion or clipping behavior.

## Color harmony and materials

`analyze_palette_harmonies({palette})` analyzes a supplied hex-color array.
It can help identify complementary, analogous, or triadic relationships, but it
does not mutate the sprite or choose a better composition for you.

- Metal: sharp value transitions and small bright specular clusters.
- Fabric: softer ramps, sparse texture, controlled contrast.
- Stone: irregular clusters and a few related tones, not uniform random noise.
- Wood: directional grain with restrained contrast.
- Preserve separation of foreground/background values.

## Review pass

Check at native size and integer zoom:
- Is the silhouette readable without internal details?
- Do shadows agree on light direction across materials and frames?
- Does dithering help a transition rather than flatten a solid surface?
- Are palette/transparency constraints still satisfied?
- Does every animation frame retain comparable shading and contrast?
- Did automatic processing introduce halos or erase intentional sharp edges?

Metadata success is not evidence of artistic improvement. Export a preview if
needed and compare before/after. See [examples](examples.md) for a small
API-focused dither, shade, and quantize sequence.
