package main

import "core:testing"
import "core:mem/virtual"
import "core:strings"
import "core:fmt"
import "core:encoding/json"
import "core:sync"
import "core:thread"
import "core:time"
import "../ssg"

@(test)
metadata_and_calendar :: proc(t:^testing.T) {
    arena:virtual.Arena
    defer virtual.arena_destroy(&arena)
    context.allocator=virtual.arena_allocator(&arena)
    d:=front_matter("---\ntitle: \"A useful: post\"\ndate: 2024-02-29\nlayout: post\ntags: [\n odin,\n blog,\n]\n---\nBody", "fixture.md")
    testing.expect_value(t,d.title,"A useful: post")
    testing.expect_value(t,d.body,"Body")
    testing.expect_value(t,len(d.tags),2)
    testing.expect(t,valid_date(d.date))
    testing.expect(t,!valid_date("2025-02-29") && !valid_date("2024-13-01") && !valid_date("2024-00-00"))
}
@(test)
metadata_wrapped_tag_list :: proc(t:^testing.T) {
    arena:virtual.Arena
    defer virtual.arena_destroy(&arena)
    context.allocator=virtual.arena_allocator(&arena)
    d:=front_matter("---\ntags:\n\n  # Formatter-wrapped flow list\n  [\n    odin,\n    tools,\n  ]\n---\nBody", "wrapped.md")
    testing.expect_value(t,len(d.tags),2)
    testing.expect_value(t,d.tags[0],"odin")
    testing.expect_value(t,d.tags[1],"tools")
    testing.expect_value(t,d.body,"Body")
}

@(test)
markdown_compatibility :: proc(t:^testing.T) {
    defer normalizations=nil
    arena:virtual.Arena
    defer virtual.arena_destroy(&arena)
    context.allocator=virtual.arena_allocator(&arena)
    html:=markdown("# Café, World!\n\n## Repeated\n\n## Repeated\n\nA wrapped\nparagraph.\n\nBreak.  \nNext.\n\n| A | B |\n| --- | --- |\n| One | Two |\n\nA note[^2], again[^2].\n\n[^2]: First line.\n\n    Another paragraph.\n\n<div>Author HTML</div>\n\n```odin\nx < y\n```\n")
    for expected in ([]string{"id=\"cafe-world\"","id=\"repeated-2\"","<table>","id=\"footnote-2\"","id=\"footnote-ref-2-2\"","Another paragraph.","<div>Author HTML</div>","language-odin","x &lt; y"}) { testing.expect(t,strings.contains(html,expected),expected) }
    testing.expect(t,!strings.contains(html,"wrapped<br"))
    testing.expect(t,strings.contains(html,"Break.<br"))
    testing.expect(t,!strings.contains(markdown("Plain -- words"),"–"))
}
@(test)
markdown_renderer_extensions :: proc(t:^testing.T) {
    arena:virtual.Arena
    defer virtual.arena_destroy(&arena)
    context.allocator=virtual.arena_allocator(&arena)
    source := "A note[^a], another[^b], and again[^a].\n\n" +
        "| A | B |\n| --- | --- |\n| ~~Old~~ | Note[^b] |\n\n" +
        "- [x] Done\n- [ ] Pending\n\n" +
        "[^a]: First paragraph.\n\n    Second paragraph.\n\n[^b]: Another note.\n"
    html := ssg.render_html(&arena, source)
    for expected in ([]string{"<table>", "<del>Old</del>", "type=\"checkbox\"", "checked=\"\"",
            "id=\"footnote-a\"", "id=\"footnote-b\"", "id=\"footnote-ref-a-2\"",
            "id=\"footnote-ref-b-2\"", "Second paragraph.", "Another note."}) {
        testing.expect(t,strings.contains(html,expected),expected)
    }
    testing.expect_value(t,len(strings.split(html,"<section class=\"footnotes\"")),1)
    testing.expect_value(t,len(strings.split(html,"<span class=\"sidenote\"")),3)
    testing.expect_value(t,len(strings.split(html,"id=\"footnote-label\"")),2)
}

