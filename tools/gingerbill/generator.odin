// Derived from gingerBill/gingerBill.org, source@994f56923f9a3a0c86d8db1f0c119706eb1b47f8.
// See UPSTREAM.md for provenance and the blog compatibility changes.
package gingerbill

import "base:runtime"
import "core:fmt"
import "core:strings"
import "core:strconv"
import "core:mem/virtual"
import "core:os"
import cm "commonmark"

// Keep literal punctuation and parse footnotes before laying out margin notes.
CMARK_OPTIONS :: cm.Options{.Unsafe, .Footnotes}

// The blog supplies its metadata parser, templates, URLs and heading slugs.
Site :: struct {
    output: string,
    load_source: proc(source: string, fi: os.File_Info) -> (Archetype, string, bool),
    article_template: proc(archetype: Archetype, html: string) -> string,
    home_template: proc(website: ^Website) -> string,
    heading_slug: proc(text: string) -> string,
}

Website :: struct {
    site: Site,
    perm_arena, scratch_arena: virtual.Arena,
    perm_allocator, scratch_allocator: runtime.Allocator,
    articles: [dynamic]Article,
}

Article :: struct {
    title, url, date: string,
    tags: []string,
    html: string,
}

Archetype :: struct {
    title, date, slug, url: string,
    tags: []string,
    draft: bool,
    year, month, day: int,
}

add_article :: proc(website: ^Website, archetype: Archetype, html: string) {
    allocator := website.perm_allocator
    tags := make([]string, len(archetype.tags), allocator)
    for tag, i in archetype.tags { tags[i] = strings.clone(tag, allocator) }
    append(&website.articles, Article{
        title = strings.clone(archetype.title, allocator),
        url = strings.clone(archetype.url, allocator),
        date = fmt.aprintf("%04d-%02d-%02d", archetype.year, archetype.month, archetype.day, allocator=allocator),
        tags = tags,
        html = strings.clone(html, allocator),
    })
}

@(require_results)
validate_archetype :: proc(a: ^Archetype, allocator: runtime.Allocator) -> bool {
	@(require_results)
	validate_date :: proc(date: string, a: ^Archetype) -> (y, m, d: int, ok: bool) {
		if date == "" {
			fmt.eprintln("Date is empty", a)
			return
		}
		if len(date) != 10 || date[4] != '-' || date[7] != '-' {
			fmt.eprintln("Date not in YYYY-MM-DD format", a)
			return
		}

		year  := date[0:4]
		month := date[5:7]
		day   := date[8:10]

		y = strconv.parse_int(year)  or_return
		m = strconv.parse_int(month) or_return
		d = strconv.parse_int(day)   or_return
		ok = true
		return
	}

	valid_date: bool
	a.year, a.month, a.day, valid_date = validate_date(a.date, a)
	if !valid_date {
		fmt.eprintln("Invalid date", a.date)
		return false
	}

	if a.title == "" {
		fmt.eprintln("Missing title")
		return false
	}

	if a.slug == "" {
		slug := strings.to_lower(a.title, allocator)
		slug, _ = strings.replace_all(slug, " ", "-", allocator)

		a.slug = slug
	}

	if strings.has_suffix(a.slug, ".html") {
		fmt.eprintln("slug cannot end with .html")
		return false
	}

	return true
}

@(require_results)
build_article :: proc(website: ^Website, archetype: Archetype, html: string) -> bool {
    page := website.site.article_template(archetype, html)
    add_article(website, archetype, html)
    if website.site.output == "" { return true }
    path := strings.concatenate({website.site.output, archetype.url}, website.scratch_allocator)
    dir, _ := os.split_path(path)
    if err := os.make_directory_all(dir); err != nil && err != .Exist { return false }
    return os.write_entire_file(path, page) == nil
}

@(require_results)
handle_article :: proc(website: ^Website, fi: os.File_Info) -> bool {
    arena_temp := virtual.arena_temp_begin(&website.scratch_arena)
    defer virtual.arena_temp_end(arena_temp)
    context.allocator = website.scratch_allocator

    data, err := os.read_entire_file(fi.fullpath, website.scratch_allocator)
    if err != nil { return false }
    fmt.println("[building]", fi.name)

    archetype, article, ok := website.site.load_source(string(data), fi)
    if !ok { return false }
    if archetype.draft { return true }
    validate_archetype(&archetype, website.scratch_allocator) or_return

    html := render_html(&website.scratch_arena, article, website.site.heading_slug)
    return build_article(website, archetype, html)
}

@(require_results)
handle_articles :: proc(website: ^Website, path: string) -> bool {
    defer virtual.arena_free_all(&website.scratch_arena)
    files, err := os.read_all_directory_by_path(path, website.scratch_allocator)
    if err != nil { return false }
    for f in files {
        if f.type == .Directory || !strings.has_suffix(f.name, ".md") { continue }
        if !handle_article(website, f) { return false }
    }
    return true
}

@(require_results)
build_home :: proc(website: ^Website) -> bool {
    arena_temp := virtual.arena_temp_begin(&website.scratch_arena)
    defer virtual.arena_temp_end(arena_temp)
    context.allocator = website.scratch_allocator

    page := website.site.home_template(website)
    path := strings.concatenate({website.site.output, "/index.html"}, website.scratch_allocator)
    dir, _ := os.split_path(path)
    if err := os.make_directory_all(dir); err != nil && err != .Exist { return false }
    return os.write_entire_file(path, page) == nil
}
