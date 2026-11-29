package main

import "core:encoding/entity"
import "core:encoding/json"
import "core:fmt"
import "core:slice"
import "core:strconv"
import "core:strings"

Archive :: struct {
    url, title, tag, period: string,
    posts: [dynamic]Post,
}

// Escape bytes into filename-safe ASCII without merging distinct tags such as C++ and C#.
tag_url :: proc(tag: string) -> string {
    b := strings.builder_make()
    strings.write_string(&b, "/tags/")
    hex := "0123456789abcdef"
    for c in transmute([]byte)tag {
        if c >= 'a' && c <= 'z' || c >= 'A' && c <= 'Z' || c >= '0' && c <= '9' || c == '-' || c == '_' {
            strings.write_byte(&b, c)
        } else {
            strings.write_byte(&b, '~')
            strings.write_byte(&b, hex[c >> 4])
            strings.write_byte(&b, hex[c & 15])
        }
    }
    strings.write_string(&b, ".html")
    return strings.to_string(b)
}

month_name :: proc(period: string) -> string {
    months := [12]string{"January","February","March","April","May","June","July","August","September","October","November","December"}
    m, _ := strconv.parse_int(period[5:7])
    return months[m-1]
}

archives_for :: proc(posts: []Post) -> [dynamic]Archive {
    archives: [dynamic]Archive
    positions := make(map[string]int)
    for p in posts {
        candidates: [dynamic]Archive
        for tag in p.tags {
            append(&candidates, Archive{url=tag_url(tag), title=concat("Posts tagged ", tag), tag=tag})
        }
        for period in ([]string{p.date[:4], p.date[:7]}) {
            title := period
            if len(period) == 7 { title = fmt.aprintf("%s %s", month_name(period), period[:4]) }
            append(&candidates, Archive{url=fmt.aprintf("/archive/%s.html", period), title=title, period=period})
        }
        seen := make(map[string]bool)
        for candidate in candidates {
            if seen[candidate.url] { continue }
            seen[candidate.url] = true
            position, found := positions[candidate.url]
            if !found {
                position = len(archives)
                positions[candidate.url] = position
                append(&archives, candidate)
            }
            append(&archives[position].posts, p)
        }
    }
    slice.sort_by(archives[:], proc(a,b: Archive) -> bool {
        if (a.period == "") != (b.period == "") { return a.period == "" }
        if a.period == "" { return a.tag < b.tag }
        if a.period[:4] != b.period[:4] { return a.period[:4] > b.period[:4] }
        if len(a.period) != len(b.period) { return len(a.period) < len(b.period) }
        return a.period < b.period
    })
    return archives
}