@(test)
markdown_parallel_parsers :: proc(t:^testing.T) {
    State :: struct {
        barrier: sync.Barrier,
        passed: [8]bool,
    }
    state: State
    workers: [8]^thread.Thread
    sync.barrier_init(&state.barrier, len(workers))
    for &worker, i in workers {
        worker = thread.create(proc(worker: ^thread.Thread) {
            state := cast(^State)worker.data
            arena: virtual.Arena
            defer virtual.arena_destroy(&arena)
            context.allocator = virtual.arena_allocator(&arena)
            // Concurrent first use must not register cmark's global flags twice.
            sync.barrier_wait(&state.barrier)
            passed := true
            for _ in 0..<16 {
                html := ssg.render_html(&arena, "| A | B |\n| --- | --- |\n| ~~Old~~ | New |\n\n" +
                    "- [x] Done\n\nhttps://example.org\n\nA note[^a].\n\n[^a]: Note body.\n")
                for expected in ([]string{"<table>", "<del>Old</del>", "type=\"checkbox\"", "checked=\"\"",
                        "href=\"https://example.org\"", "id=\"footnote-ref-a\"", "Note body."}) {
                    passed = passed && strings.contains(html, expected)
                }
            }
            state.passed[worker.user_index] = passed
        })
        assert(worker != nil, "cannot create Markdown test worker")
        worker.data = &state
        worker.user_index = i
        thread.start(worker)
    }
    for worker in workers { thread.join(worker); thread.destroy(worker) }
    for passed in state.passed { testing.expect(t, passed, "concurrent Markdown rendering") }
}
@(test)
margin_notes_preserve_literal_syntax :: proc(t:^testing.T) {
    arena:virtual.Arena
    defer virtual.arena_destroy(&arena)
    context.allocator=virtual.arena_allocator(&arena)
    source := "Literal `[^a]` and \\[^a].\\\n" +
        "A real note[^a] and again[^a].\n\n```text\n[^a]: literal code\n```\n\n" +
        "[^a]: First line with `x < y` and [a link](https://example.org).\n" +
        "    Continued in full.\n\n    Another paragraph.\n"
    html := ssg.render_html(&arena,source)
    for expected in ([]string{"<code>[^a]</code>", "[^a]: literal code", "id=\"footnote-ref-a\"",
            "id=\"footnote-ref-a-2\"", "id=\"sidenote-a-2\"", "x &lt; y", "Continued in full.",
            "Another paragraph.", "href=\"https://example.org\"", "sidenote-p"}) {
        testing.expect(t,strings.contains(html,expected),expected)
    }
    testing.expect_value(t,len(strings.split(html,"class=\"sidenote-number\"")),3)
    testing.expect_value(t,len(strings.split(html,"Another paragraph.")),2)
}
@(test)
template_literal_content :: proc(t:^testing.T) {
    arena:virtual.Arena
    defer virtual.arena_destroy(&arena)
    context.allocator=virtual.arena_allocator(&arena)
    html:=apply_template(Post{title="A & B",content="<p>$j POST_TITLE</p>"})
    testing.expect(t,strings.contains(html,"A &amp; B"))
    testing.expect(t,strings.contains(html,"<p>$j POST_TITLE</p>"))
}
@(test)
preview_paths :: proc(t:^testing.T) {
    arena:virtual.Arena
    defer virtual.arena_destroy(&arena)
    context.allocator=virtual.arena_allocator(&arena)
    for path in ([]string{"/../README.md","/%2e%2e/README.md","/posts/%2e%2e/README.md","/posts/a%00.html","/posts/a%5cb.html","/%GG","/.git/config","/README.md"}) { _,ok:=public_path(path); testing.expect(t,!ok,path) }
    path,ok:=public_path("/images/Go%20language%20spec.png")
    testing.expect(t,ok && path=="images/Go language spec.png")
    path,ok=public_path("/"); testing.expect(t,ok && path=="index.html")
    for public in ([]string{"/tags/C~2b~2b.html", "/archive/2026-11.html", "/archive.html", "/topics/ai-engineering.html", "/search-index.json", "/search.js"}) {
        target, allowed := public_path(public)
        testing.expect(t, allowed && target == public[1:], public)
    }
    testing.expect_value(t,content_type("style.css"),"text/css; charset=utf-8")
}

