# Web research tool recipes

Read the applicable section before using advanced options or the document fallback.
These recipes describe the tools used by the existing web prompts. Follow active
schemas and the calling profile when they differ; do not change configuration to
make an example work. Examples are illustrative, not executed research.

## Brave search options

Every `web_search` call needs 1–10 non-empty query strings. Split larger batches;
`maxResults` controls results per query and has separate schema limits.

Select mode at **`options.mode`**, not top-level `mode`:

| Mode | Use | Mode-specific options object |
| --- | --- | --- |
| `web` | General discovery | `options.web` |
| `news` | Recent reporting and events | `options.news` |
| `llm_context` | Extracted context for reasoning/synthesis | `options.llmContext` |
| `images` | Visual references | `options.images` |
| `videos` | Video discovery | `options.videos` |
| `places` | Businesses, venues, and other POIs | `options.places` |

- Freshness filters such as `pd`, `pw`, `pm`, and `py` belong under the relevant
  mode-specific object for web/news/videos/llm_context. Images and places do not
  expose this filter.
- Pagination offsets exist for web/news/videos only. Do not invent offsets for
  llm_context, images, or places.
- Prefer places for direct POI listings. Set `options.places.includeDetails=true`
  when addresses, ratings/review counts, hours, contact details, or richer POI
  metadata are needed. Set `includeDescriptions=true` only for qualitative
  summaries; these options add latency and calls.
- For local/near-me grounding in llm_context, use
  `options.llmContext.enable_local=true` when appropriate.
- If the active provider differs, inspect its schema rather than reusing these
  Brave-only fields or configuring a different provider.

Example of nested options; the freshness filter is appropriate only when the
question needs recent coverage:

```json
{
  "queries": ["Node.js release schedule", "Node.js LTS support dates"],
  "maxResults": 5,
  "options": {
    "mode": "web",
    "web": { "freshness": "pm", "offset": 0 }
  }
}
```

## Crawl4AI extraction

### Ordinary pages and Trafilatura

```json
{
  "url": "https://example.com/",
  "extractor": "trafilatura",
  "output_format": "markdown"
}
```

Read the extracted artifact returned by the tool before relying on it.

- Trafilatura supports single-page `markdown`, `md`, or `text`. Plain
  `output_format="text"` requires Trafilatura; it is not a standalone Crawl4AI mode.
- Do not combine Trafilatura with `deep_crawl`, `question`, `json_extract`,
  `schema_path`, or `extraction_config`.
- Markdown formatting and tables are preserved by default. Use
  `include_links=true` when link targets matter and `include_images=true` when
  image alt text/source URLs matter. Disable tables only when unnecessary.
  The `include_*` options require Trafilatura; do not enable `include_links` or
  `include_formatting` with plain-text output.
- `bm25_query` can filter single-page Markdown or Trafilatura text. Do not combine
  it with deep crawling, questions, or structured JSON extraction. A high
  `bm25_threshold` can discard relevant text or produce an empty artifact.
  Inspect an unfiltered extraction when omissions matter; filtered absence is
  not evidence that the source lacks information.
- For a large/slow page, consider `timeout=90` on the initial call. Record timeout
  diagnostics and any uncertainty, then use a bounded retry or another permitted
  source/tool within budget; timeouts do not require approval or a research pause.

### Structured output

- `output_format="json"` requires an extraction strategy: either `json_extract`
  or both `schema_path` and `extraction_config`. Omit Trafilatura.
- Schema/config files must already exist and be approved for this task; this
  recipe does not authorize creating configuration files.
- `json_extract` needs a separately configured Crawl4AI LLM provider. The current
  Pi model does not establish that prerequisite. If missing or unknown, skip LLM
  extraction and use an already-available permitted method or report partial
  findings; do not install, configure anything, or wait for recovery approval.
- Read extracted values in context and check the source passage when correctness
  matters. An extraction model's output is not independent corroboration.

### Multiple linked pages

Prefer separate Trafilatura calls for a few known pages. Use `deep_crawl` only
when linked-page coverage is needed, with an explicit positive integer
`max_pages` inside the assignment's page budget. Use `output_format="markdown"`
or `"all"` and omit Trafilatura. Deep crawl with JSON output is unsupported.

