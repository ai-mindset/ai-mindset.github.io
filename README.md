# Just-in-Time Learning

Notes on AI engineering, data, tools, and ways of working.

[Visit the site](https://ai-mindset.github.io)

The blog is generated in Odin and hosted on GitHub Pages. `tools/site/` contains
the blog CLI, metadata, templates, asset copying, audits, verification, preview,
and counter synchronization. `tools/ssg/` contains the generation pipeline and
Markdown renderer, with cmark-gfm bindings in `tools/ssg/commonmark/`.
Odin generates post previews, summaries, topic/tag archives, and year/month
archives. A compact shared header links Writing, Archive, About, and Resources
on every page. Native links, contents disclosures, and archive navigation work
without JavaScript. HTML defaults
to dark; a small script restores a saved theme before painting. Optional scripts
provide full-text search, sidenote layout, and the daily browser estimate.

## Development

Use Odin `dev-2026-11` (also tested with nightly `9a69916`, November 3),
libcurl, and cmark-gfm `0.29.0.gfm.13`. On Linux install the libcurl development
package, then build and install that cmark-gfm tag with CMake, as shown in
`.github/workflows/pages.yml`. The older Ubuntu cmark-gfm `0.29.0.gfm.3` also
passes the local compatibility tests. The tool links `cmark-gfm`,
`cmark-gfm-extensions`, and `curl`; it uses opaque C handles rather than private
library layouts. The renderer uses cmark-gfm to preserve existing tables and linked
footnote parsing. A separate installation of plain libcmark is not needed.
No Bun, npm, or JavaScript build dependencies are needed.

When following CI's workspace-local cmark-gfm installation, expose its libraries
to the linker and runtime before running the commands below:

```sh
export LIBRARY_PATH="$PWD/.build/cmark/lib${LIBRARY_PATH:+:$LIBRARY_PATH}"
export LD_LIBRARY_PATH="$PWD/.build/cmark/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
```

```sh
odin test tools/site
odin run tools/site -- audit
odin run tools/site -- build
odin run tools/site -- verify
odin run tools/site -- serve
```

Preview runs at <http://127.0.0.1:8000>; an optional port follows `serve`.
It serves only generated public files and never sends visitor beacons.
Run `check-links` explicitly for the outbound network check; it is excluded from
normal builds so third-party availability cannot break publication.

Posts remain Markdown in `content/posts/`, named `YYYY-MM-DD-slug.md` with the
existing front matter. `draft: true` excludes a post. Dates must match filenames.
The build emits the same `/posts/slug.html` URLs and `posts.json` fields, plus
`/archive.html`, `/topics/*.html`, `/tags/*.html`, and
`/archive/YYYY[-MM].html` listings. The homepage keeps all posts in date order
with short plain-text previews; each article retains its full summary and tags.
The Archive page offers six curated topics, readable month links, and an
alphabetical disclosure containing every existing tag. Search filters the current
listing using `/search-index.json`, fetched only after typing. Space-separated
terms must all match; quoted phrases stay together. Search failure leaves every
post visible and reports the fallback. No browser code renders post cards or
fetches `posts.json`. Tables, footnotes, raw author HTML, code blocks, and stable heading anchors are supported.
Mathematical source notation is preserved; no new math rendering library is added.
Unicode anchor normalization uses the checked-in Unicode 14.0 NFKD mapping table,
with combining marks removed; it needs no external runtime library.

## CI and deployment

The workflow has two jobs: read-only validation and main-only publication.
Validation compiles the tooling, runs tests, and audits the content. Pull requests
and other non-publishing runs also build and verify a preview site. The pinned
cmark-gfm shared libraries are installed inside the workspace and cached by
Ubuntu version, architecture, dependency version, and workflow contents.
A cache miss builds them from the pinned tag.

Main-branch runs pass the tested executable and Markdown libraries together in
a short-lived artifact to the publish job. Only that job can write release assets
or deploy to Pages. It synchronizes the daily estimate, builds and verifies the
site once with the new snapshot, and deploys it. Every run builds the site once;
verification is part of the build. Jobs have bounded timeouts, and pull-request
validation uses a separate concurrency group from main-branch publication.
Tooling artifacts are retained for seven days. After they expire, use
"Re-run all jobs" to regenerate them before retrying publication.

## Daily browser estimate

On main-branch deployments and hourly schedules, the Odin `counter-sync` command
uses `GITHUB_TOKEN` to provision today and the next seven UTC days of tiny release
assets, grouped in annual `visitor-counter-daily-v3-YYYY` releases. It reads
paginated download metadata without downloading the assets. Existing assets are
never replaced. The old `visitor-counter-v2` lifetime total is not imported.

The generated snapshot at `/counter/visitors.json` contains `date` (UTC day),
`total` (nonnegative integer), and `lastUpdated` (UTC timestamp). A separate
`/counter/window.json` contains the first and last provisioned UTC days. The
shared footer displays the snapshot's date and timestamp, not a live total. Until the
first successful synchronization it displays an unavailable message. With
JavaScript disabled the dated snapshot remains visible, but no new browser
attempt is recorded.

Production browsers store only the last attempted UTC day in localStorage. Where
available, Web Locks serialize first attempts across tabs. Storage failures skip
counting. The day flag is set before the opaque, credential-free, referrer-free
GitHub request; an uncertain attempt is never retried. Expired provisioning
windows stop beacons. No cookie, random visitor token, IP-derived ID, or account
identifier is sent by our code; GitHub still receives normal network metadata.

This is an **estimate of daily browsers, not people**. Failed or blocked requests
undercount; cleared storage, simultaneous tabs without Web Locks, bots, and direct
asset downloads can overcount. Scheduled Actions can be delayed or disabled by
GitHub after repository inactivity. Synchronization errors fail deployment instead
of inventing a zero count; the previous deployment and dated snapshot remain.
The checked-in empty JSON files are development fixtures, never automated history
commits. No external service or paid infrastructure is used.

## Architecture and validation

The SSG loads articles, renders Markdown, and writes article and homepage HTML.
Its HTML AST walker renders ordinary Markdown; cmark-gfm renders extension
subtrees such as tables. Parser lifetimes are serialized because cmark-gfm
shares mutable state between parsers.
Site callbacks preserve the existing authoring format, templates, URLs, heading
anchors, homepage and search index. Margin notes group parsed footnotes by
paragraph so multiline notes, repeated references, and code remain intact.

At viewport widths of 1320px and above, notes appear in the right margin and
stack without overlapping. At narrower widths, activate a note number to expand
its note inline; activate it again or press Escape to close it. Dark and light
themes apply to notes too. Existing footnote fragments remain valid. Without
JavaScript, native note links reveal inline notes; desktop notes stay in the margin.
The small sidenote script handles collision avoidance and expanded-note controls.

Articles use a reading column of approximately 70 characters. Pages with at
least four second- or third-level headings receive a native Contents disclosure
that links to their existing heading IDs. Articles end with links to all writing
and their older/newer neighbors; these are generated in Odin. Shared header and
footer fragments live in `site/header.html` and `site/footer.html`. Search labels
identify whether they cover all posts or the current archive. Restored queries
are reapplied on initialization and after browser history navigation; empty
queries do not load the search index. Keyboard focus,
a skip link, touch targets, and reduced-motion preferences are handled in CSS.

The generator uses typed records, explicit allocation, a permanent build arena,
per-document scratch memory, embedded templates, and a staged output directory.
A complete build verifies every internal asset and fragment, archive page, and
search-index entry before replacing `_site/`. The homepage post list is generated in HTML, so reading and navigation
work without JavaScript. Optional browser-logic tests run with `node --test --test-isolation=none tests/browser_test.mjs`
using Node 24+ built-ins, without package installation. Odin tests cover parsing, dates, tables, multiline and
repeated footnotes, task lists, strikethrough, Unicode headings, literal template insertion, preview path
validation, tag URL collisions, archive membership, searchable text, and GitHub
metadata pagination, curated topics, article neighbors, contents links, and
preview truncation without changing article bodies. A shared HTML tokenizer
keeps comments, raw-text markup, and template contents out of contents links
and fragment validation; heading IDs are decoded and safely linked. Namespace
tracking preserves inline SVG and HTML inside `foreignObject`, including
self-closing SVG elements. Conditional `noscript` headings stay out of shared
contents links; internal links and fragments are verified with scripting both
enabled and disabled. Browser-logic tests also
cover lazy search, failed index
requests, restored queries, pending searches cleared by the reader, and theme
persistence failures.

## Credits

The generation pipeline, HTML renderer, and margin-note layout adapt
[Ginger Bill's Odin site generator](https://github.com/gingerBill/gingerBill.org/tree/994f56923f9a3a0c86d8db1f0c119706eb1b47f8/generator)
for this blog's content, templates, URLs, and parsed footnotes.
C dependencies retain their upstream licenses:
[cmark-gfm](https://github.com/github/cmark-gfm/blob/master/COPYING) and
[libcurl](https://github.com/curl/curl/blob/master/COPYING).

## License

Original writing by ai-mindset in posts and pages is
[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Credit ai-mindset
with source and license links, and note changes. Images and third-party
material are excluded. Original site code is [MIT licensed](LICENSE).
The adapted generator code credited above is excluded from that license;
its source revision includes no repository license file.
