# Palettes and constrained color

## Three operations that are not interchangeable

1. **Set a palette table:** `set_palette({sprite_path, colors})`, where
   `colors` is an array of `#RRGGBB` strings. This does not by itself recolor
   existing RGB pixels. On indexed art, changing entries can change the displayed
   meaning of existing indices; it is not a safe nearest-color remapping step.
2. **Draw using chosen colors:** pass explicit hex colors, optionally with
   `use_palette: true` on drawing tools that expose it.
3. **Optimize to a color count:** `quantize_palette` selects a generated palette.
   A target count is not a target set of prescribed colors.

Inspect `get_palette({sprite_path})` before modifications. Palette size is not
the number of actually used colors: default and unused entries may remain.
Indexed sprites have at most 256 entries; transparency can occupy a palette
index. Do not assume that a particular visible color or every palette index is
opaque. Verify transparency after conversion.

For existing files, copy before replacing/reordering palette entries. The tools
`set_palette_color`, `add_palette_color`, and `sort_palette` are available,
but their presence does not prove a particular index-remapping policy. Inspect
schemas and verify pixels on a copy before relying on palette reordering.

## Count reduction

`quantize_palette` arguments:
- `sprite_path`;
- `target_colors`: 2..256;
- `algorithm`: `median_cut`, `kmeans`, or `octree`;
- `dither`: boolean, enabling Floyd–Steinberg during quantization;
- optional `convert_to_indexed` and `preserve_transparency` booleans.

Set the optional booleans explicitly when the result matters. Start with
`median_cut` for a balanced result; consider `kmeans` for quality and
`octree` for a faster alternative. Benchmark locally rather than promising
fixed operation timings.

The result reports a palette, original/quantized color counts, and output color
mode. Inspect it and representative pixels. Preserved transparency can add an
entry to the requested visible-color count: the port's four-color smoke study
reported five entries, one transparent. Do not demand exactly N distinct visible
colors if the source has fewer, count transparent entries as visible colors, or
equate a small count with a specific retro palette.

## Fixed-palette conversion

The current quantizer has no custom palette argument. Passing `target_colors: 4`
does not map an existing image to the Game Boy colors below.

For new art: begin in RGB, set the desired palette, and draw explicitly using
those colors or supported palette snapping. If indexed delivery is required,
perform conversion on a copy and verify the resulting palette and pixel colors;
do not assume generated quantization preserves a prescribed palette exactly.

For existing RGB art requiring exact prescribed colors, a bounded manual
workflow is possible:
1. Work on a copy and read pixels per layer/frame using paginated `get_pixels`.
2. Preserve alpha explicitly. Map opaque RGB values to the nearest target color
   using a documented metric (for a small simple job, squared RGB distance).
   This is a simplification, not a perceptually uniform color metric.
3. Batch-write the mapped hex values with `draw_pixels`, preserving coordinates
   and alpha. Visit all relevant layers/frames, not just the merged preview.
4. Re-read and verify that visible colors belong to the target set.

For indexed inputs or semi-transparent art, first establish a safe conversion
and transparency policy. If the exposed tools cannot do it reliably, explain the
gap instead of claiming the palette table replacement completed a remap.

## Useful preset starting points

These are stylistic palettes, not guarantees of hardware compliance. RGB
approximations of physical displays can vary.

### Game Boy-inspired green, darkest to lightest

```json
["#0F380F", "#306230", "#8BAC0F", "#9BBC0F"]
```

### Four-tone grayscale

```json
["#000000", "#555555", "#AAAAAA", "#FFFFFF"]
```

### PICO-8 base palette

```json
[
  "#000000", "#1D2B53", "#7E2553", "#008751",
  "#AB5236", "#5F574F", "#C2C3C7", "#FFF1E8",
  "#FF004D", "#FFA300", "#FFEC27", "#00E436",
  "#29ADFF", "#83769C", "#FF77A8", "#FFCCAA"
]
```

### C64-inspired palette

```json
[
  "#000000", "#FFFFFF", "#880000", "#AAFFEE",
  "#CC44CC", "#00CC55", "#0000AA", "#EEEE77",
  "#DD8855", "#664400", "#FF7777", "#333333",
  "#777777", "#AAFF66", "#0088FF", "#BBBBBB"
]
```

### Custom five-color skin-tone ramp

```json
["#3A2419", "#5C3A28", "#8D5A3E", "#B8825C", "#E6B896"]
```

For NES or other hardware-targeted requests, ask whether the goal is an inspired
look or actual target compatibility. Screen color counts alone do not capture
per-sprite, transparency, tile, and scanline constraints.
