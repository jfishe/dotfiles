---
paths:
  - "**/*.{md,markdown}"
---

# Markdown

- Lint and fix with `rumdl`; respect the flavor set in the repository's config.
- Identify the dialect (GFM, Pandoc, MyST) before editing. Preserve Pandoc
  attributes, citations, MyST directives and wikilinks.
- Keep the existing line wrapping; do not reflow paragraphs you are not changing.

## Zettelkasten (`~/zk`)

- Pandoc Markdown. The file name is the note's `YYYYMMDD-HHMM` id.
- New notes keep the front matter from `templates/note.tpl`; headings start at
  `##`.
- Build with `make` (`make help` lists targets). The PDF engine is XeLaTeX, so
  UTF-8 in `.bib` files is fine.
