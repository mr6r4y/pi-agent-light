# Pixel Plugin skill for Pi

A single skill entry point with demand-loaded references for creation, animation,
professional pixel-art techniques, and export through the existing Pixel MCP
connection.

## Use

After adding the files, run `/reload` in Pi, then for example:

```text
/skill:pixel-plugin create a 32x32 Game Boy-inspired tree sprite
/skill:pixel-plugin animate /path/to/hero.aseprite with a four-frame walk cycle
/skill:pixel-plugin export /path/to/hero.aseprite as a spritesheet with JSON
```

Natural-language selection is also enabled by the skill's description. This is
one skill, not the upstream plugin's five Claude slash commands. No commands,
executables, dependencies, MCP registrations, or configuration changes are
installed by this port. The existing server must already have a working
Aseprite backend and access to the input/output paths.

## Source and adaptation

Adapted from Brandon Williams's MIT-licensed
[willibrandon/pixel-plugin](https://github.com/willibrandon/pixel-plugin),
local source `/r/github.com/willibrandon/pixel-plugin`, revision `dee3506`.
The source material is the four `skills/pixel-art-*/` directories.

This is a condensed, corrected adaptation rather than a verbatim mirror:
- One Pi-compatible `SKILL.md` routes to focused references.
- Examples use the configured `mcp__pixel_mcp__*` namespace, explicit
  sprite/layer/frame arguments, lowercase modes, and hex colors.
- Export uses `export_sprite` and `export_spritesheet`; API frame numbers are
  1-based, with export frame 0 reserved for all frames.
- Shading styles, tag directions, quantization, and dithering follow the exposed
  schemas. Fixed-palette conversion is not conflated with color-count reduction.
- Unsupported upstream export switches and engine-specific metadata claims are
  documented as limitations rather than copied as working features.
- Technique guidance omits unverified performance claims and does not equate
  a retro-inspired palette with hardware compliance.

## Verification at port time

- Pi's native skill loader discovered one `pixel-plugin` skill with no diagnostics.
- Relative links, JSON palette samples, JavaScript syntax, tool names, and the
  copied license were checked locally.
- All four MCP example sequences ran successfully. Output inspection verified
  the heart's pixels/transparency, two animation frames, 125 ms source timing,
  the zero-based JSON tag range, indexed quantization, and exact 4× nearest
  scaling while the original stayed 8×8.
- The GIF rounded 125 ms to 120 ms. The four-visible-color study reported five
  palette entries including transparency; the guides explain both details.
- These checks did not run every exposed tool, validate artistic quality,
  exercise every export layout, test an engine import, or reload the interactive
  Pi session. Run `/reload` to activate the new skill in an existing session.

The examples are intentionally small, not an exhaustive gallery or a
guarantee of compatibility with future server versions. Inspect live tool
schemas. Preserve the included [MIT license and copyright notice](LICENSE) when
redistributing substantial portions.
