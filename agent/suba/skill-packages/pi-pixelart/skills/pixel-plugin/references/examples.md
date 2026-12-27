# Corrected MCP examples

These are small API examples adapted from the upstream workflows, not a complete
art gallery. Examples 1–3 are independent; example 4 uses the output of example 1.
Run each in a single Pi `codemode` call with the shared preamble prepended.

Replace the output placeholder with an existing, approved, **unused** absolute
directory. These examples create named sprite/image files and can overwrite
those names if repeated. Do not run them against unapproved or occupied paths.
No example installs software, uses the clipboard, or changes MCP configuration.

Inspect live schemas before executing; the registered names below match this
installation at port time.

## Shared preamble

```js
const outputDir = "/ABSOLUTE/APPROVED/OUTPUT";
if (outputDir === "/ABSOLUTE/APPROVED/OUTPUT") {
  throw new Error("Choose an existing, approved, unused output directory first");
}
function data(result) {
  if (result.isError) throw new Error(JSON.stringify(result));
  let value = result.structuredContent;
  if (value === undefined) {
    for (const part of result.content ?? []) {
      if (part.type !== "text") continue;
      try { value = JSON.parse(part.text); break; } catch {}
    }
  }
  if (!value || typeof value !== "object" || Array.isArray(value) ||
      value.success === false || value.Success === false) {
    throw new Error("Unexpected MCP result: " + JSON.stringify(result));
  }
  return value;
}
```

Inspect required fields on the returned object before using them. If a call
fails, earlier successful mutations are not rolled back.

## 1. Transparent 8×8 heart

Expected: a red heart on transparent RGB art, plus an editable file and a PNG.

```js
let sprite = data(await tools.mcp__pixel_mcp__create_canvas({
  width: 8, height: 8, color_mode: "rgb"
})).file_path;
data(await tools.mcp__pixel_mcp__add_layer({
  sprite_path: sprite, layer_name: "Art"
}));
const rows = [
  "........", ".##..##.", "########", "########",
  ".######.", "..####..", "...##...", "........"
];
const pixels = [];
rows.forEach((row, y) => [...row].forEach((cell, x) => {
  if (cell === "#") pixels.push({x, y, color: "#FF0000"});
}));
data(await tools.mcp__pixel_mcp__draw_pixels({
  sprite_path: sprite, layer_name: "Art", frame_number: 1, pixels
}));
sprite = data(await tools.mcp__pixel_mcp__save_as({
  sprite_path: sprite, output_path: outputDir + "/heart.aseprite"
})).file_path;
text(data(await tools.mcp__pixel_mcp__export_sprite({
  sprite_path: sprite, output_path: outputDir + "/heart.png",
  format: "png", frame_number: 1
})));
text(data(await tools.mcp__pixel_mcp__get_sprite_info({sprite_path: sprite})));
```

## 2. Two-frame pulse, GIF and spritesheet

Expected: one square alternates blue/yellow at 125 ms per frame. The `pulse`
tag describes frames 1..2; its direction is not a configurable GIF loop count.

```js
let sprite = data(await tools.mcp__pixel_mcp__create_canvas({
  width: 16, height: 16, color_mode: "rgb"
})).file_path;
data(await tools.mcp__pixel_mcp__add_layer({
  sprite_path: sprite, layer_name: "Art"
}));
const square = {
  sprite_path: sprite, layer_name: "Art", frame_number: 1,
  x: 4, y: 4, width: 8, height: 8, color: "#29ADFF", filled: true
};
data(await tools.mcp__pixel_mcp__draw_rectangle(square));
const frame = data(await tools.mcp__pixel_mcp__duplicate_frame({
  sprite_path: sprite, source_frame: 1, insert_after: 0
})).new_frame_number;
data(await tools.mcp__pixel_mcp__draw_rectangle({
  ...square, frame_number: frame, color: "#FFEC27"
}));
for (const frame_number of [1, frame]) {
  data(await tools.mcp__pixel_mcp__set_frame_duration({
    sprite_path: sprite, frame_number, duration_ms: 125
  }));
}
data(await tools.mcp__pixel_mcp__create_tag({
  sprite_path: sprite, tag_name: "pulse",
  from_frame: 1, to_frame: frame, direction: "pingpong"
}));
sprite = data(await tools.mcp__pixel_mcp__save_as({
  sprite_path: sprite, output_path: outputDir + "/pulse.aseprite"
})).file_path;
text(data(await tools.mcp__pixel_mcp__export_sprite({
  sprite_path: sprite, output_path: outputDir + "/pulse.gif",
  format: "gif", frame_number: 0
})));
text(data(await tools.mcp__pixel_mcp__export_spritesheet({
  sprite_path: sprite, output_path: outputDir + "/pulse-sheet.png",
  layout: "horizontal", padding: 0, include_json: true
})));
```

