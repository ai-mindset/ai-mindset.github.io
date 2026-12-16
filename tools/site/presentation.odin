package main

import "core:fmt"
import "core:strings"

site_shell :: proc(template, current: string) -> string {
    header := #load("../../site/header.html", string)
    for item in ([][2]string{{"NOTES", "/"}, {"ARCHIVE", "/archive.html"}, {"ABOUT", "/about.html"}, {"RESOURCES", "/aihub.html"}}) {
        active := ""
        if current == item[1] {
            active = " aria-current=\"page\""
        } else if item[0] == "NOTES" && strings.has_prefix(current, "/posts/") ||
                  item[0] == "ARCHIVE" && (strings.has_prefix(current, "/archive/") || strings.has_prefix(current, "/tags/") || strings.has_prefix(current, "/topics/")) {
            active = " aria-current=\"true\""
        }
        header = replace(header, fmt.aprintf("<!-- NAV_%s -->", item[0]), active)
    }
    footer := #load("../../site/footer.html", string)
    snapshot := read_snapshot()
    release := snapshot.release if current != "/404.html" else ""
    footer = replace(footer, "<!-- COUNTER_RELEASE -->", release)
    footer = replace(footer, "<!-- VISITOR_COUNT -->", escape(counter_label(snapshot)))
    result := replace(template, "<!-- SITE_HEADER -->", header)
    return replace(result, "<!-- SITE_FOOTER -->", footer)
}

counter_label :: proc(snapshot: Snapshot) -> string {
    if snapshot.since == "" { return "Interactive browser estimate unavailable (no snapshot yet)" }
    unit := "browser" if snapshot.total == 1 else "browsers"
    return fmt.aprintf("≈%d %s with interactions since %s (UTC) · updated %s", snapshot.total, unit, snapshot.since, snapshot.lastUpdated)
}

// Escape reserved fragment characters while keeping Unicode headings readable.
fragment_href :: proc(id: string) -> string {
    b := strings.builder_make()
    strings.write_byte(&b, '#')
    hex := "0123456789ABCDEF"
    for c in transmute([]byte)id {
        if html_letter(c) || c >= '0' && c <= '9' || c >= 128 || c == '-' || c == '_' || c == '.' || c == '~' {
            strings.write_byte(&b,c)
        } else {
            strings.write_byte(&b,'%')
            strings.write_byte(&b,hex[c >> 4])
            strings.write_byte(&b,hex[c & 15])
        }
    }
    return strings.to_string(b)
}

// Links use the renderer's existing IDs, including repeated and Unicode headings.
table_of_contents :: proc(html: string) -> string {
    items := strings.builder_make()
    scanner := HTML_Scanner{source=html}
    defer delete(scanner.elements)
    heading: HTML_Token
    id := ""
    count := 0
    for {
        token, ok := html_next(&scanner)
        if !ok { break }
        if token.namespace != .HTML || token.name != "h2" && token.name != "h3" { continue }
        if !token.closing {
            heading = token
            id, _ = html_attribute(token, "id")
        } else if id != "" && token.name == heading.name {
            nested := ""
            if heading.name == "h3" { nested = " class=\"contents-subheading\"" }
            fmt.sbprintf(&items, "<li%s><a href=\"%s\">%s</a></li>", nested, escape(fragment_href(id)), escape(search_text(html[heading.end:token.start])))
            count += 1
            id = ""
        }
    }
    if count < 4 { return "" }
    return fmt.aprintf("<details class=\"contents\"><summary>Contents</summary><nav aria-label=\"On this page\"><ol>%s</ol></nav></details>", strings.to_string(items))
}

post_navigation :: proc(posts: []Post, index: int) -> string {
    b := strings.builder_make()
    strings.write_string(&b, "<nav class=\"post-navigation\" aria-label=\"More notes\"><a href=\"/\">← All notes</a><div class=\"post-neighbors\">")
    if index+1 < len(posts) {
        p := posts[index+1]
        fmt.sbprintf(&b, "<a href=\"%s\" rel=\"prev\"><span>Older</span>%s</a>", escape(p.url), escape(p.title))
    }
    if index > 0 {
        p := posts[index-1]
        fmt.sbprintf(&b, "<a href=\"%s\" rel=\"next\"><span>Newer</span>%s</a>", escape(p.url), escape(p.title))
    }
    strings.write_string(&b, "</div></nav>")
    return strings.to_string(b)
}

post_summary :: proc(html: string) -> string {
    start := strings.index(html, "<p><strong>TL;DR:</strong>")
    if start < 0 { return "" }
    rest := html[start+len("<p><strong>TL;DR:</strong>"):]
    end := strings.index(rest, "</p>")
    if end < 0 { return "" }
    text := search_text(rest[:end])
    // Bound previews by whole words; the article keeps its complete summary.
    words := strings.fields(text)
    if len(words) <= 36 { return text }
    return concat(strings.trim_right(strings.join(words[:36], " "), ",;:"), "…")
}