@(test)
native_archives_and_search_text :: proc(t:^testing.T) {
    arena:virtual.Arena
    defer virtual.arena_destroy(&arena)
    context.allocator=virtual.arena_allocator(&arena)
    posts := []Post{
        {title="New & useful", date="2026-11-28", tags=[]string{"C++", "C++", "C#", "café"}, url="/posts/new.html", content="<p><strong>TL;DR:</strong> New.</p>"},
        {title="Old", date="2025-01-02", tags=[]string{"C++"}, url="/posts/old.html"},
    }
    testing.expect(t,tag_url("C++") != tag_url("C#"))
    testing.expect(t,tag_url("café") != tag_url("cafe"))
    testing.expect(t,!strings.contains(tag_url("../a/b%~"), ".."))
    archives := archives_for(posts)
    testing.expect_value(t,len(archives),7)
    found_tag, found_month, found_year := false, false, false
    for a in archives {
        if a.tag == "C++" {
            found_tag = true
            testing.expect_value(t,len(a.posts),2)
            testing.expect_value(t,a.posts[0].title,"New & useful")
        }
        if a.period == "2026-11" {
            found_month = true
            testing.expect_value(t,a.title,"November 2026")
            testing.expect_value(t,len(a.posts),1)
            page := listing_page(a.posts[:],a.title,a.url)
            for expected in ([]string{"href=\"/archive.html\"", "aria-current=\"true\"", "New &amp; useful", "<p class=\"post-summary\">", "data-search hidden", "Search this archive"}) {
                testing.expect(t,strings.contains(page,expected),expected)
            }
            testing.expect(t,!strings.contains(page,"/posts/old.html"))
            testing.expect(t,!strings.contains(page,"/script.js"))
        }
        if a.period == "2025" { found_year = true; testing.expect_value(t,len(a.posts),1) }
    }
    testing.expect(t,found_tag && found_month && found_year)
    archive_page := archive_index_page(archives[:], nil)
    for expected in ([]string{"<details class=\"all-tags\">", "href=\"/tags/C~2b~2b.html\"", "href=\"/archive/2026.html\"", "Nov 2026", "Jan 2025"}) {
        testing.expect(t,strings.contains(archive_page,expected),expected)
    }
    home := listing_page(posts,"Notes")
    testing.expect(t,strings.contains(home,"Search all posts"))
    testing.expect(t,!strings.contains(home,"/tags/C~2b~2b.html"))
    text := search_text("<h2>Title</h2><p>inter<strong>op</strong> &amp; café <code>&lt;tag&gt;</code></p><p title=\"x > y\">Next<br>line.</p><!-- hidden --><script>unwanted()</script><style>.hidden {}</style>")
    testing.expect_value(t,text,"Title interop & café <tag> Next line.")
}

@(test)
contents_and_shared_navigation :: proc(t:^testing.T) {
    arena:virtual.Arena
    defer virtual.arena_destroy(&arena)
    context.allocator=virtual.arena_allocator(&arena)
    headings := "<h2 id=\"café\">Café &amp; <em>data</em></h2><p>Body.</p>" +
        "<h3 id=\"repeated\">Repeated</h3><h3 id=\"repeated-2\">Repeated</h3>" +
        "<pre><code>&lt;h2 id=\"fake\"&gt;Not a heading&lt;/h2&gt;</code></pre>" +
        "<h2 id=\"end\">End</h2>"
    contents := table_of_contents(headings)
    for expected in ([]string{"<details", "href=\"#café\"", "Café &amp; data", "href=\"#repeated-2\"", "href=\"#end\""}) {
        testing.expect(t,strings.contains(contents,expected),expected)
    }
    testing.expect(t,!strings.contains(contents,"#fake"))
    testing.expect_value(t,table_of_contents("<h2 id=\"short\">Short</h2>"),"")
    page := apply_template(Post{title="A & B",url="/posts/a.html",content=headings})
    testing.expect(t,strings.contains(page,headings))
    testing.expect(t,strings.contains(page,"href=\"/\" aria-current=\"true\">Notes"))
    testing.expect(t,strings.contains(page,"href=\"#main-content\">Skip to content"))
    page = apply_template(Post{title="About",url="/about.html",content="<p>About.</p>"})
    testing.expect(t,strings.contains(page,"href=\"/about.html\" aria-current=\"page\">About"))
    testing.expect(t,!strings.contains(page,"class=\"post-date\""))
}

