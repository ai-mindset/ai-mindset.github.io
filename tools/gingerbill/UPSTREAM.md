# gingerBill SSG provenance

These files are a **local fork**, copied from gingerBill's actual website
generator, rather than an independent implementation inspired by it.

- Repository: <https://github.com/gingerBill/gingerBill.org>
- Branch: `source`
- Revision: `994f56923f9a3a0c86d8db1f0c119706eb1b47f8`
- Original directory: `generator/`
- Original author: Ginger Bill

Original source SHA-256 hashes, before our changes:

```text
904f26d74bc85792cb507c12835524ac4565f67afae7db15926b7cea0c1cc7bc  generator.odin
30bd50846140dfb24d5d0ecdd93772f7fb25902af35f02d2f1e42762d991ed7b  render_html.odin
```

The checked-out upstream revision has no repository license file. Its source
is attributed here; this repository's MIT notice does not relicense the
upstream-derived code.

## Local changes

`generator.odin` retains the upstream article-loading, rendering, article-writing,
and homepage pipeline. It is imported as an Odin package by `tools/site`, rather
than run as a separate executable. Only the pipeline used by this blog is kept;
the upstream demo entry point and its templates have been removed.

The `Site` callbacks integrate this blog's existing metadata parser, article and
homepage templates, heading slugs, output directory, and public URLs. Article
records also retain rendered HTML and tags for the existing search index.
Drafts and non-Markdown directory entries are skipped; file and parsing errors
are propagated to the build. The unused JSON5 reader, aliases, series, feeds,
upstream article index, fallback layouts, and duplicate summary renderer have
been removed. The blog supplies metadata, layouts, listings, and summaries.

`render_html.odin` retains the upstream HTML AST walker. Node access uses public,
opaque cmark-gfm bindings in `commonmark/`, replacing direct access to the private
CommonMark C structures. The parser enables the same GFM extensions the blog
already used. Tables, task-list items, and strikethrough are rendered as native
GFM subtrees.

`margin_notes.odin` adapts the upstream margin-note markup and paragraph grouping
to the parsed footnote tree. It replaces the original textual preprocessor,
which assumes single-line definitions and does not resolve every repeated
reference. Full note bodies, inline formatting, literal note syntax in code,
and legacy footnote fragments are preserved. Repeated notes within one paragraph
share their content and retain a backlink for each reference. Note blocks are
represented by styled spans so the inline margin container remains valid HTML.
The blog uses stable per-note numbering rather than a new number per occurrence.

The responsive styles in `site/style.css` place notes in the margin on wide
screens and expand them inline on narrow screens. `site/sidenotes.js` adapts the
upstream footer's collision-stacking script and adds keyboard and tap controls.
The controls use local JavaScript; no external assets are required.

The renderer preserves literal punctuation, existing Unicode heading slugs,
duplicate-heading suffixes, and footnote IDs. Heading closing tags and code-block
language classes are corrected. Small unused-import and variable-shadowing
changes let the upstream source pass this repository's `-vet` build.

Templates live only in `site/`. The article and homepage callbacks use
`site/post-template.html` and `site/index.html`, with shared headers and footers.
The blog's dark default, saved light theme, browser code, assets, and daily
visitor-estimate implementation remain in their existing locations. Upstream
analytics and external scripts are not included.

This is **not byte-for-byte upstream**. Those compatibility differences preserve
the published blog rather than adopting gingerBill's branding and URL conventions.

## Updating

Compare the two Odin files against `generator/` at the revision above before
updating the pin. Review upstream changes alongside the compatibility changes;
do not overwrite the fork wholesale. Run the documented build, audit, verification,
Odin tests, and browser tests after an update.
