# Exporting and delivery

## Establish the deliverable

Confirm source sprite, output directory, format, requested frames, scale,
transparency needs, and whether editable source and metadata are required.
Use absolute paths accessible to the MCP server. Check that destinations are
unused or that overwriting is authorized.

Start with `get_sprite_info({sprite_path})`. It returns dimensions, color mode,
frame count, layer count, and layer names—not frame durations or tag lists.

## Static images and GIF

Use `export_sprite` with all four arguments:

| Argument | Meaning |
| --- | --- |
| `sprite_path` | Existing source `.aseprite` path |
| `output_path` | Destination image path |
| `format` | `png`, `gif`, `jpg`, or `bmp` |
| `frame_number` | 1-based frame, or **0 for all frames** |

- Static PNG: choose a specific frame, normally 1 for a single-frame sprite.
- Animated GIF: choose `format: "gif"`, `frame_number: 0`, and verify the
  output's frame count/timing. Set durations on the sprite before export.
- PNG sequence: iterate explicitly over frames 1..N with distinct output paths.
  Do not assume all-frame PNG export creates a particular filename pattern.
- Prefer PNG for lossless art and partial transparency. JPEG is lossy and has no
  alpha channel; do not choose it as the default pixel-art delivery format.
- GIF has limited palette entries and binary transparency. Its timing is in
  centiseconds, so millisecond durations may be rounded; viewers can also clamp
  short delays. Do not promise exact arbitrary millisecond playback.

The tool returns `exported_path` and `file_size`; inspect those rather than
guessing a file size. There are no separate PNG/GIF tool methods in this port.

## Spritesheets with JSON

Use `export_spritesheet` with:
- `sprite_path`, `output_path`;
- `layout`: `horizontal`, `vertical`, `rows`, `columns`, or `packed`;
- `padding`: 0..100 pixels between frames;
- `include_json`: boolean.

For a simple deterministic strip, use horizontal or vertical. The API has no
`grid` spelling and no row/column-count arguments. For a balanced layout, inspect
the actual behavior of rows/columns rather than promising a precise grid shape.
Packed layouts require reading metadata, not calculating frame positions from a
uniform-grid assumption.

With `include_json: true`, use the returned `metadata_path`; do not assume the
JSON basename. The result also reports `spritesheet_path` and `frame_count`.

Inspect the JSON itself:
- `frames` may be an array or a filename-keyed object.
- Check rectangles, source sizes, trimming/rotation fields, and durations.
- Inspect `meta.frameTags` if tags were requested. API tag arguments are
  1-based; native Aseprite JSON commonly uses zero-based inclusive ranges.
  Verify the file before converting indices.
- Do not fabricate missing tag, layer, or timing metadata.

## Integer scaling without changing the original

There is no export-time `scale` argument on the current export tools.
For a 2× or 4× delivery:

1. Save a separate working copy with
   `save_as({sprite_path, output_path: unusedCopyPath})`.
2. Use the returned `file_path` as the source for further operations.
3. Call `scale_sprite({sprite_path: copyPath, scale_x: factor,
   scale_y: factor, algorithm: "nearest"})`.
4. Export from that copy, using only the real export parameters.
5. Verify output dimensions equal original dimensions × factor and recheck the
   original when preserving it is an acceptance criterion.

Use equal positive integer factors for pixel-perfect enlargement. Bilinear
interpolation blurs hard edges. Scaling is a mutation, not a read-only preview.
Keep or remove scratch copies according to the task; do not delete user files.

## Features not directly exposed

| Upstream-style option | What to do here |
| --- | --- |
| Tag-only export | No direct tag/range argument. Inspect JSON to determine the range; use an authorized separate copy and carefully remove out-of-range frames, or explain the limitation. |
| Layer-only export | No direct layer selector. If needed, copy the sprite and remove unwanted layers there; never strip the original implicitly. |
| GIF loop count/play-once | No loop parameter. Do not infer loop semantics from a tag's direction. |
| Export-time scale/background | Scale or prepare a background on a separate working copy; no invented switches. |
| Exact sheet rows/columns | Not parameterized here; verify layout or explain the limitation. |
| Engine-native atlas/resource | Inspect and adapt actual metadata for the target engine; do not label generic JSON as a native asset. |

For optional tag isolation on a copy, delete frames after the selected range
first, in descending order, then frames before it in descending order. Recheck
count, timing, and tags after renumbering. This is an extra mutation workflow,
not a hidden argument accepted by an exporter.

Do not fall back to the bundled executable or configure another server to fill
these gaps without separate approval.

## Engine guidance, not automatic import

- **Unity:** import as Sprite (2D and UI), Multiple when applicable, use point
  filtering, and slice deliberately. Top-left atlas coordinates need conversion
  for bottom-left-origin consumers; do not assume generic JSON is a Unity asset.
- **Godot:** use appropriate AtlasTexture/SpriteFrames resources and point/nearest
  filtering. Plain exported JSON is not automatically a native resource.
- **Phaser:** confirm whether the actual JSON matches the loader's atlas format
  before using `load.atlas`; an evenly spaced strip can use `load.spritesheet`.
- Padding separates frames but is not the same as edge extrusion. Choose import
  filtering/mipmaps accordingly; do not promise padding alone prevents bleeding.

## Verify and report

Check that each returned file exists, is nonempty, and matches the requested
format, dimensions, and frame count. Inspect representative pixels or a preview
for transparency, sharpness, and visual content. Inspect metadata for actual
coordinates/durations/tags when those are required.

Report:
- editable source and exported paths;
- format, observed dimensions, frames, and size when checked;
- metadata path and actual contents relevant to the request;
- checks performed and unsupported/unverified options.

Do not call a file game-ready solely because the exporter succeeded. See the
[examples](examples.md) for supported call sequences.
