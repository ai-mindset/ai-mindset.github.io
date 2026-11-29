package main

import "core:encoding/entity"
import "core:strings"

// A tokenizer for rendered article HTML, shared by contents, text extraction and
// link verification. Comments and template contents are not document elements;
// raw-text elements must not turn example markup into tags.
HTML_Namespace :: enum { HTML, SVG, MathML }
HTML_Token :: struct {
    name, attributes, text: string,
    closing, self_closing: bool,
    namespace: HTML_Namespace,
    start, end: int,
}
HTML_Element :: struct {
    name: string,
    namespace, child_namespace: HTML_Namespace,
    hidden_text: bool,
}
HTML_Scanner :: struct {
    source: string,
    offset: int,
    raw_text: string,
    template_depth: int,
    elements: [dynamic]HTML_Element,
    scripting_disabled: bool,
}
html_space :: proc(c: byte) -> bool { return c == ' ' || c == '\t' || c == '\n' || c == '\r' || c == '\f' }
html_letter :: proc(c: byte) -> bool { return c >= 'a' && c <= 'z' || c >= 'A' && c <= 'Z' }
html_name_end :: proc(s: string, start: int) -> int {
    i := start
    for i < len(s) && !html_space(s[i]) && s[i] != '/' && s[i] != '>' { i += 1 }
    return i
}
html_tag_end :: proc(s: string, start: int) -> int {
    quote: byte
    for i := start; i < len(s); i += 1 {
        c := s[i]
        if quote != 0 { if c == quote { quote = 0 } } else if c == '\'' || c == '"' { quote = c } else if c == '>' { return i }
    }
    return len(s)
}
html_raw_end :: proc(s, name: string, start: int) -> int {
    offset := start
    for offset < len(s) {
        at := strings.index(s[offset:], "</")
        if at < 0 { break }
        offset += at
        end := html_name_end(s, offset+2)
        if strings.equal_fold(s[offset+2:end], name) { return offset }
        offset += 2
    }
    return len(s)
}
html_void :: proc(name: string) -> bool {
    switch name {
    case "area", "base", "br", "col", "embed", "hr", "img", "input", "link", "meta", "param", "source", "track", "wbr": return true
    }
    return false
}

// Track element namespaces without constructing a DOM or changing rendered HTML.
// SVG/MathML self-closing tags end immediately; HTML non-void tags do not.
html_enter :: proc(scanner: ^HTML_Scanner, token: ^HTML_Token) {
    parent := HTML_Element{}
    if len(scanner.elements)>0 { parent = scanner.elements[len(scanner.elements)-1] }
    token.namespace = parent.child_namespace
    if token.closing {
        for i:=len(scanner.elements)-1; i>=0; i-=1 {
            if scanner.elements[i].name != token.name { continue }
            token.namespace = scanner.elements[i].namespace
            resize(&scanner.elements,i)
            break
        }
        return
    }
    if parent.namespace == .MathML && parent.child_namespace == .HTML && parent.name != "annotation-xml" &&
       (token.name == "mglyph" || token.name == "malignmark") { token.namespace = .MathML }
    if token.namespace == .HTML || parent.namespace == .MathML && parent.name == "annotation-xml" && token.name == "svg" {
        if token.name == "svg" { token.namespace = .SVG }
        if token.name == "math" { token.namespace = .MathML }
    }
    children := token.namespace
    if token.namespace == .SVG {
        if token.name == "foreignobject" || token.name == "desc" || token.name == "title" { children = .HTML }
    } else if token.namespace == .MathML {
        switch token.name {
        case "mi", "mo", "mn", "ms", "mtext": children = .HTML
        case "annotation-xml":
            encoding, _ := html_attribute(token^,"encoding")
            if strings.equal_fold(encoding,"text/html") || strings.equal_fold(encoding,"application/xhtml+xml") { children = .HTML }
        }
    }
    if token.namespace == .HTML && html_void(token.name) || token.namespace != .HTML && token.self_closing { return }
    hidden := parent.hidden_text || token.name == "script" || token.name == "style"
    append(&scanner.elements,HTML_Element{token.name,token.namespace,children,hidden})
}

