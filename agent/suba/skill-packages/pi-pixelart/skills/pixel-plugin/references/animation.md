# Animation

## State and timing

Inspect the existing sprite first. MCP frame numbers start at **1** and must be
within the current frame count. Keep an explicit table of poses, durations, and
tag ranges for multi-animation work.

| Motion | Typical starting point |
| --- | --- |
| Subtle idle | 2–4 frames, 250–500 ms each |
| Walk | 4–8 frames, about 80–125 ms each |
| Run | 6–8 frames, about 60–100 ms each |
| Attack | 3–6 frames, variable timing |
| Jump | Anticipation, ascent, apex, descent, landing |

These are artistic suggestions, not engine or hardware requirements.
For even timing use `round(1000 / FPS)` milliseconds. Duration arguments accept
1..65535 ms, but very short times may be rounded or clamped by an output format
or viewer. GIF uses centiseconds, so 100 ms is a useful smoke-test value.

## Frame tools

- `add_frame({sprite_path, duration_ms})` returns `frame_number`. Do not
  assume which source cel contents were copied; inspect or explicitly redraw.
- `duplicate_frame({sprite_path, source_frame, insert_after})` returns
  `new_frame_number`. Use duplication when a known starting pose matters.
  `insert_after: 0` means append at the end, not insert before frame 1.
- `set_frame_duration({sprite_path, frame_number, duration_ms})` changes timing.
- `delete_frame({sprite_path, frame_number})` renumbers later frames; recheck
  frame references and tag ranges. The last remaining frame cannot be deleted.

Run these sequentially for one sprite. Never concurrently add/delete frames
while another call draws into frame numbers that can change.

When modifying a duplicate, remove obsolete pixels before adding a shifted
pose. Painting the new position alone leaves trails. Redraw the full cel or
clear just the old footprint using a transparency-capable operation whose
behavior has been checked for the sprite's color mode.

## Tags

`create_tag` takes:
- `sprite_path`, `tag_name`;
- `from_frame`, `to_frame`: 1-based inclusive range;
- `direction`: **`forward`, `reverse`, or `pingpong`**.

The API spelling is `pingpong`, not `ping-pong`. Ensure
`1 <= from_frame <= to_frame <= frame_count`. Use descriptive names such as
`idle`, `walk_left`, or `attack`; check existing tags before creating a name
collision. `delete_tag` removes a named tag; inspect its live schema first.

Tags describe frame ranges/playback direction, not universal GIF loop settings
or a guarantee that every engine imports them. `get_sprite_info` exposes frame
count and layer names but does **not** expose tag lists or frame durations in
this installation's declared result. For existing timing/tag inspection, export
a spritesheet with JSON to an approved scratch path and inspect the actual
metadata. Do not claim those fields came from `get_sprite_info`.

## Linked cels

Use `link_cel({sprite_path, layer_name, source_frame, target_frame})` only when
two cels should intentionally share image data. This suits a static background
or an unchanged accessory on its own layer. Changes to the shared image can
affect every linked cel; duplication and linking are different operations.

Create the target frames before linking. Do not link a character layer that
will need independent poses. The exposed tools do not include a dedicated
unlink operation; do not promise one.

## Artistic checks

- Establish strong key poses before adding in-between frames.
- Keep foot contact points and body proportions consistent.
- Use arcs, anticipation, and follow-through rather than just translating pixels.
- Make timing deliberate: windup, fast strike, slower recovery.
- Check the transition from last frame back to first for a loop.
- Inspect at native size as well as an integer-scaled preview.
- A tag or higher frame count alone does not establish a convincing animation.

Save the editable sprite, then use [exporting](exporting.md) for a GIF or
spritesheet. The [pulse example](examples.md) demonstrates the API sequence,
not a production-quality walk cycle.