@(test)
contents_ignore_inactive_html :: proc(t:^testing.T) {
    arena:virtual.Arena
    defer virtual.arena_destroy(&arena)
    context.allocator=virtual.arena_allocator(&arena)
    inactive := `<!-- <h2 id="comment">Draft</h2><a href="/missing.html">Hidden</a> -->
        <script>const example = '<h2 id="script">Script</h2></scripted>'; </script>
        <style>.example::after { content: '<h2 id="style">Style</h2>'; }</style>
        <template><h2 id="template">Template</h2><template><h2 id="nested">Nested</h2></template>
          <script>const example = '</template><h2 id="nested-script">Hidden</h2>';</script>
        </template>
        <textarea><h2 id="textarea">Example markup</h2></textarea>
        <div title='<h2 id="attribute">Attribute text</h2>'></div>`
    headings := `<H2 data-id="decoy" ID = 'café'>Café</H2>
        <h2 id='a&amp;b'>One<!-- hidden --><template>Invisible</template> visible</h2>
        <h3 id="cpu%20#">CPU</h3><h2 id=end>End</h2>`
    html := concat(inactive,headings)
    contents := table_of_contents(html)
    for expected in ([]string{"href=\"#café\"", "href=\"#a%26b\"", "One visible", "href=\"#cpu%2520%23\"", "href=\"#end\""}) {
        testing.expect(t,strings.contains(contents,expected),expected)
    }
    testing.expect_value(t,len(attributes(contents,"href")),4)
    for absent in ([]string{"comment", "script", "style", "template", "nested", "nested-script", "textarea", "attribute", "decoy"}) {
        testing.expect(t,!html_has_id(html,absent),absent)
    }
    testing.expect_value(t,len(attributes(inactive,"href")),0)
    testing.expect_value(t,table_of_contents(concat(inactive,"<h2 id=one>One</h2><h2 id=two>Two</h2><h2 id=three>Three</h2>")),"")
    for id in ([]string{"café", "a&b", "cpu%20#", "end"}) {
        _, fragment, _ := resolve_link("/posts/fixture.html",fragment_href(id))
        testing.expect_value(t,fragment,id)
        testing.expect(t,html_has_id(html,fragment),id)
    }
}

@(test)
inline_svg_preserves_following_content :: proc(t:^testing.T) {
    arena:virtual.Arena
    defer virtual.arena_destroy(&arena)
    context.allocator=virtual.arena_allocator(&arena)
    svg := `<svg xmlns="http://www.w3.org/2000/svg"><style/><title/><script/>
        <g id="chart"><svg><style/></svg><path id="curve" d="M0 0"/></g>
        <foreignObject><div xmlns="http://www.w3.org/1999/xhtml">
          <script>const example = '<h2 id="example">Not a heading</h2>';</script>
          <p id="caption">Chart caption.</p>
        </div></foreignObject>
        <style><![CDATA[/* <h2 id="css-example">Not a heading</h2> */]]></style>
      </svg>`
    headings := `<h2 id="after">After</h2><h2 id="two">Two</h2><h3 id="three">Three</h3><h2 id="four">Four</h2>`
    html := concat(svg,headings)
    for id in ([]string{"chart", "curve", "caption", "after", "two", "three", "four"}) {
        testing.expect(t,html_has_id(html,id),id)
    }
    for id in ([]string{"example", "css-example"}) { testing.expect(t,!html_has_id(html,id),id) }
    testing.expect(t,strings.contains(search_text(html),"After Two Three Four"))
    testing.expect_value(t,len(attributes(table_of_contents(html),"href")),4)
    // Exercise the article renderer too: author HTML and later Markdown coexist.
    rendered := ssg.render_html(&arena,"<svg><style/></svg>\n\n## After\n\nVisible writing.\n")
    testing.expect(t,strings.contains(rendered,"<svg><style/></svg>"))
    testing.expect(t,html_has_id(rendered,"heading-2-1"))
    testing.expect(t,strings.contains(search_text(rendered),"Visible writing."))
}

