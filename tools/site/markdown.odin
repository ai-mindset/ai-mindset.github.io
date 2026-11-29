package main

import "core:strings"
import "core:unicode"
import "core:strconv"
import "core:mem/virtual"
import gb "../gingerbill"

escape :: proc(s: string) -> string {
    r := s
    for pair in ([][2]string{{"&", "&amp;"}, {"<", "&lt;"}, {">", "&gt;"}, {"\"", "&quot;"}, {"'", "&#39;"}}) {
        r = replace(r, pair[0], pair[1])
    }
    return r
}
slug :: proc(s: string) -> string {
    b := strings.builder_make()
    pending_space := false
    for r in strings.to_lower(normalize(s)) {
        if unicode.is_space(r) { pending_space = len(b.buf) > 0; continue }
        if unicode.is_letter(r) || unicode.is_digit(r) || r == '-' {
            if pending_space { strings.write_byte(&b, '-'); pending_space = false }
            strings.write_rune(&b, r)
        }
    }
    if len(b.buf) == 0 { return "section" }
    return strings.to_string(b)
}
// Standalone pages use the same renderer as the upstream article pipeline.
markdown :: proc(source: string) -> string {
    if normalizations == nil { init_normalizations() }
    arena: virtual.Arena
    defer virtual.arena_destroy(&arena)
    return strings.clone(gb.render_html(&arena, source, slug))
}

// Unicode NFKD minus combining marks, generated from Unicode 13.0.0.
// Immutable mapping data avoids a new runtime dependency for stable URL anchors.
normalizations: map[rune]string
init_normalizations :: proc() {
    normalizations = make(map[rune]string)
    for line in strings.split_lines(#load("nfkd.tsv", string)) {
        at:=strings.index_byte(line,'\t'); if at<0 { continue }
        n,ok:=strconv.parse_uint(line[:at],16)
        if ok { normalizations[rune(n)] = scalar(line[at+1:]) }
    }
}
normalize :: proc(s:string) -> string {
    if normalizations == nil { init_normalizations() }
    b:=strings.builder_make()
    for r in s { if mapped,ok:=normalizations[r]; ok { strings.write_string(&b,mapped) } else { strings.write_rune(&b,r) } }
    return strings.to_string(b)
}
