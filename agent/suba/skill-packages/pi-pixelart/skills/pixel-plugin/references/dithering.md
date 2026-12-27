# Dithering reference

Dithering mixes pixels of available colors to suggest intermediate tones.
Choose related colors and judge the result at native size, not only zoomed in.

## Available tool operations

For drawing a new two-color region, `draw_with_dither` takes:
- `sprite_path`, `layer_name`, `frame_number`;
- `region: {x, y, width, height}`, within the canvas;
- `color1`, `color2` as hex strings;
- `pattern` from the list below;
- optional `density` in 0..1.

The tool describes density 0 as all color1, 1 as all color2, and 0.5 as an even
mix. Verify the actual result for the chosen pattern, especially endpoints.
This call fills the region and can overwrite existing shapes and transparency.

| Purpose | Pattern strings |
| --- | --- |
| Ordered dithering | `bayer_2x2`, `bayer_4x4`, `bayer_8x8` |
| Error diffusion | `floyd_steinberg` |
| Coarse 50/50 texture | `checkerboard` |
| Organic/material texture | `grass`, `water`, `stone`, `cloud`, `brick` |
| Marks and grain | `dots`, `diagonal`, `cross`, `noise`, `horizontal_lines`, `vertical_lines` |

For reducing existing artwork, use `quantize_palette` with `dither: true`
instead. Its dither is Floyd–Steinberg; it has no Bayer matrix selector.
The two tools are not interchangeable.

## Manual two-color patterns

A/B are actual palette colors; dots below are not transparent instructions.

50% checkerboard:
```text
A B A B
B A B A
A B A B
B A B A
```

25% B sparse pattern, repeating over a 4×4 tile:
```text
B A B A
A A A A
B A B A
A A A A
```

Invert A/B for 75% B. For an exact custom texture, compute coordinates and submit
a batch to `draw_pixels` rather than inventing an unsupported pattern name.
Keep pattern phase consistent across tile edges and animation frames.

## Bayer matrices

2×2:
```text
0 2
3 1
```

4×4:
```text
 0  8  2 10
12  4 14  6
 3 11  1  9
15  7 13  5
```

For an N×N matrix M and desired fraction t of color B in 0..1, one manual
convention is: choose B when `t > (M[y % N][x % N] + 0.5) / (N*N)`,
otherwise choose A. Thresholds and t must be on the same normalized scale.
This is a manual convention, not a promise of the server's implementation.

Smaller matrices look coarser and more regular. Larger matrices offer more
threshold levels but can still reveal repetitive structure.

## Floyd–Steinberg intuition

After choosing a palette color, distribute the remaining color error to
unprocessed neighbors:
```text
         current   7/16
  3/16     5/16     1/16
```

This often produces less regular texture than ordered dithering. It can also
create unwanted speckle; for tiny sprites, clean hand-placed clusters may be
better. The quantizer handles the algorithm; do not assume arbitrary named
error-diffusion variants are exposed.

## Practical choices

- Smooth color reduction: quantization with optional Floyd–Steinberg.
- Deliberate two-color texture: a small, bounded dither-filled region.
- Brushed metal: sparse horizontal marks and high-contrast highlights.
- Fabric: restrained alternating pixels or vertical marks.
- Stone: irregular clusters with a small value range.
- Tiny icons: often no dithering at all.

Avoid blanket dither fills over a finished sprite. Preserve the silhouette,
material boundaries, and negative space; inspect the result before extending a
pattern across the whole image.