@(test)
noscript_links_follow_scripting_mode :: proc(t:^testing.T) {
    arena:virtual.Arena
    defer virtual.arena_destroy(&arena)
    context.allocator=virtual.arena_allocator(&arena)
    html := `<noscript><h2 id="fallback">Fallback only</h2><a href="#fallback">Fallback link</a></noscript>
        <h2 id="one">One</h2><h2 id="two">Two</h2><h2 id="three">Three</h2><h2 id="four">Four</h2>`
    testing.expect(t,!html_has_id(html,"fallback"))
    testing.expect(t,html_has_id(html,"fallback",true))
    testing.expect_value(t,len(attributes(html,"href")),0)
    testing.expect_value(t,len(attributes(html,"href",true)),1)
    contents := table_of_contents(html)
    testing.expect_value(t,len(attributes(contents,"href")),4)
    testing.expect(t,!strings.contains(contents,"#fallback"))
    testing.expect(t,!strings.contains(search_text(html),"Fallback"))
    for id in ([]string{"one", "two", "three", "four"}) {
        testing.expect(t,html_has_id(html,id) && html_has_id(html,id,true),id)
    }
    // An HTML self-closing slash must not stop script contents being raw text.
    script := `<script/>const example = '<h2 id="fake">Hidden</h2>';</script><h2 id="real">Real</h2>`
    testing.expect(t,!html_has_id(script,"fake") && html_has_id(script,"real"))
}

@(test)
topic_membership_and_article_neighbors :: proc(t:^testing.T) {
    arena:virtual.Arena
    defer virtual.arena_destroy(&arena)
    context.allocator=virtual.arena_allocator(&arena)
    posts := []Post{
        {title="Newest & best",url="/posts/new.html",tags=[]string{"llm","evaluation"}},
        {title="Middle",url="/posts/middle.html",tags=[]string{"learning"}},
        {title="Oldest",url="/posts/old.html",tags=[]string{"unclassified"}},
    }
    topics := topic_archives_for(posts)
    testing.expect_value(t,len(topics),2)
    testing.expect_value(t,topics[0].url,"/topics/ai-engineering.html")
    testing.expect_value(t,len(topics[0].posts),1)
    testing.expect_value(t,topics[1].posts[0].title,"Middle")
    newest := post_navigation(posts,0)
    testing.expect(t,strings.contains(newest,"/posts/middle.html"))
    testing.expect(t,!strings.contains(newest,"rel=\"next\""))
    middle := post_navigation(posts,1)
    testing.expect(t,strings.contains(middle,"/posts/new.html") && strings.contains(middle,"/posts/old.html"))
    testing.expect(t,strings.contains(middle,"Newest &amp; best"))
    oldest := post_navigation(posts,2)
    testing.expect(t,!strings.contains(oldest,"rel=\"prev\""))
    only := post_navigation(posts[:1],0)
    testing.expect(t,strings.contains(only,"All notes") && !strings.contains(only,"rel="))
}

