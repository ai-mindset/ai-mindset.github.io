// Public cmark-gfm API for Markdown parsing and rendering.
// Opaque nodes avoid coupling the generator to private C structure layouts.
package commonmark

import "core:c"
import libc "core:c/libc"
import "core:sync"

Node :: struct {}
Parser :: struct {}
Iter :: struct {}
Options :: bit_set[Option; c.int]
Option :: enum c.int { Smart = 10, Footnotes = 13, Unsafe = 17 }
Event_Type :: enum c.int { None, Done, Enter, Exit }
List_Type :: enum c.int { None, Bullet, Ordered }
Node_Type :: enum c.int {
    None = 0,
    Document = 0x8001, Block_Quote, List, Item, Code_Block, HTML_Block,
    Custom_Block, Paragraph, Heading, Thematic_Break, Footnote_Definition,
    Text = 0xc001, Soft_Break, Line_Break, Code, HTML_Inline, Custom_Inline,
    Emph, Strong, Link, Image, Footnote_Reference,
}

foreign import lib "system:cmark-gfm"
foreign import extensions "system:cmark-gfm-extensions"
@(default_calling_convention="c", link_prefix="cmark_")
foreign lib {
    parser_new :: proc(options: Options) -> ^Parser ---
    parser_feed :: proc(p: ^Parser, text: rawptr, size: c.size_t) ---
    parser_finish :: proc(p: ^Parser) -> ^Node ---
    parser_free :: proc(p: ^Parser) ---
    parser_attach_syntax_extension :: proc(p: ^Parser, extension: rawptr) -> c.int ---
    find_syntax_extension :: proc(name: cstring) -> rawptr ---
    node_free :: proc(p: ^Node) ---
    node_parent :: proc(p: ^Node) -> ^Node ---
    node_first_child :: proc(p: ^Node) -> ^Node ---
    node_next :: proc(p: ^Node) -> ^Node ---
    node_get_type :: proc(p: ^Node) -> Node_Type ---
    node_get_type_string :: proc(p: ^Node) -> cstring ---
    node_get_literal :: proc(p: ^Node) -> cstring ---
    node_get_heading_level :: proc(p: ^Node) -> c.int ---
    node_get_list_type :: proc(p: ^Node) -> List_Type ---
    node_get_list_start :: proc(p: ^Node) -> c.int ---
    node_get_list_tight :: proc(p: ^Node) -> c.int ---
    node_get_fence_info :: proc(p: ^Node) -> cstring ---
    node_get_on_enter :: proc(p: ^Node) -> cstring ---
    node_get_on_exit :: proc(p: ^Node) -> cstring ---
    node_get_url :: proc(p: ^Node) -> cstring ---
    node_get_title :: proc(p: ^Node) -> cstring ---
    iter_new :: proc(p: ^Node) -> ^Iter ---
    iter_free :: proc(p: ^Iter) ---
    iter_next :: proc(p: ^Iter) -> Event_Type ---
    iter_get_node :: proc(p: ^Iter) -> ^Node ---
    iter_reset :: proc(p: ^Iter, node: ^Node, event: Event_Type) ---
    render_html :: proc(root: ^Node, options: Options, extensions: rawptr) -> cstring ---
}
foreign extensions { cmark_gfm_core_extensions_ensure_registered :: proc "c" () --- }

// cmark shares extension registration and mutable inline-character tables
// between parsers. Protect the complete parser lifetime, including parser_free.
@(private)
parser_mutex: sync.Mutex

@(private)
new_parser :: proc(options: Options) -> ^Parser {
    cmark_gfm_core_extensions_ensure_registered()
    p := parser_new(options)
    assert(p != nil, "cannot allocate Markdown parser")
    for name in ([]cstring{"table", "strikethrough", "autolink", "tasklist"}) {
        extension := find_syntax_extension(name)
        assert(extension != nil && parser_attach_syntax_extension(p, extension) != 0,
               "missing Markdown extension")
    }
    return p
}
parse_document :: proc(text: rawptr, size: int, options: Options) -> ^Node {
    sync.mutex_lock(&parser_mutex)
    defer sync.mutex_unlock(&parser_mutex)
    p := new_parser(options)
    defer parser_free(p)
    parser_feed(p, text, c.size_t(size))
    return parser_finish(p)
}
free_string :: proc(text: string) { libc.free(rawptr(raw_data(text))) }
