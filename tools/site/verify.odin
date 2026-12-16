package main

import "core:fmt"
import "core:net"
import "core:os"
import "core:strings"
import "core:encoding/json"
import "core:strconv"

without_fences :: proc(body: string) -> string {
    b := strings.builder_make(); in_fence := false
    for line in strings.split_lines(body) {
        if strings.has_prefix(strings.trim_space(line), "```") { in_fence = !in_fence; continue }
        if !in_fence { strings.write_string(&b, concat(line, "\n")) }
    }
    return strings.to_string(b)
}
audit :: proc() {
    _ = load_posts()
    for dir in ([]string{"content/posts", "content/pages"}) {
        entries, err := os.read_all_directory_by_path(dir, context.allocator); check(err == nil, concat("cannot audit ", dir))
        for entry in entries {
            if !strings.has_suffix(entry.name, ".md") { continue }
            path := concat(concat(dir, "/"), entry.name)
            d := front_matter(read(path), path)
            prose := without_fences(d.body)
            for bad in ([]string{"—", "–", "\\ ", "{{ site.baseurl", "{% link", "https://ai-mindset.github.io/", "raw.githubusercontent.com/ai-mindset/ai-mindset.github.io"}) {
                check(!strings.contains(prose, bad), concat(concat(path, ": disallowed content pattern: "), bad))
            }
            if dir == "content/posts" { check(strings.contains(prose, "**TL;DR:**") && strings.contains(prose, "<!--more-->"), concat(path, ": missing summary or excerpt marker")) }
            definitions := make(map[string]int); references := make(map[string]int)
            rest := prose
            for {
                at := strings.index(rest, "[^"); if at<0 { break }
                rest = rest[at+2:]; end := strings.index_byte(rest, ']'); if end<0 { break }
                label := rest[:end]; tail := rest[end+1:]
                if strings.has_prefix(tail, ":") { definitions[label]+=1 } else { references[label]+=1 }
                rest = tail
            }
            for label, count in definitions { check(count == 1 && references[label]>0, concat(concat(path, ": duplicate or unused footnote: "), label)) }
            for label in references { check(definitions[label] == 1, concat(concat(path, ": undefined footnote: "), label)) }
        }
    }
    fmt.println("Content audit passed.")
}
attributes :: proc(html, key: string, scripting_disabled: bool = false) -> [dynamic]string {
    values: [dynamic]string
    scanner := HTML_Scanner{source=html,scripting_disabled=scripting_disabled}
    defer delete(scanner.elements)
    for {
        token, ok := html_next(&scanner)
        if !ok { break }
        if token.name == "" || token.closing { continue }
        if value, found := html_attribute(token,key); found { append(&values,value) }
    }
    return values
}
percent_decode :: proc(s: string) -> (string, bool) {
    b:=strings.builder_make()
    for i:=0; i<len(s); i+=1 {
        if s[i]=='%' {
            if i+2>=len(s) { return "",false }
            n,ok:=strconv.parse_uint(s[i+1:i+3],16); if !ok { return "",false }
            strings.write_byte(&b,byte(n)); i+=2
        } else { strings.write_byte(&b,s[i]) }
    }
    return strings.to_string(b),true
}
site_authority :: proc(authority: string) -> bool {
    host := authority
    if colon := strings.index_byte(authority, ':'); colon >= 0 {
        host = authority[:colon]
        port := authority[colon+1:]
        if port != "" && strings.trim_left(port, "0") != "443" { return false }
    }
    return strings.equal_fold(host, "ai-mindset.github.io")
}

resolve_link :: proc(page, ref: string) -> (string,string,bool) {
    // Delimiters must be literal. Encoded '?' and '#' belong to the path.
    raw := strings.trim_space(ref)
    fragment := ""
    if hash := strings.index_byte(raw, '#'); hash >= 0 {
        fragment = raw[hash+1:]
        raw = raw[:hash]
    }
    if query := strings.index_byte(raw, '?'); query >= 0 { raw = raw[:query] }
    if strings.has_prefix(raw, "//") { raw = concat("https:", raw) }
    if first := strings.index_any(raw, ":/"); first >= 0 && raw[first] == ':' {
        scheme, host, absolute_path, _, _ := net.split_url(raw)
        if !strings.equal_fold(scheme, "https") || !site_authority(host) { return "","",false }
        raw = absolute_path
    }
    path, ok := percent_decode(raw); check(ok,"invalid URL escape")
    fragment, ok = percent_decode(fragment); check(ok,"invalid fragment escape")
    if path=="" { path=page } else if path[0]!='/' { dir,_:=os.split_path(page); path=concat(concat(dir, "/"), path) }
    clean:[dynamic]string
    for segment in strings.split(path,"/") {
        if segment=="" || segment=="." { continue }
        if segment==".." { check(len(clean)>0,"link escapes site"); resize(&clean,len(clean)-1) } else { append(&clean,segment) }
    }
    target:=concat("/", strings.join(clean[:],"/"))
    if strings.has_suffix(path,"/") { target=concat(target,"/index.html") }; if target=="/" { target="/index.html" }
    return target,fragment,true
}