GIF may round 125 ms to centiseconds. Use the spritesheet metadata to verify
the editable source's 125 ms durations rather than promising exact GIF timing.

## 3. Dither, palette-constrained shading, generated quantization

Expected: a 32×16 texture/shading study reduced to four visible colors, plus a
transparent palette entry in this installation (five reported entries total).
Verify the returned palette and actual pixels: the target color count is not
necessarily the total entry count when transparency is preserved. This is not
an exact Game Boy palette conversion.

```js
let sprite = data(await tools.mcp__pixel_mcp__create_canvas({
  width: 32, height: 16, color_mode: "rgb"
})).file_path;
data(await tools.mcp__pixel_mcp__add_layer({
  sprite_path: sprite, layer_name: "Art"
}));
const palette = ["#0F380F", "#306230", "#8BAC0F", "#9BBC0F"];
data(await tools.mcp__pixel_mcp__set_palette({sprite_path: sprite, colors: palette}));
data(await tools.mcp__pixel_mcp__draw_with_dither({
  sprite_path: sprite, layer_name: "Art", frame_number: 1,
  region: {x: 0, y: 0, width: 16, height: 16},
  color1: palette[0], color2: palette[3], pattern: "bayer_4x4", density: 0.5
}));
data(await tools.mcp__pixel_mcp__draw_rectangle({
  sprite_path: sprite, layer_name: "Art", frame_number: 1,
  x: 18, y: 2, width: 12, height: 12, color: palette[2], filled: true
}));
data(await tools.mcp__pixel_mcp__apply_shading({
  sprite_path: sprite, layer_name: "Art", frame_number: 1,
  region: {x: 18, y: 2, width: 12, height: 12}, palette,
  light_direction: "top_left", intensity: 0.5, style: "hard"
}));
text(data(await tools.mcp__pixel_mcp__quantize_palette({
  sprite_path: sprite, target_colors: 4, algorithm: "median_cut",
  dither: false, convert_to_indexed: true, preserve_transparency: true
})));
sprite = data(await tools.mcp__pixel_mcp__save_as({
  sprite_path: sprite, output_path: outputDir + "/study.aseprite"
})).file_path;
text(data(await tools.mcp__pixel_mcp__export_sprite({
  sprite_path: sprite, output_path: outputDir + "/study.png",
  format: "png", frame_number: 1
})));
```

## 4. Integer-scale export on a copy

Requires `heart.aseprite` from example 1 in the selected directory.
Expected: the original stays 8×8; the working copy and PNG become 32×32.

```js
const original = outputDir + "/heart.aseprite";
const copy = data(await tools.mcp__pixel_mcp__save_as({
  sprite_path: original, output_path: outputDir + "/heart-4x.aseprite"
})).file_path;
data(await tools.mcp__pixel_mcp__scale_sprite({
  sprite_path: copy, scale_x: 4, scale_y: 4, algorithm: "nearest"
}));
text(data(await tools.mcp__pixel_mcp__export_sprite({
  sprite_path: copy, output_path: outputDir + "/heart-4x.png",
  format: "png", frame_number: 1
})));
text({original: data(await tools.mcp__pixel_mcp__get_sprite_info({
  sprite_path: original
})), copy: data(await tools.mcp__pixel_mcp__get_sprite_info({
  sprite_path: copy
}))});
```