listing_page :: proc(posts: []Post, title: string, current: string = "/") -> string {
    cards := strings.builder_make()
    for p in posts {
        fmt.sbprintf(&cards, "<article class=\"post-item\" data-post-url=\"%s\"><h2 class=\"post-title\"><a href=\"%s\">%s</a></h2><time class=\"post-date\" datetime=\"%s\">%s</time>", escape(p.url), escape(p.url), escape(p.title), p.date, format_date(p.date))
        if summary := post_summary(p.content); summary != "" { fmt.sbprintf(&cards, "<p class=\"post-summary\">%s</p>", escape(summary)) }
        strings.write_string(&cards, "</article>\n")
    }
    page := site_shell(#load("../../site/index.html", string), current)
    page = replace(page, "<!-- PAGE_TITLE -->", escape(title))
    page = replace(page, "<!-- LIST_TITLE -->", escape(title))
    label, description, navigation := "Search all posts", "Notes on AI engineering, data, tools, and ways of working.", ""
    if current != "/" {
        label = "Search this archive"
        description = fmt.aprintf("%d posts.", len(posts))
        navigation = "<p class=\"breadcrumb\"><a href=\"/archive.html\">← Archive</a> · <a href=\"/\">All writing</a></p>"
    }
    page = replace(page, "<!-- LIST_DESCRIPTION -->", description)
    page = replace(page, "<!-- LIST_CONTEXT -->", navigation)
    page = replace(page, "<!-- SEARCH_LABEL -->", label)
    return replace(page, "<!-- INITIAL_POSTS -->", strings.to_string(cards))
}

Topic :: struct { slug, title: string, tags: []string }
curated_topics :: proc() -> []Topic {
    @(static, rodata) topics := []Topic{
        {"ai-engineering", "AI engineering", []string{"ai-engineering", "llm", "rag", "prompt-engineering", "agents", "evaluation"}},
        {"machine-learning", "Machine learning", []string{"machine-learning", "neural-network", "interpretability", "mlops"}},
        {"data-science", "Data science", []string{"data-science", "data-processing", "statistics", "data-modeling"}},
        {"tools-and-languages", "Tools and languages", []string{"toolchain", "odin", "rust", "go", "deno", "typescript", "python"}},
        {"software-design", "Software design", []string{"design-principles", "code-quality", "testing", "minimal", "software-minimalism", "best-practices"}},
        {"work-and-learning", "Work and learning", []string{"company-culture", "remote-work", "productivity", "learning", "career", "onboarding", "decision-making"}},
    }
    return topics
}

topic_archives_for :: proc(posts: []Post) -> [dynamic]Archive {
    topics: [dynamic]Archive
    for topic in curated_topics() {
        a := Archive{url=fmt.aprintf("/topics/%s.html",topic.slug), title=topic.title}
        for p in posts {
            selected := false
            for tag in p.tags { for wanted in topic.tags { if tag == wanted { selected = true; break } } }
            if selected { append(&a.posts,p) }
        }
        if len(a.posts)>0 { append(&topics,a) }
    }
    return topics
}

archive_index_page :: proc(archives, topics: []Archive) -> string {
    tags, dates, topic_links := strings.builder_make(), strings.builder_make(), strings.builder_make()
    tag_count := 0
    year_open := false
    for a in archives {
        if a.period == "" {
            fmt.sbprintf(&tags,"<li><a href=\"%s\">%s <span class=\"count\">(%d)</span></a></li>\n", a.url, escape(a.tag), len(a.posts))
            tag_count += 1
        } else if len(a.period) == 4 {
            if year_open { strings.write_string(&dates,"</ul></li>\n") }
            fmt.sbprintf(&dates,"<li><a class=\"archive-year\" href=\"%s\">%s <span class=\"count\">(%d)</span></a><ul class=\"archive-months\">", a.url, a.period, len(a.posts))
            year_open = true
        } else {
            fmt.sbprintf(&dates,"<li><a href=\"%s\">%s %s <span class=\"count\">(%d)</span></a></li>", a.url, month_name(a.period)[:3], a.period[:4], len(a.posts))
        }
    }
    if year_open { strings.write_string(&dates,"</ul></li>") }
    for a in topics { fmt.sbprintf(&topic_links,"<li><a href=\"%s\">%s <span class=\"count\">(%d)</span></a></li>\n",a.url,escape(a.title),len(a.posts)) }
    page := site_shell(#load("../../site/archive.html",string),"/archive.html")
    page = replace(page,"<!-- TAG_COUNT -->",fmt.aprintf("%d",tag_count))
    page = replace(page,"<!-- TOPIC_LINKS -->",strings.to_string(topic_links))
    page = replace(page,"<!-- DATE_LINKS -->",strings.to_string(dates))
    return replace(page,"<!-- TAG_LINKS -->",strings.to_string(tags))
}

// Extract visible article text once at build time. Decode entities after removing
// markup so escaped code such as &lt;tag&gt; stays searchable. Inline tags do not
// split words, while block boundaries become whitespace.
search_text :: proc(html: string) -> string {
    b := strings.builder_make()
    scanner := HTML_Scanner{source=html}
    defer delete(scanner.elements)
    for {
        token, ok := html_next(&scanner)
        if !ok { break }
        if token.name == "" { strings.write_string(&b,token.text); continue }
        switch token.name {
        case "p", "div", "h1", "h2", "h3", "h4", "h5", "h6", "li", "pre", "br", "tr", "td", "th", "section", "blockquote": strings.write_byte(&b, ' ')
        }
    }
    decoded, _, _ := entity.unescape_html(strings.to_string(b))
    return strings.join(strings.fields(decoded), " ")
}

build_listings :: proc(root: string, posts: []Post) {
    archives := archives_for(posts)
    topics := topic_archives_for(posts)
    write(concat(root,"/archive.html"),archive_index_page(archives[:],topics[:]))
    for a in archives { write(concat(root, a.url), listing_page(a.posts[:], a.title, a.url)) }
    for a in topics { write(concat(root, a.url), listing_page(a.posts[:], a.title, a.url)) }
    // Keep posts.json for compatibility; search needs only URL and plain text.
    index := make(map[string]string)
    for p in posts { index[p.url] = fmt.aprintf("%s %s %s", p.title, strings.join(p.tags, " "), search_text(p.content)) }
    encoded, err := json.marshal(index, {})
    check(err == nil, "cannot encode search index")
    write(concat(root, "/search-index.json"), string(encoded))
}
