# Just-in-Time Learning

Notes on AI engineering, data, tools, and ways of working.

[Visit the site](https://ai-mindset.github.io)

Built with Odin and hosted on GitHub Pages. Articles and navigation work
without JavaScript.

## Development

Requires Odin `dev-2026-11`, libcurl development libraries and cmark-gfm
`0.29.0.gfm.13` with its extensions library. See the
[deployment workflow](.github/workflows/pages.yml) for dependency setup. No npm
dependencies are needed.

If using the CI build of cmark-gfm, set the library paths first.

```sh
export LIBRARY_PATH="$PWD/.build/cmark/lib${LIBRARY_PATH:+:$LIBRARY_PATH}"
export LD_LIBRARY_PATH="$PWD/.build/cmark/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
```

```sh
odin test tools/site
odin run tools/site -- audit
odin run tools/site -- build
odin run tools/site -- serve
```

Preview at <http://127.0.0.1:8000> or pass a port after `serve`.
Builds verify internal links, assets, archives and the search index before
replacing `_site/`. Run `odin run tools/site -- check-links` separately to check
external links.

Optional browser tests require Node 24+.

```sh
node --test --test-isolation=none tests/browser_test.mjs
```

## Writing and source layout

Posts live in `content/posts/YYYY-MM-DD-slug.md` with `layout: post`, a title, a
matching date and tags in the front matter. Set `draft: true` to exclude a post.
Published URLs use `/posts/slug.html`. Markdown supports tables, footnotes, code
blocks and raw HTML.

- `content/pages/`: About and Resources pages
- `site/`: Templates, styles, scripts and images
- `tools/site/`: Blog CLI, archives, validation, preview and counter
  synchronization
- `tools/ssg/`: Generation pipeline and Markdown renderer

## Deployment

[GitHub Actions](.github/workflows/pages.yml) tests and audits changes, builds
previews for pull requests and publishes `main` to Pages. Counter updates are
scheduled hourly. If a tooling artifact expires, use **Re-run all jobs**.

## Browser estimate

The footer estimates browsers that interact with a visible page. IndexedDB
prevents duplicate attempts across tabs. The counter skips previews, 404s,
recognized bots and browsers with blocked storage. Passive readers are missed.
Cleared site data and direct downloads can inflate the estimate.

**Keep `browsers.txt` in the `visitor-counter-interactive-v5` release.**
Its download count supplies `counter/visitors.json`.

## Credits

The generation pipeline, HTML renderer and margin-note layout adapt
[Ginger Bill's Odin site generator](https://github.com/gingerBill/gingerBill.org/tree/994f56923f9a3a0c86d8db1f0c119706eb1b47f8/generator).
C dependencies retain their upstream licenses:
[cmark-gfm](https://github.com/github/cmark-gfm/blob/master/COPYING) and
[libcurl](https://github.com/curl/curl/blob/master/COPYING).

## License

Original writing by ai-mindset in posts and pages is
[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Credit ai-mindset
with source and license links, and note changes. Images and third-party material
are excluded. Original site code is [MIT licensed](LICENSE). The adapted
generator code credited above is excluded from that license; its source revision
includes no repository license file.
