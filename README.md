# Just-in-Time Learning

Notes on AI engineering, data, tools, and ways of working.

[Visit the site](https://ai-mindset.github.io)

A Markdown blog generated with Odin and hosted on GitHub Pages. Articles,
archives and navigation work without JavaScript; optional scripts add search,
theme preferences, sidenotes and a cumulative browser estimate.
The shared header links Notes, Archive, About and Resources.

## Development

Requires Odin `dev-2026-11`, libcurl development libraries and cmark-gfm
`0.29.0.gfm.13` with its extensions library. See the
[deployment workflow](.github/workflows/pages.yml) for dependency setup.
No npm dependencies are needed.

For the workspace-local cmark-gfm installation used in CI:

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

Preview runs at <http://127.0.0.1:8000>; an optional port follows `serve`.
Builds verify internal links, assets, archives and the search index before
replacing `_site/`. Run `odin run tools/site -- check-links` separately to check
external links.

Optional browser tests require Node 24+:

```sh
node --test --test-isolation=none tests/browser_test.mjs
```

## Writing and source layout

Posts live in `content/posts/YYYY-MM-DD-slug.md` with `layout: post`, a title,
a matching date and tags in the front matter. Set `draft: true` to exclude a post.
Published URLs use `/posts/slug.html`. Markdown supports tables, footnotes,
code blocks and raw HTML.

- `content/pages/`: About and Resources pages
- `site/`: Templates, styles, scripts and images
- `tools/site/`: Blog CLI, archives, validation, preview and counter synchronization
- `tools/ssg/`: Generation pipeline and Markdown renderer

## Deployment

[GitHub Actions](.github/workflows/pages.yml) validates changes with tests and a
content audit; pull requests also build and verify a preview. Main-branch runs
synchronize the counter, build and verify the site, then deploy to Pages.
Hourly runs refresh the counter snapshot. Only the publish job has write access.
If a deployment's tooling artifact has expired, use **Re-run all jobs**.

## Browser estimate

The footer shows an approximate cumulative browser count since its displayed
start date, refreshed during deployments and hourly runs. Each production
browser attempts counting once while its localStorage marker remains present.
Failed attempts are not retried; cleared storage, other devices and private
sessions can count the same person again. This estimates browsers, not people.
Earlier daily totals are not imported.

`counter-sync` uses `GITHUB_TOKEN` to initialize and read one permanent
`browsers.txt` asset in the `visitor-counter-lifetime-v4` release. Its download
count supplies `counter/visitors.json` (`since`, `total`, `lastUpdated`).
**Retain the release and asset: deleting them loses the count.** A missing asset
in an existing release fails synchronization; inspect an incomplete initial
setup before removing an empty release to retry. The checked-in empty snapshot
is a development fixture. Local previews send no counting requests.

## Credits

The generation pipeline, HTML renderer and margin-note layout adapt
[Ginger Bill's Odin site generator](https://github.com/gingerBill/gingerBill.org/tree/994f56923f9a3a0c86d8db1f0c119706eb1b47f8/generator).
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