## Conditional document fallback

Use only when a needed PDF, DOCX, PPTX, XLSX, or image is linked from an inspected
source or supplied in the task, and Crawl4AI has a diagnosed source-format/content
limitation. Record crashes, missing dependencies, broken transports, and uncertain
failures rather than concealing them, then continue with permitted alternatives.
A failure does not expand this fallback's source-format or authorization limits.

1. **Check authority first.** The active profile/assignment must permit the shell
   operations, document download, temporary artifacts, and manual reads below.
   This reference grants none of them. If not permitted, skip this fallback and
   continue with other authorized research. Read the existing
   [Liteparse manual](../../liteparse/SKILL.md) completely
   before first use, subject to the narrower rules here and in the active profile.
   Setup/install examples and dependency-downloading helpers are not authorized.
2. **Use the actual document.** Reuse a returned original binary when available.
   Otherwise download only a relevant public document URL supplied in the task or
   verified in search/crawl output, using existing `curl`. Never parse extracted
   Markdown or `*.raw.html` as though it were the original PDF/Office document.
   An HTML error/login page saved with a document extension is not a valid input.
3. **Bound downloads and artifacts.** When authorized, create a unique directory
   with `mktemp -d /tmp/pi-web-liteparse-XXXXXX`. Record its actual path and source
   URL; reuse it across calls. Use fixed local filenames with correct extensions,
   quote paths/URLs, and never execute downloaded content or interpolate it as
   shell code. Use `curl --fail --location`, HTTP(S)-only initial/redirect
   protocols, finite connect/overall timeouts, and an explicit size limit
   (default 50 MiB; obtain approval before exceeding it). Respect source budgets,
   rate limits, robots/access controls, and paywalls. No credentials, login
   automation, private/local-network URLs, or executable downloads.
4. **Parse once and reuse.** For a born-digital PDF, use the pattern below.
   Replace the placeholder paths with the recorded absolute artifact paths;
   these are not commands to run without scope approval.

   ```sh
   lit parse "/absolute/path/source.pdf" --format text --no-ocr -o "/absolute/path/source.txt"
   grep -n -i -F -C4 -- 'term' "/absolute/path/source.txt" | head -60
   ```

   Batch bounded term searches, then use `read` with `offset`/`limit` for relevant
   passages. Do not dump whole large documents or load layout JSON without need.
   Do not reparse for every question.
5. **Use OCR or visuals only when needed.** For a confirmed scan/image, one
   evidence-driven OCR pass after inadequate text-layer extraction is appropriate
   only with already-available prerequisites. Office conversion likewise needs
   existing prerequisites. Do not install packages or allow automatic dependency
   or model downloads. When text cannot resolve a figure/table, render one
   relevant page at modest DPI, then read the image:

   ```sh
   lit screenshot "/absolute/path/source.pdf" --target-pages "13" --dpi 150 -o "/absolute/path/shots/"
   ```

   Page 13 is an example, not a verified source reference. Do not repeatedly
   render pages without new evidence.
6. **Read, verify, and cite.** Cite the original public document URL and verified
   page/section references, not temporary paths. Distinguish printed page numbers
   from PDF page indices. Disclose incomplete extraction and OCR uncertainty;
   never infer missing content from a failed parse.

Shell scope is limited to the authorized finite download, temporary-artifact
creation, Liteparse parse/screenshot, and inspection/search of those documents
and outputs. It does not include unrelated filesystem searches, scripts, services,
project edits, or cleanup outside that scope. Missing utilities, converters or
OCR prerequisites, parser crashes, and uncertain failures are non-blocking
limitations: record them, skip the unavailable path, and continue with other
permitted sources/tools or partial findings. Do not install software or silently
substitute tools; disclose any fallback used.

## Local artifacts

Use actual tool-returned paths for extraction and search overflow files.
Default examples are `.crawl4ai/outputs/` and
`/tmp/pi-web-providers-*/output.txt`; they are not filenames to guess. Custom
`crawl4ai.output_file` destinations require explicit authorization and must not
overwrite project files. Skill/reference reads and Liteparse artifacts must
also fit the calling profile's local-reading and write scope.
