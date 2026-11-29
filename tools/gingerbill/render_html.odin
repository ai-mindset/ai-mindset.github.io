// Derived from gingerBill/gingerBill.org, source@994f56923f9a3a0c86d8db1f0c119706eb1b47f8.
// See UPSTREAM.md for provenance and the blog compatibility changes.
package gingerbill

import "core:fmt"
import "core:strings"
import "core:mem/virtual"
import "core:encoding/entity"
import "core:unicode"

import cm "commonmark"

Render_State :: struct {
	w:       ^strings.Builder,
	plain:   ^cm.Node,

    heading_count: int,
    heading_slug: proc(text: string) -> string,
    heading_counts: map[string]int,
    notes: ^Margin_Notes,
}

escape_html_bytes :: proc(state: ^Render_State, data: []byte) {
	escape_html_string(state, string(data))
}

escape_html_string :: proc(state: ^Render_State, data: string) {
	res, _ := entity.escape_html(data)
	strings.write_string(state.w, res)
}

escape_html :: proc{
	escape_html_bytes,
	escape_html_string,
}

escape_href :: proc(state: ^Render_State, link: string) {
	@(static, rodata)
	href_safe := [?]byte{
		0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
		0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 1, 1, 1, 0, 0, 1, 1, 1, 1, 1, 1, 1, 1,
		1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 1, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1,
		1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 1,
		0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1,
		1, 1, 1, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
		0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
		0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
		0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
		0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
		0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
	}

	x := transmute([]byte)link

	for c in x {
		if href_safe[c] != 0 {
			strings.write_byte(state.w, c)
			continue
		}

		switch c {
		case '&':
			strings.write_string(state.w, "&amp;")
		case '\'':
			strings.write_string(state.w, "&#39;")

		case:
			hex_chars := "0123456789ABCDEF"
			hex: [3]byte
			hex[0] = '%'
			hex[1] = hex_chars[(c>>4) & 0xf]
			hex[2] = hex_chars[c & 0xf]
			strings.write_bytes(state.w, hex[:])
		}
	}
}


