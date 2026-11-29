package main

import "core:fmt"
import "core:os"
import "core:strings"
import "core:strconv"
import "core:encoding/json"
import "core:mem/virtual"
import "core:slice"
import gb "../gingerbill"

Post :: struct { title, date: string, tags: []string, url, content: string }
Document :: struct { title, date, layout: string, tags: []string, draft: bool, body: string }
check :: proc(ok: bool, message: string) { if !ok { fmt.eprintln(message); os.exit(1) } }
read :: proc(path: string) -> string {
    bytes, err := os.read_entire_file(path, context.allocator)
    check(err == nil, fmt.aprintf("%s: %v", path, err))
    return string(bytes)
}
write :: proc(path, text: string) {
    dir, _ := os.split_path(path)
    if dir != "" { err := os.make_directory_all(dir); check(err == nil || err == .Exist, concat("cannot create ", dir)) }
    check(os.write_entire_file(path, (transmute([]byte)text)) == nil, concat("cannot write ", path))
}
scalar :: proc(s: string) -> string {
    v := strings.trim_space(s)
    if len(v) >= 2 && v[0] == '"' && v[len(v)-1] == '"' {
        decoded: string
        check(json.unmarshal((transmute([]byte)v), &decoded) == nil, concat("invalid quoted metadata: ", v))
        return decoded
    }
    if len(v) >= 2 && v[0] == '\'' && v[len(v)-1] == '\'' { return replace(v[1:len(v)-1], "''", "'") }
    return v
}
front_matter :: proc(source, filename: string) -> Document {
    s := replace(source, "\r\n", "\n")
    d := Document{body=s}
    if !strings.has_prefix(s, "---\n") { return d }
    end := strings.index(s[4:], "\n---")
    check(end >= 0, concat(filename, ": unterminated front matter"))
    lines := strings.split_lines(s[4:4+end])
    for i := 0; i < len(lines); i += 1 {
        line := strings.trim_space(lines[i])
        if line == "" || strings.has_prefix(line, "#") { continue }
        colon := strings.index_byte(line, ':')
        check(colon > 0, fmt.aprintf("%s:%d: invalid metadata", filename, i+2))
        key := line[:colon]
        value := strings.trim_space(line[colon+1:])
        // YAML formatters may put a flow list on the line after its key.
        if key == "tags" {
            for value == "" && i+1 < len(lines) {
                i += 1
                value = strings.trim_space(lines[i])
                if strings.has_prefix(value, "#") { value = "" }
            }
        }
        if strings.has_prefix(value, "[") {
            for !strings.has_suffix(strings.trim_space(value), "]") && i+1 < len(lines) { i += 1; value = concat(value, lines[i]) }
            check(strings.has_suffix(strings.trim_space(value), "]"), concat(filename, ": unterminated list"))
        }
        switch key {
        case "title": d.title = scalar(value)
        case "date": d.date = scalar(value)
        case "layout": d.layout = scalar(value)
        case "draft": d.draft = value == "true"
        case "tags":
            check(strings.has_prefix(value, "[") && strings.has_suffix(value, "]"), concat(filename, ": tags must be a flow list"))
            tags: [dynamic]string
            for tag in strings.split(value[1:len(value)-1], ",") { if t := scalar(tag); t != "" { append(&tags, t) } }
            d.tags = tags[:]
        }
    }
    d.body = strings.trim_prefix(s[4+end+4:], "\n")
    return d
}
valid_date :: proc(s: string) -> bool {
    if len(s) != 10 || s[4] != '-' || s[7] != '-' { return false }
    y, yo := strconv.parse_int(s[:4]); m, mo := strconv.parse_int(s[5:7]); d, do_ok := strconv.parse_int(s[8:])
    if !yo || !mo || !do_ok || y < 1 || m < 1 || m > 12 || d < 1 { return false }
    days := [12]int{31,28,31,30,31,30,31,31,30,31,30,31}
    if y%4 == 0 && (y%100 != 0 || y%400 == 0) { days[1] = 29 }
    return d <= days[m-1]
}
format_date :: proc(s: string) -> string {
    check(valid_date(s), concat("invalid post date: ", s))
    months := [12]string{"January","February","March","April","May","June","July","August","September","October","November","December"}
    m, _ := strconv.parse_int(s[5:7]); d, _ := strconv.parse_int(s[8:])
    return fmt.aprintf("%s %d, %s", months[m-1], d, s[:4])
}
apply_template :: proc(p: Post, navigation: string = "") -> string {
    template := site_shell(#load("../../site/post-template.html", string), p.url)
    metadata := strings.builder_make()
    if p.date != "" { fmt.sbprintf(&metadata, "<time class=\"post-date\" datetime=\"%s\">%s</time>", p.date, format_date(p.date)) }
    if len(p.tags) > 0 {
        strings.write_string(&metadata, "<div class=\"post-tags\">")
        for t in p.tags { fmt.sbprintf(&metadata, "<a class=\"post-tag\" href=\"%s\">%s</a>", tag_url(t), escape(t)) }
        strings.write_string(&metadata, "</div>")
    }
    result := replace(template, "POST_TITLE", escape(p.title))
    result = replace(result, "<!-- POST_METADATA -->", strings.to_string(metadata))
    result = replace(result, "<!-- TABLE_OF_CONTENTS -->", table_of_contents(p.content))
    result = replace(result, "<!-- POST_NAVIGATION -->", navigation)
    // Content is inserted last, literally, so text cannot become a template instruction.
    return replace(result, "<!-- POST_CONTENT will be inserted here -->", p.content)
}

copy_tree :: proc(src, dst: string) {
    entries, err := os.read_all_directory_by_path(src, context.allocator)
    check(err == nil, concat("cannot read ", src))
    for entry in entries {
        a := concat(concat(src, "/"), entry.name); b := concat(concat(dst, "/"), entry.name)
        if entry.type == .Directory { copy_tree(a,b) } else { write(b, read(a)) }
    }
}
// Preserve the existing authoring format and URLs at the SSG boundary.
load_source :: proc(source: string, fi: os.File_Info) -> (gb.Archetype, string, bool) {
    name := fi.name
    check(len(name) > 14 && valid_date(name[:10]) && name[10] == '-', concat("invalid filename: ", name))
    d := front_matter(source, name)
    if d.draft { return gb.Archetype{draft = true}, "", true }
    check(d.title != "" && d.layout == "post" && len(d.tags) > 0, concat(name, ": title, layout and tags required"))
    check(d.date == name[:10], concat(name, ": date does not match filename"))
    return gb.Archetype{
        title = d.title, date = d.date, tags = d.tags,
        slug = name[11:len(name)-3],
        url = concat(concat("/posts/", name[11:len(name)-3]), ".html"),
    }, d.body, true
}
article_template :: proc(a: gb.Archetype, html: string) -> string {
    return apply_template(Post{title = a.title, date = a.date, tags = a.tags, url = a.url, content = html})
}
posts_from_articles :: proc(articles: []gb.Article) -> [dynamic]Post {
    posts: [dynamic]Post
    urls := make(map[string]bool)
    for a in articles {
        check(!urls[a.url], concat("duplicate URL: ", a.url))
        urls[a.url] = true
        tags := make([]string, len(a.tags))
        for tag, i in a.tags { tags[i] = strings.clone(tag) }
        append(&posts, Post{strings.clone(a.title), strings.clone(a.date), tags, strings.clone(a.url), strings.clone(a.html)})
    }
    slice.sort_by(posts[:], proc(a,b: Post) -> bool { if a.date != b.date { return a.date > b.date }; return a.title < b.title })
    return posts
}
load_posts :: proc(output: string = "") -> [dynamic]Post {
    if normalizations == nil { init_normalizations() }
    website: gb.Website
    website.perm_allocator = virtual.arena_allocator(&website.perm_arena)
    website.scratch_allocator = virtual.arena_allocator(&website.scratch_arena)
    defer virtual.arena_destroy(&website.perm_arena)
    defer virtual.arena_destroy(&website.scratch_arena)
    website.articles.allocator = website.perm_allocator
    website.site = gb.Site{
        output = output, load_source = load_source, article_template = article_template,
        home_template = home_template, heading_slug = slug,
    }
    check(gb.handle_articles(&website, "content/posts"), "gingerBill SSG: cannot generate articles")
    if output != "" { check(gb.build_home(&website), "gingerBill SSG: cannot generate homepage") }
    return posts_from_articles(website.articles[:])
}

build :: proc() {
    // Stage a complete site before replacing the last successful output.
    _ = os.remove_all("_site.next")
    check(os.make_directory_all("_site.next/posts") == nil, "cannot create output")
    for name in ([]string{"favicon.ico","robots.txt","search.js","sidenotes.js","style.css","theme.js","visitor-counter.js"}) { write(concat("_site.next/", name), read(concat("site/", name))) }
    copy_tree("site/images", "_site.next/images")
    posts := load_posts("_site.next")
    build_listings("_site.next", posts[:])
    for p, i in posts { write(concat("_site.next", p.url), apply_template(p, post_navigation(posts[:], i))) }
    write("_site.next/404.html", site_shell(#load("../../site/404.html", string), "/404.html"))
    index, jerr := json.marshal(posts[:], {}); check(jerr == nil, "cannot encode post index")
    write("_site.next/posts.json", string(index))
    for name in ([]string{"about", "aihub"}) {
        d := front_matter(read(concat(concat("content/pages/", name), ".md")), name)
        lines := strings.split_lines(strings.trim_space(d.body))
        check(len(lines)>0 && strings.has_prefix(lines[0], "# "), concat(name, ": missing page title"))
        title := d.title; if title == "" { title = lines[0][2:] }
        body := strings.trim_space(strings.trim_prefix(strings.trim_space(d.body), lines[0]))
        write(concat(concat("_site.next/", name), ".html"), apply_template(Post{title=title, url=concat(concat("/",name),".html"), content=markdown(body)}))
    }
    snapshot := read_snapshot()
    snapshot_json, _ := json.marshal(snapshot, {})
    write("_site.next/counter/visitors.json", string(snapshot_json))
    window := read("counter/window.json")
    write("_site.next/counter/window.json", window)
    verify("_site.next", posts[:])
    _ = os.remove_all("_site")
    check(os.rename("_site.next", "_site") == nil, "cannot publish build directory")
    fmt.printf("Built %d posts and 2 standalone pages.\n", len(posts))
}
home_template :: proc(website: ^gb.Website) -> string {
    posts := posts_from_articles(website.articles[:])
    return listing_page(posts[:], "Writing")
}
main :: proc() {
    arena: virtual.Arena
    defer virtual.arena_destroy(&arena)
    context.allocator = virtual.arena_allocator(&arena)
    check(len(os.args) >= 2, "Usage: odin run tools/site -- build|audit|verify|serve|check-links|counter-sync")
    switch os.args[1] {
    case "build": build()
    case "audit": audit()
    case "verify": posts := load_posts(); verify("_site", posts[:])
    case "serve": serve()
    case "counter-sync": counter_sync()
    case "check-links": check_links()
    case: check(false, concat("unknown command: ", os.args[1]))
    }
}

concat :: proc(a,b: string) -> string { return strings.concatenate({a,b}) }
replace :: proc(s,a,b: string) -> string { r,_ := strings.replace_all(s,a,b); return r }