valid_counter_markup :: proc(html, page, release: string) -> bool {
    scanner := HTML_Scanner{source=html}
    defer delete(scanner.elements)
    enabled := page != "/404.html"
    expected := release if enabled else ""
    marker, script := false, false
    for {
        token, ok := html_next(&scanner)
        if !ok { break }
        if token.name == "" || token.closing { continue }
        if value, found := html_attribute(token,"data-visitor-counter"); found {
            if marker || value != expected { return false }
            marker = true
        }
        if token.name != "script" || token.namespace != .HTML { continue }
        src, found := html_attribute(token,"src")
        if !found { continue }
        target, _, internal := resolve_link(page, src)
        if !internal || target != "/visitor-counter.js" { continue }
        kind, _ := html_attribute(token,"type")
        if !enabled || script || !strings.equal_fold(strings.trim_space(kind),"module") { return false }
        script = true
    }
    return marker && script == enabled
}

verify :: proc(root: string, posts: []Post) {
    check(len(posts)>0,"empty post index")
    snapshot:Snapshot; check(json.unmarshal((transmute([]byte)read(concat(root, "/counter/visitors.json"))),&snapshot)==nil && valid_snapshot(snapshot),"invalid generated snapshot")
    pages:[dynamic]string
    for p in posts { append(&pages,p.url) }
    for a in archives_for(posts) { append(&pages,a.url) }
    for a in topic_archives_for(posts) { append(&pages,a.url) }
    append(&pages,"/index.html","/archive.html","/about.html","/aihub.html","/404.html")
    for page in pages {
        html:=read(concat(root,page))
        check(strings.has_prefix(html,"<!DOCTYPE html>"),concat(page, ": not HTML"))
        check(valid_counter_markup(html,page,snapshot.release),concat(page, ": invalid counter marker or script"))
        for placeholder in ([]string{"POST_TITLE","POST_DATE","<!-- POST_CONTENT","<!-- INITIAL_POSTS","<!-- VISITOR_COUNT","<!-- PAGE_TITLE","<!-- LIST_TITLE","<!-- TAG_LINKS","<!-- DATE_LINKS","<!-- SITE_HEADER","<!-- SITE_FOOTER","<!-- NAV_","<!-- POST_METADATA","<!-- POST_NAVIGATION","<!-- TABLE_OF_CONTENTS","<!-- LIST_CONTEXT","<!-- LIST_DESCRIPTION","<!-- SEARCH_LABEL","<!-- TOPIC_LINKS","<!-- TAG_COUNT"}) { check(!strings.contains(html,placeholder),concat(page, ": unresolved template")) }
        for scripting_disabled in ([]bool{false,true}) {
            for key in ([]string{"href","src"}) {
                for ref in attributes(html,key,scripting_disabled) {
                    target,fragment,internal:=resolve_link(page,ref); if !internal { continue }
                    check(os.exists(concat(root,target)),concat(concat(page, ": missing link "), ref))
                    if fragment!="" && !(key == "src" && strings.has_suffix(target, ".js")) { check(html_has_id(read(concat(root,target)),fragment,scripting_disabled),concat(concat(page, ": missing fragment "), ref)) }
                }
            }
        }
    }
    search_index: map[string]string
    check(json.unmarshal((transmute([]byte)read(concat(root,"/search-index.json"))), &search_index)==nil,"invalid search index")
    check(len(search_index)==len(posts),"search index membership differs from posts")
    for p in posts { check(strings.contains(search_index[p.url],p.title),concat("missing searchable post: ",p.url)) }
    fmt.printf("Verified %d posts, archives, search index and all standalone pages.\n",len(posts))
}
check_links :: proc() {
    posts:=load_posts(); seen:=make(map[string]bool)
    for p in posts { for key in ([]string{"href","src"}) { for url in attributes(p.content,key) {
        if !strings.has_prefix(url,"https://") && !strings.has_prefix(url,"http://") { continue }
        if seen[url] { continue }; seen[url]=true
        _,status:=request("HEAD",url,"",false)
        check(status>0 && (status<400 || status==401 || status==403 || status==405 || status==429),fmt.aprintf("external link failed (HTTP %d): %s",status,url))
    } } }
    fmt.printf("Checked %d external links.\n",len(seen))
}