render_html_node :: proc(state: ^Render_State, node: ^cm.Node, ev_type: cm.Event_Type) -> bool {
	cr :: proc(state: ^Render_State) {
		if len(state.w.buf) > 0 && state.w.buf[len(state.w.buf)-1] != '\n' {
			strings.write_byte(state.w, '\n')
		}
	}

	assert(node != nil)

	entering := ev_type == .Enter

	if state.plain == node {
		state.plain = nil
	}

	if state.plain != nil {
		#partial switch cm.node_get_type(node) {
		case .Text, .Code, .HTML_Inline:
			escape_html(state, string(cm.node_get_literal(node)))
		case .Line_Break, .Soft_Break:
			strings.write_byte(state.w, ' ')
		}
		return true
	}

	switch cm.node_get_type(node) {
	case .None:
		// ignore

	case .Document: // .First_Block
		// ignore

	case .Block_Quote:
		if entering {
			cr(state)
			strings.write_string(state.w, "<blockquote>")
		} else {
			cr(state)
			strings.write_string(state.w, "</blockquote>\n")
		}
	case .List:
		list_type := cm.List_Type(cm.node_get_list_type(node))
		start := cm.node_get_list_start(node)

		if entering {
			cr(state)
			if list_type == .Bullet {
				strings.write_string(state.w, "<ul>\n")
			} else if start == 1 {
				strings.write_string(state.w, "<ol>\n")
			} else {
				strings.write_string(state.w, "<ol start=\"")
				strings.write_int(state.w, int(start))
				strings.write_string(state.w, "\">\n")
			}
		} else {
			if list_type == .Bullet {
				strings.write_string(state.w, "</ul>\n")
			} else {
				strings.write_string(state.w, "</ol>\n")
			}
		}

	case .Item:
		if string(cm.node_get_type_string(node)) == "tasklist" {
			if entering { render_extension(state, node) }
			return false
		}
		if entering {
			cr(state)
			strings.write_string(state.w, "<li>")
		} else {
			strings.write_string(state.w, "</li>\n")
		}


	case .Heading:
		start_heading: [3]byte = "<h0"
		end_heading:   [4]byte = "</h0"

		if entering {
			cr(state)
			level := int(cm.node_get_heading_level(node))
			start_heading[2] = byte('0' + level)
			strings.write_bytes(state.w, start_heading[:])

			if state.heading_slug != nil {
                id := state.heading_slug(heading_text(node))
                state.heading_counts[id] += 1
                if n := state.heading_counts[id]; n > 1 { id = fmt.aprintf("%s-%d", id, n) }
                strings.write_string(state.w, " id=\"")
                escape_html(state, id)
                strings.write_byte(state.w, '"')
            } else { switch level {
            case 1..=3:
				state.heading_count += 1
				strings.write_string(state.w, " id=\"heading-")
				strings.write_int(state.w, level)
				strings.write_string(state.w, "-")
				strings.write_int(state.w, state.heading_count)
				strings.write_string(state.w, "\"")
			}

			}
            strings.write_byte(state.w, '>')
		} else {
			end_heading[3] = byte(int('0' + cm.node_get_heading_level(node)))
			strings.write_bytes(state.w, end_heading[:])
			strings.write_string(state.w, ">\n")
		}

	case .Code_Block:
		cr(state)

		if cm.node_get_fence_info(node) == nil || cm.node_get_fence_info(node) == "" {
			strings.write_string(state.w, "<pre><code>")
		} else {
			first_tag := 0
			info := string(cm.node_get_fence_info(node))
			for first_tag < len(info) && !unicode.is_space(rune(info[first_tag])) {
				first_tag += 1
			}

			strings.write_string(state.w, "<pre><code class=\"")
			if !strings.has_prefix(info, "language-") {
				strings.write_string(state.w, "language-")
			}
			escape_html(state, info[:first_tag])
			strings.write_string(state.w, "\">")
		}

		escape_html(state, string(cm.node_get_literal(node)))
		strings.write_string(state.w, "</code></pre>\n")

	case .HTML_Block:
		cr(state)
		strings.write_string(state.w, string(cm.node_get_literal(node)))
		cr(state)


	case .Custom_Block:
		block := entering ? cm.node_get_on_enter(node) : cm.node_get_on_exit(node)

		cr(state)
		if block != nil {
			strings.write_string(state.w, string(block))
		}
		cr(state)

	case .Thematic_Break: // .Last_Block
		cr(state)
		strings.write_string(state.w, "<hr />\n")

	case .Paragraph:
		parent := cm.node_parent(node)
		grandparent := cm.node_parent(parent)

		tight := false
		if grandparent != nil && cm.node_get_type(grandparent) == .List {
			tight = cm.node_get_list_tight(grandparent) != 0
		}

		if !tight {
			if entering {
				cr(state)
				strings.write_string(state.w, "<p>")
			} else {
				strings.write_string(state.w, "</p>\n")
			}
		}

	case .Text: // .First_Inline
		escape_html(state, string(cm.node_get_literal(node)))

	case .Line_Break:
		strings.write_string(state.w, "<br />")

	case .Soft_Break:
		strings.write_string(state.w, "\n")

	case .Code:
		strings.write_string(state.w, "<code>")
		escape_html(state, string(cm.node_get_literal(node)))
		strings.write_string(state.w, "</code>")

	case .HTML_Inline:
		strings.write_string(state.w, string(cm.node_get_literal(node)))

	case .Custom_Inline:
		block := entering ? cm.node_get_on_enter(node) : cm.node_get_on_exit(node)
		if block != nil {
			strings.write_string(state.w, string(block))
		}

	case .Strong:
		if entering {
			strings.write_string(state.w, "<strong>")
		} else {
			strings.write_string(state.w, "</strong>")
		}

	case .Emph:
		if entering {
			strings.write_string(state.w, "<em>")
		} else {
			strings.write_string(state.w, "</em>")
		}

	case .Link:
		if entering {
			strings.write_string(state.w, "<a href=\"")
			if cm.node_get_url(node) != nil {
				escape_href(state, string(cm.node_get_url(node)))
			}
			if cm.node_get_title(node) != nil {
				strings.write_string(state.w, "\" title=\"")
				escape_html(state, string(cm.node_get_title(node)))
			}

			if cm.node_first_child(node) != nil && cm.node_get_type(cm.node_first_child(node)) == .Text {
				text := string(cm.node_get_literal(cm.node_first_child(node)))
				if text == string(cm.node_get_url(node)) {
					strings.write_string(state.w, "\" class=\"direct")
				}
			}

			strings.write_string(state.w, "\">")
		} else {
			strings.write_string(state.w, "</a>")
		}

	case .Image: // .Last_Inline
		if entering {
			strings.write_string(state.w, "<img src=\"")
			if cm.node_get_url(node) != nil {
				escape_href(state, string(cm.node_get_url(node)))
			}
			strings.write_string(state.w, "\" alt=\"")
			state.plain = node
		} else {
			if cm.node_get_title(node) != nil {
				strings.write_string(state.w, "\" title=\"")
				escape_html(state, string(cm.node_get_title(node)))
			}

			strings.write_string(state.w, "\" />")
		}

    case .Footnote_Definition:
        // Its complete body is displayed beside the referring paragraph.
        if state.notes == nil && entering { render_extension(state, node) }
        return false
    case .Footnote_Reference:
        if entering {
            if state.notes != nil { strings.write_string(state.w, state.notes.rendered[node]) }
            else { render_extension(state, node) }
        }
        return false
    case:
        if entering { render_extension(state, node) }
        return false

	}
	return true
}


