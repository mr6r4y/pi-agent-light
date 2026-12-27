---
name: pixel-plugin
description: Create, edit, animate, polish, and export pixel art through the configured Pixel MCP tools for Aseprite. Use for sprites, icons, tiles, pixel-art scenes, reference-image conversion, layers, animation frames and tags, walk or idle cycles, retro palettes, color quantization, dithering, shading, antialiasing, PNG or GIF output, and spritesheets with JSON metadata.
license: MIT
compatibility: Requires a configured Pixel MCP server and its working Aseprite backend. Uses existing MCP tools directly; no bundled executable or Claude plugin installation is needed.
---

# Pixel art with Pixel MCP

Use the existing MCP connection. Do not run the upstream bundled binary, install
another server, copy its MCP configuration, or run Claude setup commands.

## Load only the guidance needed

Paths below are relative to this skill directory. Markdown links inside a
reference resolve relative to that reference.

| Task | Read |
| --- | --- |
| New sprite, dimensions, drawing, layers, local image reference | [Creation](references/creation.md) |
| Frames, timing, tags, linked cels, movement | [Animation](references/animation.md) |
| Palette reduction, shading, outlines, selective AA | [Professional techniques](references/professional.md) |
| PNG/GIF, spritesheets, metadata, scaling, delivery | [Exporting](references/exporting.md) |
| Game Boy, PICO-8, C64, custom color ramps | [Palettes](references/palettes.md) |
| Bayer matrices, error diffusion, texture patterns | [Dithering](references/dithering.md) |
| Complete, corrected MCP call sequences | [Examples](references/examples.md) |

Start with the relevant workflow, not every reference. Combine workflows as
needed; there is no separate agent handoff or required slash-command sequence.

## Tool discovery and results

Tools in this installation have the prefix `mcp__pixel_mcp__`. Discover the
specific operation and inspect its live schema before calling it. When tools
are deferred, use Pi's `codemode`:

```js
text(await searchTools("pixel_mcp create_canvas get_sprite_info", { limit: 4 }));
text(await describeTool("mcp__pixel_mcp__create_canvas"));
```

Call a discovered tool as `await tools.mcp__pixel_mcp__create_canvas({...})`.
Live schemas override the examples if the server changes. Missing capabilities
are a reason to explain a limitation, not invent a tool or silently use a CLI.

- Inspect MCP `isError` and payload success fields, not just promise resolution.
- Prefer `structuredContent`; if absent, inspect JSON in text content. See the
  result helper in the examples. Stop on malformed or unexpected results.
- Preserve the native error. Check arguments and current sprite state before a
  bounded correction; do not blindly replay a mutation with uncertain effects.
- Use returned paths and frame numbers. Do not assume the server's temp directory,
  default layer name, active file, current frame, or output filename.

## Common workflow

1. Identify the subject, style, dimensions, transparency, animation needs, and
   final output paths. Ask only for details that materially affect the result.
   For an underspecified small sprite, propose 32×32 or 64×64 RGB and state it.
2. For an existing file, inspect it with `get_sprite_info`. Check dimensions,
   frame count, exact layer names, and color mode before editing.
3. Preserve existing work: agree on in-place editing or use `save_as` to an
   unused approved working path, then use the returned path for further edits.
   Palette replacement, quantization, shading, flattening, and scaling mutate
   the sprite; they are not preview-only operations.
4. Create or modify the base art, then animate or polish only as requested.
   Use explicit paths, layers, and frames for each operation.
5. Serialize operations on the same sprite, including exports/reads while it is
   being edited. Only batch independent sprites concurrently. Batch pixels in
   `draw_pixels` rather than issuing one call per pixel.
6. Save the editable `.aseprite` file to the agreed destination and export
   requested deliverables. Check for existing outputs before overwriting.
7. Verify metadata and representative pixels or an exported image. Metadata
   alone cannot establish visual quality. Report actual output paths,
   dimensions, frame counts, and limitations; distinguish checks from guesses.

## Conventions and boundaries

- Coordinates are zero-based: origin top-left, x rightward, y downward.
  Keep x in `0..width-1` and y in `0..height-1`.
- MCP frame arguments are **1-based**. For `export_sprite` only, `0` means
  all frames, not the first frame. JSON tag indices may use another convention.
- Use lowercase color modes: `rgb`, `grayscale`, `indexed`.
- Drawing colors are hex strings, not RGB objects or palette-index arguments.
  Use `#RRGGBB` or `#RRGGBBAA` where supported; palette arrays use `#RRGGBB`.
- A palette table is not the same as recoloring existing RGB pixels or remapping
  indexed art. See the palette guide before any palette conversion.
- Tool availability does not authorize overwriting files, changing server
  configuration, installing software, downloading reference images, or touching
  the system clipboard. Keep effects within the user's approved task.
- Do not promise tag-only/layer-only export, export-time scaling, configurable
  GIF loops, engine-native metadata, or hardware-compliant retro assets unless
  the actual workflow and outputs support that claim. See the export guide.