html_next :: proc(scanner: ^HTML_Scanner) -> (HTML_Token, bool) {
    s := scanner.source
    for scanner.offset < len(s) {
        start := scanner.offset
        parent := HTML_Element{}
        if len(scanner.elements)>0 { parent = scanner.elements[len(scanner.elements)-1] }
        if scanner.raw_text != "" {
            name := scanner.raw_text
            scanner.offset = html_raw_end(s, name, start)
            scanner.raw_text = ""
            if scanner.template_depth == 0 && !parent.hidden_text && (name == "textarea" || name == "title" || name == "xmp") && scanner.offset > start {
                return HTML_Token{text=s[start:scanner.offset], start=start, end=scanner.offset}, true
            }
            continue
        }
        if s[start] != '<' {
            at := strings.index_byte(s[start:], '<')
            scanner.offset = len(s)
            if at >= 0 { scanner.offset = start+at }
            if scanner.template_depth == 0 && !parent.hidden_text { return HTML_Token{text=s[start:scanner.offset], start=start, end=scanner.offset}, true }
            continue
        }
        if strings.has_prefix(s[start:], "<!--") {
            at := strings.index(s[start+4:], "-->")
            scanner.offset = len(s)
            if at >= 0 { scanner.offset = start+at+7 }
            continue
        }
        if parent.namespace != .HTML && strings.has_prefix(s[start:], "<![CDATA[") {
            at := strings.index(s[start+9:],"]]>")
            end := len(s)
            scanner.offset = len(s)
            if at>=0 { end = start+9+at; scanner.offset = end+3 }
            if scanner.template_depth == 0 && !parent.hidden_text { return HTML_Token{text=s[start+9:end],start=start,end=scanner.offset},true }
            continue
        }
        if start+1 < len(s) && (s[start+1] == '!' || s[start+1] == '?') {
            scanner.offset = min(html_tag_end(s, start+2)+1, len(s))
            continue
        }
        i := start+1
        closing := false
        if i < len(s) && s[i] == '/' { closing = true; i += 1 }
        if i == len(s) || !html_letter(s[i]) {
            scanner.offset = start+1
            if scanner.template_depth == 0 && !parent.hidden_text { return HTML_Token{text=s[start:start+1], start=start, end=start+1}, true }
            continue
        }
        name_end := html_name_end(s, i)
        end := html_tag_end(s, name_end)
        scanner.offset = min(end+1, len(s))
        if end == len(s) { continue }
        token := HTML_Token{name=strings.to_lower(s[i:name_end]), attributes=s[name_end:end], closing=closing, start=start, end=end+1}
        attrs := HTML_Attributes{source=token.attributes}
        for { _, _, ok := html_next_attribute(&attrs); if !ok { break } }
        token.self_closing = attrs.self_closing
        html_enter(scanner,&token)
        if !closing && token.namespace == .HTML {
            switch token.name {
            case "script", "style", "textarea", "title", "xmp", "iframe", "noembed", "noframes": scanner.raw_text = token.name
            case "noscript": if !scanner.scripting_disabled { scanner.raw_text = token.name }
            case "plaintext": scanner.offset = len(s)
            }
        }
        if token.name == "template" && token.namespace == .HTML {
            if closing { scanner.template_depth = max(0, scanner.template_depth-1) } else { scanner.template_depth += 1 }
            continue
        }
        if scanner.template_depth == 0 { return token, true }
    }
    return {}, false
}

HTML_Attributes :: struct { source: string, offset: int, self_closing: bool }
html_next_attribute :: proc(attrs: ^HTML_Attributes) -> (name, value: string, ok: bool) {
    s := attrs.source
    i := attrs.offset
    for i < len(s) {
        for i < len(s) && html_space(s[i]) { i += 1 }
        if i == len(s) { break }
        if s[i] == '/' { attrs.self_closing = i == len(s)-1; i += 1; continue }
        start := i
        for i < len(s) && !html_space(s[i]) && s[i] != '=' && s[i] != '/' { i += 1 }
        name = s[start:i]
        for i < len(s) && html_space(s[i]) { i += 1 }
        value = ""
        if i < len(s) && s[i] == '=' {
            i += 1
            for i < len(s) && html_space(s[i]) { i += 1 }
            if i < len(s) && (s[i] == '\'' || s[i] == '"') {
                quote := s[i]; i += 1; start = i
                for i < len(s) && s[i] != quote { i += 1 }
                value = s[start:i]
                if i < len(s) { i += 1 }
            } else {
                start = i
                for i < len(s) && !html_space(s[i]) { i += 1 }
                value = s[start:i]
            }
        }
        attrs.offset = i
        return name, value, true
    }
    attrs.offset = i
    return "", "", false
}
html_attribute :: proc(token: HTML_Token, key: string) -> (string, bool) {
    attrs := HTML_Attributes{source=token.attributes}
    for {
        name, value, ok := html_next_attribute(&attrs)
        if !ok { break }
        if strings.equal_fold(name,key) { decoded, _, _ := entity.unescape_html(value); return decoded,true }
    }
    return "", false
}

html_has_id :: proc(html, id: string, scripting_disabled: bool = false) -> bool {
    scanner := HTML_Scanner{source=html,scripting_disabled=scripting_disabled}
    defer delete(scanner.elements)
    for {
        token, ok := html_next(&scanner)
        if !ok { return false }
        if token.name == "" || token.closing { continue }
        if value, found := html_attribute(token, "id"); found && value == id { return true }
    }
}
