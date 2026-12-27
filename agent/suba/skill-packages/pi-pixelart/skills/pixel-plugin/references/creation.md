# Creation and editing

## Plan the asset

Establish subject, silhouette, dimensions, background/transparency, and the
required deliverables. Useful starting sizes:

| Asset | Starting sizes |
| --- | --- |
| UI icon | 16×16, 24×24, 32×32 |
| Character or prop | 32×32, 48×48, 64×64 |
| Tile | 16×16, 32×32, 64×64 |
| Small scene | 128×128, 256×256 |

The canvas API accepts dimensions 1..65535, but those upper limits are not safe
working-size recommendations. Keep pixel art small unless the task needs more.

Choose `rgb` for flexible RGBA work, `grayscale` for monochrome work, or
`indexed` for up to 256 palette entries. Prefer RGB plus explicit palette
snapping for flexible constrained-color drafting; verify transparency carefully
if beginning directly in indexed mode.

## Create or open

For a new file:
1. Call `create_canvas({width, height, color_mode})`.
2. Capture the returned `file_path`. It is a temporary working file, not a
   final user deliverable.
3. Call `get_sprite_info({sprite_path})` to inspect the actual state.
4. Add a named layer with `add_layer({sprite_path, layer_name})` if needed.
   Use that exact name in subsequent calls.

For an existing sprite, start with `get_sprite_info`; there is no need to
create a replacement canvas or rely on a GUI-active document. Preserve the
original with `save_as` before destructive edits unless in-place changes are
authorized. A save to another path does not authorize later changes to the source.

## Draw explicit layers and frames

Drawing calls require `sprite_path`, `layer_name`, and `frame_number`.
A new sprite begins at frame 1; inspect existing files rather than assuming.

| Operation | Additional arguments and use |
| --- | --- |
| `draw_pixels` | `pixels: [{x, y, color}, ...]`; precise batched details |
| `draw_rectangle` | `x, y, width, height, color, filled`; blocks and outlines |
| `draw_circle` | `center_x, center_y, radius, color, filled`; circles, not arbitrary ellipses |
| `draw_line` | `x1, y1, x2, y2, color, thickness`; straight edges |
| `draw_contour` | `points: [{x, y}, ...], closed, color, thickness`; polyline or polygon boundary |
| `fill_area` | `x, y, color, tolerance`; flood fill from a seed |

Use `thickness: 1` for single-pixel lines. A closed contour does not expose a
fill switch; close the boundary and flood-fill deliberately if needed.
For exact-color flood fill use `tolerance: 0`. Check that the seed lies inside
the intended connected region.

The drawing tools expose optional `use_palette` snapping. It does not replace
defining a palette. Colors remain hex strings, not `colorIndex`, RGB objects,
or numeric palette indices.

Compose in passes: readable silhouette → broad colors → lighting → small details.
Keep backgrounds, subject, and effects separate only when it helps future
editing; extra layers are not mandatory. The last remaining layer cannot be
deleted. Flattening loses layer structure and belongs on a copy when needed.

## Local reference images

For a user-provided local image, `analyze_reference` takes:
- `reference_path`, `target_width`, `target_height`;
- optional `palette_size` (5..32), `brightness_levels` (2..10), and
  `edge_threshold` (0..255).

It returns guidance, not a completed hand-drawn asset. Use its composition,
palette, brightness, and edge analysis as input to a deliberate redraw.
Inspect the live result before relying on field names.

For a conversion workflow, `downsample_image` creates a new sprite from
`source_path`, `target_width`, `target_height`, and optional `output_path`.
Its box filtering can introduce blended colors; follow with palette work when
appropriate. `import_image` can place an image on a specified layer/frame:
inspect that tool's schema for its `image_path` and optional `position`.
Neither tool authorizes downloading images or modifying the source image.

## Check and deliver

- Re-read metadata after structural changes.
- Use `get_pixels` on a representative layer/frame region to verify colors.
  It is paginated; inspect `next_cursor` and follow it for a complete read.
- For visual inspection, export a PNG and use Pi's image-capable read tool.
  This is a real export/write, not a read-only preview.
- Save an editable `.aseprite` file at the approved path; do not report only a
  transient canvas path as the finished deliverable.

See [examples](examples.md) for a complete heart-icon sequence and
[exporting](exporting.md) for output verification.