@(test)
compact_previews_preserve_article_text :: proc(t:^testing.T) {
    arena:virtual.Arena
    defer virtual.arena_destroy(&arena)
    context.allocator=virtual.arena_allocator(&arena)
    short := "<p><strong>TL;DR:</strong> Native <em>tools</em> &amp; data.</p>"
    testing.expect_value(t,post_summary(short),"Native tools & data.")
    words: [dynamic]string
    for i in 0..<40 { append(&words,fmt.aprintf("word%d",i)) }
    html := fmt.aprintf("<p><strong>TL;DR:</strong> %s</p>",strings.join(words[:]," "))
    preview := post_summary(html)
    testing.expect(t,strings.has_suffix(preview,"word35…"))
    testing.expect(t,!strings.contains(preview,"word36"))
    article := apply_template(Post{title="Full article",content=html})
    testing.expect(t,strings.contains(article,"word39"))
}
@(test)
counter_markup_requires_live_elements :: proc(t:^testing.T) {
    arena:virtual.Arena
    defer virtual.arena_destroy(&arena)
    context.allocator=virtual.arena_allocator(&arena)
    marker := fmt.aprintf(`<p data-visitor-counter='%s'></p>`, COUNTER_RELEASE)
    script := `<SCRIPT type=module SRC = '/visitor-counter.js?v=5'></SCRIPT>`
    testing.expect(t,valid_counter_markup(concat(marker,script),"/index.html",COUNTER_RELEASE))
    testing.expect(t,valid_counter_markup(concat(marker,script),"/posts/test.html",COUNTER_RELEASE))
    for invalid in ([]string{
        `<!-- <script type="module" src="/visitor-counter.js?v=5"></script> -->`,
        `<template><script type="module" src="/visitor-counter.js?v=5"></script></template>`,
        `<noscript><script type="module" src="/visitor-counter.js?v=5"></script></noscript>`,
        `<img src="/visitor-counter.js">`,
        `<script type="text/plain" src="/visitor-counter.js"></script>`,
        `<script type="module" src="/visitor-counter.js.old"></script>`,
        concat(script,script),
    }) { testing.expect(t,!valid_counter_markup(concat(marker,invalid),"/index.html",COUNTER_RELEASE),invalid) }
    testing.expect(t,!valid_counter_markup(fmt.aprintf("<!-- %s -->%s",marker,script),"/index.html",COUNTER_RELEASE))
    testing.expect(t,!valid_counter_markup(concat(marker,script),"/index.html",""))
    disabled := `<p data-visitor-counter=""></p>`
    testing.expect(t,valid_counter_markup(disabled,"/404.html",COUNTER_RELEASE))
    testing.expect(t,valid_counter_markup(concat(disabled,script),"/index.html",""))
    for src in ([]string{
        "https://ai-mindset.github.io/visitor-counter.js?v=5",
        "//ai-mindset.github.io/visitor-counter.js#counter",
        "https://AI-MINDSET.GITHUB.IO:443/scripts/../visitor-counter.js",
        "HTTPS://ai-mindset.github.io/visitor-counter.js?v=5",
        "https://ai-mindset.github.io:0443/visitor-counter.js",
        "//AI-MINDSET.GITHUB.IO:000443/visitor-counter.js?url=https://example.org",
    }) {
        target, _, internal := resolve_link("/posts/test.html",src)
        testing.expect(t,internal && target == "/visitor-counter.js",src)
        absolute := fmt.aprintf(`<script type="module" src="%s"></script>`,src)
        testing.expect(t,valid_counter_markup(concat(marker,absolute),"/posts/test.html",COUNTER_RELEASE),src)
        testing.expect(t,!valid_counter_markup(concat(disabled,absolute),"/404.html",COUNTER_RELEASE),src)
        testing.expect(t,!valid_counter_markup(concat(concat(marker,script),absolute),"/index.html",COUNTER_RELEASE),src)
    }
    for src in ([]string{
        "https://ai-mindset.github.io.example.org/visitor-counter.js",
        "https://ai-mindset.github.io:444/visitor-counter.js",
        "https://ai-mindset.github.io:00444/visitor-counter.js",
        "/visitor-counter.js%3Fv=5",
        "https://ai-mindset.github.io/visitor-counter.js%3fv=5?query=ignored",
        "http://ai-mindset.github.io/visitor-counter.js",
    }) {
        other := fmt.aprintf(`<script type="module" src="%s"></script>`,src)
        testing.expect(t,!valid_counter_markup(concat(marker,other),"/index.html",COUNTER_RELEASE),src)
    }
    for invalid in ([]string{
        script,
        `<script src='/visitor-counter.js'></script>`,
        `<script src=./visitor-counter.js></script>`,
        `<script src="/visitor-counter.js&#63;v=5"></script>`,
    }) { testing.expect(t,!valid_counter_markup(concat(disabled,invalid),"/404.html",COUNTER_RELEASE),invalid) }
}

