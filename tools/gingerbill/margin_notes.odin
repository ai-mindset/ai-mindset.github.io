// Margin-note markup and paragraph grouping derived from gingerBill's article
// preprocessor. Resolve notes from the parsed tree to preserve multiline notes,
// repeated references, and literal footnote syntax in code. See UPSTREAM.md.
package gingerbill

import "core:fmt"
import "core:strconv"
import "core:strings"
import cm "commonmark"

Margin_Group :: struct { members: [dynamic]int }
Margin_Reference :: struct {
    node: ^cm.Node,
    native, reference_id, note_id: string,
    number: int,
    group: ^Margin_Group,
}
Margin_Notes :: struct {
    rendered: map[^cm.Node]string,
    references: [dynamic]Margin_Reference,
}

note_attribute :: proc(html, name: string) -> string {
    prefix := strings.concatenate({name, "=\""})
    start := strings.index(html, prefix)
    assert(start >= 0, "missing native footnote attribute")
    rest := html[start+len(prefix):]
    end := strings.index_byte(rest, '"')
    assert(end >= 0, "invalid native footnote attribute")
    return rest[:end]
}

// Upstream places a span inside the referring paragraph. Represent note block
// elements as styled spans so paragraphs, lists, and code stay valid there.
inline_note_blocks :: proc(html: string) -> string {
    b := strings.builder_make()
    for i := 0; i < len(html); /**/ {
        if html[i] != '<' { strings.write_byte(&b, html[i]); i += 1; continue }
        end := strings.index_byte(html[i:], '>')
        assert(end >= 0, "invalid rendered note HTML")
        tag := html[i+1:i+end]
        closing := strings.has_prefix(tag, "/")
        name := strings.trim_prefix(tag, "/")
        if space := strings.index_any(name, " \t\n/"); space >= 0 { name = name[:space] }
        switch name {
        case "p", "pre", "ul", "ol", "li", "blockquote", "div", "section",
             "h1", "h2", "h3", "h4", "h5", "h6", "table", "thead", "tbody", "tr", "th", "td":
            if closing { strings.write_string(&b, "</span>") } else {
                fmt.sbprintf(&b, "<span class=\"sidenote-%s\"", name)
                if name == "ul" || name == "ol" { strings.write_string(&b, " role=\"list\"") }
                if name == "li" { strings.write_string(&b, " role=\"listitem\"") }
                strings.write_byte(&b, '>')
            }
        case "hr": strings.write_string(&b, "<span class=\"sidenote-rule\"></span>")
        case: strings.write_string(&b, html[i:i+end+1])
        }
        i += end+1
    }
    return strings.to_string(b)
}

render_note_body :: proc(definition: ^cm.Node) -> string {
    b := strings.builder_make()
    state := Render_State{w = &b}
    iter := cm.iter_new(definition)
    defer cm.iter_free(iter)
    for {
        event := cm.iter_next(iter)
        if event == .Done { break }
        node := cm.iter_get_node(iter)
        if node == definition { continue }
        if !render_html_node(&state, node, event) && event == .Enter { cm.iter_reset(iter, node, .Exit) }
    }
    return inline_note_blocks(strings.to_string(b))
}

prepare_margin_notes :: proc(root: ^cm.Node) -> Margin_Notes {
    notes := Margin_Notes{rendered = make(map[^cm.Node]string)}
    definitions: [dynamic]string
    groups := make(map[^cm.Node]^Margin_Group)
    seen := make(map[int]bool)
    iter := cm.iter_new(root)
    defer cm.iter_free(iter)
    for {
        event := cm.iter_next(iter)
        if event == .Done { break }
        if event != .Enter { continue }
        node := cm.iter_get_node(iter)
        #partial switch cm.node_get_type(node) {
        case .Footnote_Definition:
            append(&definitions, render_note_body(node))
            cm.iter_reset(iter, node, .Exit)
        case .Footnote_Reference:
            number, ok := strconv.parse_int(string(cm.node_get_literal(node)))
            assert(ok && number > 0, "invalid parsed note number")
            native_ptr := cm.render_html(node, CMARK_OPTIONS, nil)
            native := strings.clone(string(native_ptr))
            cm.free_string(string(native_ptr))
            native_id := note_attribute(native, "id")
            reference_id := strings.concatenate({"footnote-ref-", strings.trim_prefix(native_id, "fnref-")})
            note_id := strings.concatenate({"footnote-", strings.trim_prefix(note_attribute(native, "href"), "#fn-")})
            if seen[number] { note_id = strings.concatenate({"sidenote-", strings.trim_prefix(native_id, "fnref-")}) }
            seen[number] = true
            block := cm.node_parent(node)
            for block != nil {
                kind := cm.node_get_type(block)
                if kind == .Paragraph || kind == .Heading || string(cm.node_get_type_string(block)) == "table_cell" { break }
                block = cm.node_parent(block)
            }
            if groups[block] == nil { groups[block] = new(Margin_Group) }
            group := groups[block]
            append(&group.members, len(notes.references))
            append(&notes.references, Margin_Reference{node, native, reference_id, note_id, number, group})
        }
    }
    for ref, index in notes.references {
        b := strings.builder_make()
        fmt.sbprintf(&b, "&#8288;<a class=\"sidenote-number\" id=\"%s\" href=\"#%s\" role=\"doc-noteref\" aria-label=\"Read note %d\"><sup>%d</sup></a>", ref.reference_id, ref.note_id, ref.number, ref.number)
        if ref.group.members[0] == index {
            strings.write_string(&b, "<span class=\"sidenote\" role=\"note\" tabindex=\"-1\">")
            if index == 0 { strings.write_string(&b, "<span id=\"footnote-label\" class=\"sr-only\">Notes</span>") }
            included := make(map[int]bool)
            for member in ref.group.members {
                note := notes.references[member]
                if included[note.number] { continue }
                included[note.number] = true
                assert(note.number <= len(definitions), "missing parsed note definition")
                fmt.sbprintf(&b, "<span class=\"sidenote-entry\" id=\"%s\"><span class=\"sidenote-mark\">%d</span> %s", note.note_id, note.number, definitions[note.number-1])
                for backlink in ref.group.members {
                    other := notes.references[backlink]
                    if other.number != note.number { continue }
                    if backlink != member { fmt.sbprintf(&b, "<span id=\"%s\"></span>", other.note_id) }
                    fmt.sbprintf(&b, " <a class=\"sidenote-backref\" href=\"#%s\" aria-label=\"Back to reference %d\">↩</a>", other.reference_id, other.number)
                }
                strings.write_string(&b, "</span>")
            }
            strings.write_string(&b, "</span>")
        }
        notes.rendered[ref.node] = strings.to_string(b)
    }
    return notes
}