render_html :: proc(arena: ^virtual.Arena, article: string, heading_slug: proc(text: string) -> string = nil) -> string {
	options := CMARK_OPTIONS

	root := cm.parse_document(raw_data(article), len(article), options)
	defer cm.node_free(root)

	context.allocator = virtual.arena_allocator(arena)

	buf := strings.builder_make()

    notes := prepare_margin_notes(root)
	state := Render_State{w = &buf, heading_slug = heading_slug, heading_counts = make(map[string]int), notes = &notes}

	iter := cm.iter_new(root)
	defer cm.iter_free(iter)

	for {
		ev_type := cm.iter_next(iter)
		if ev_type == .Done {
			break
		}

		curr := cm.iter_get_node(iter)
        if !render_html_node(&state, curr, ev_type) && ev_type == .Enter {
            cm.iter_reset(iter, curr, .Exit)
        }
	}

    html := strings.to_string(buf)
    // Native rendering of each footnote definition yields its own wrapper.
    // Merge those wrappers so list numbering and the accessible label are shared.
    html, _ = strings.replace_all(html, "</ol>\n</section>\n<section class=\"footnotes\" data-footnotes>\n<ol>\n", "")
    for pair in ([][2]string{{"id=\"fnref-", "id=\"footnote-ref-"}, {"href=\"#fnref-", "href=\"#footnote-ref-"}, {"id=\"fn-", "id=\"footnote-"}, {"href=\"#fn-", "href=\"#footnote-"}}) {
        html, _ = strings.replace_all(html, pair[0], pair[1])
    }
    html, _ = strings.replace_all(html, "<section class=\"footnotes\" data-footnotes>", "<section class=\"footnotes\" role=\"doc-endnotes\" data-footnotes><h2 id=\"footnote-label\" class=\"sr-only\">Footnotes</h2>")
    return html
}

heading_text :: proc(node: ^cm.Node) -> string {
    b := strings.builder_make()
    append_text :: proc(n: ^cm.Node, b: ^strings.Builder) {
        #partial switch cm.node_get_type(n) {
        case .Text, .Code: strings.write_string(b, string(cm.node_get_literal(n)))
        case .Soft_Break, .Line_Break: strings.write_byte(b, ' ')
        }
        for child := cm.node_first_child(n); child != nil; child = cm.node_next(child) { append_text(child, b) }
    }
    append_text(node, &b)
    return strings.to_string(b)
}

render_extension :: proc(state: ^Render_State, node: ^cm.Node) {
    name := string(cm.node_get_type_string(node))
    kind := cm.node_get_type(node)
    assert(kind == .Footnote_Definition || kind == .Footnote_Reference ||
           name == "table" || name == "strikethrough" || name == "tasklist", "unhandled Markdown node")
    html := cm.render_html(node, CMARK_OPTIONS, nil)
    defer cm.free_string(string(html))
    rendered := string(html)
    if state.notes != nil {
        for ref in state.notes.references {
            rendered, _ = strings.replace_all(rendered, ref.native, state.notes.rendered[ref.node])
        }
    }
    strings.write_string(state.w, rendered)
}