@(test)
lifetime_snapshot_validation_and_label :: proc(t:^testing.T) {
    arena:virtual.Arena
    defer virtual.arena_destroy(&arena)
    context.allocator=virtual.arena_allocator(&arena)
    testing.expect(t,valid_snapshot(Snapshot{}))
    snapshot := Snapshot{"2026-12-10",42,"2027-01-01T00:00:00Z",COUNTER_RELEASE}
    testing.expect(t,valid_snapshot(snapshot))
    testing.expect_value(t,counter_label(snapshot),"≈42 browsers with interactions since 2026-12-10 (UTC) · updated 2027-01-01T00:00:00Z")
    snapshot.total = 1
    testing.expect(t,strings.has_prefix(counter_label(snapshot),"≈1 browser with interactions"))
    testing.expect(t,strings.contains(counter_label(Snapshot{}),"unavailable"))
    for invalid in ([]Snapshot{
        {"",42,"",COUNTER_RELEASE},
        {"",0,"2027-01-01T00:00:00Z",COUNTER_RELEASE},
        {"2026-12-10",-1,"2027-01-01T00:00:00Z",COUNTER_RELEASE},
        {"2026-02-30",42,"2027-01-01T00:00:00Z",COUNTER_RELEASE},
        {"2027-01-02",42,"2027-01-01T00:00:00Z",COUNTER_RELEASE},
        {"2026-12-10",42,"2027-01-01T25:00:00Z",COUNTER_RELEASE},
        {"2026-12-10",42,"2027-01-01T00:60:00Z",COUNTER_RELEASE},
        {"2026-12-10",42,"2027-01-01T00:00:00",COUNTER_RELEASE},
        {"2026-12-11",88,"2026-12-15T21:48:02Z",""},
        {"2026-12-11",88,"2026-12-15T21:48:02Z","visitor-counter-lifetime-v4"},
        {"",0,"",COUNTER_RELEASE},
    }) { testing.expect(t,!valid_snapshot(invalid)) }
}

Counter_Test_State :: struct {
    release_exists, asset_exists, wrong_release, incomplete_upload: bool,
    total: i64,
    creates, uploads: int,
    release_status, upload_status: int,
}
counter_test_state: Counter_Test_State
github_test_mutex: sync.Mutex

@(test)
lifetime_sync_preserves_count_and_refuses_missing_beacon :: proc(t:^testing.T) {
    sync.mutex_lock(&github_test_mutex)
    defer sync.mutex_unlock(&github_test_mutex)
    arena:virtual.Arena
    defer virtual.arena_destroy(&arena)
    context.allocator=virtual.arena_allocator(&arena)
    previous_api, previous_upload := github_api, github_upload
    defer { github_api=previous_api; github_upload=previous_upload }
    counter_test_state = Counter_Test_State{}
    github_api = proc(method,path:string,payload:string="") -> (string,int) {
        if path == "/releases/tags/visitor-counter-interactive-v5" && method == "GET" {
            if counter_test_state.release_status != 0 { return "",counter_test_state.release_status }
            if counter_test_state.wrong_release { return `{"id":7,"tag_name":"visitor-counter-lifetime-v4"}`,200 }
            if counter_test_state.release_exists { return `{"id":7,"tag_name":"visitor-counter-interactive-v5"}`,200 }
            return "",404
        }
        if path == "/releases" && method == "POST" {
            if !strings.contains(payload, "visitor-counter-interactive-v5") { return "",400 }
            counter_test_state.release_exists = true
            counter_test_state.creates += 1
            return `{"id":7,"tag_name":"visitor-counter-interactive-v5"}`,201
        }
        if path == "/releases/7/assets?per_page=100&page=1" && method == "GET" {
            if !counter_test_state.asset_exists { return "[]",200 }
            if counter_test_state.incomplete_upload {
                return `[{"id":2,"name":"browsers.txt","state":"starter","download_count":0,"created_at":"2026-12-10T12:00:00Z"}]`,200
            }
            assets := []Asset{
                {id=1,name="unrelated.txt",download_count=9999,created_at="2020-01-01T00:00:00Z"},
                {id=2,name=COUNTER_ASSET,state="uploaded",download_count=counter_test_state.total,created_at="2026-12-10T12:00:00Z"},
            }
            encoded,_ := json.marshal(assets)
            return string(encoded),200
        }
        return "",500
    }
    github_upload = proc(release_id:i64) -> (string,int) {
        counter_test_state.uploads += 1
        if release_id != 7 { return "",400 }
        if counter_test_state.upload_status != 0 { return "",counter_test_state.upload_status }
        counter_test_state.asset_exists = true
        return `{"id":2,"name":"browsers.txt","state":"uploaded","download_count":0,"created_at":"2026-12-10T12:00:00Z"}`,201
    }
    now,_ := time.rfc3339_to_time_utc("2026-12-10T12:00:00Z")
    initial, err := counter_sync_snapshot(now)
    testing.expect_value(t,err,"")
    testing.expect_value(t,initial.total,i64(0))
    testing.expect_value(t,initial.release,"visitor-counter-interactive-v5")
    testing.expect_value(t,initial.since,"2026-12-10")
    testing.expect_value(t,counter_test_state.creates,1)
    testing.expect_value(t,counter_test_state.uploads,1)

    counter_test_state.total = 42
    later,_ := time.rfc3339_to_time_utc("2027-01-01T01:00:00Z")
    for _ in 0..<2 {
        snapshot, sync_err := counter_sync_snapshot(later)
        testing.expect_value(t,sync_err,"")
        testing.expect_value(t,snapshot.total,i64(42))
        testing.expect_value(t,snapshot.since,"2026-12-10")
        testing.expect_value(t,snapshot.lastUpdated,"2027-01-01T01:00:00Z")
    }
    testing.expect_value(t,counter_test_state.creates,1)
    testing.expect_value(t,counter_test_state.uploads,1)

    counter_test_state.wrong_release = true
    _, wrong_err := counter_sync_snapshot(later)
    testing.expect(t,strings.contains(wrong_err,"release response"))
    counter_test_state.wrong_release = false
    counter_test_state.incomplete_upload = true
    _, incomplete_err := counter_sync_snapshot(later)
    testing.expect(t,strings.contains(incomplete_err,"upload incomplete"))
    counter_test_state.incomplete_upload = false

    counter_test_state.asset_exists = false
    _, missing_err := counter_sync_snapshot(later)
    testing.expect(t,strings.contains(missing_err,"refusing to reset"))
    testing.expect_value(t,counter_test_state.uploads,1)

    counter_test_state.release_status = 403
    _, denied_err := counter_sync_snapshot(later)
    testing.expect(t,strings.contains(denied_err,"403"))
    testing.expect_value(t,counter_test_state.creates,1)

    counter_test_state = Counter_Test_State{upload_status=503}
    _, upload_err := counter_sync_snapshot(now)
    testing.expect(t,strings.contains(upload_err,"503"))
    testing.expect_value(t,counter_test_state.uploads,1)
    _, retry_err := counter_sync_snapshot(now)
    testing.expect(t,strings.contains(retry_err,"refusing to reset"))
    testing.expect_value(t,counter_test_state.uploads,1)
}
@(test)
paginated_release_metadata :: proc(t:^testing.T) {
    sync.mutex_lock(&github_test_mutex)
    defer sync.mutex_unlock(&github_test_mutex)
    arena:virtual.Arena
    defer virtual.arena_destroy(&arena)
    context.allocator=virtual.arena_allocator(&arena)
    previous:=github_api; defer github_api=previous
    github_api=proc(method,path:string,payload:string="") -> (string,int) {
        if strings.has_suffix(path,"page=1") {
            assets: [100]Asset
            for &asset,i in assets { asset.id=i64(i+1); asset.name=fmt.aprintf("asset-%d",i) }
            encoded,_:=json.marshal(assets); return string(encoded),200
        }
        return `[{"id":101,"name":"2027-01-01.txt","download_count":42}]`,200
    }
    assets:=release_assets(7)
    testing.expect_value(t,len(assets),101)
    testing.expect_value(t,assets[100].download_count,i64(42))
}
