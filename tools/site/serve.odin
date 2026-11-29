package main

import "core:fmt"
import "core:net"
import "core:os"
import "core:strings"
import "core:strconv"
import "core:mem/virtual"

public_path :: proc(path: string) -> (string,bool) {
    decoded, ok := percent_decode(strings.split(path,"?")[0]); if !ok { return "",false }
    if decoded=="/" { return "index.html",true }
    if !strings.has_prefix(decoded,"/") || strings.contains(decoded,"\\") || strings.contains(decoded,"\x00") { return "",false }
    for part in strings.split(decoded[1:],"/") { if part=="" || part=="." || part==".." || strings.has_prefix(part,".") { return "",false } }
    for prefix in ([]string{"/posts/","/images/","/counter/","/tags/","/archive/","/topics/"}) { if strings.has_prefix(decoded,prefix) { return decoded[1:],true } }
    for name in ([]string{"/index.html","/about.html","/aihub.html","/archive.html","/404.html","/style.css","/search.js","/search-index.json","/sidenotes.js","/theme.js","/visitor-counter.js","/posts.json","/favicon.ico","/robots.txt"}) { if decoded==name { return decoded[1:],true } }
    return "",false
}
content_type :: proc(path:string) -> string {
    for pair in ([][2]string{{".html","text/html; charset=utf-8"},{".css","text/css; charset=utf-8"},{".js","text/javascript; charset=utf-8"},{".json","application/json; charset=utf-8"},{".svg","image/svg+xml"},{".png","image/png"},{".jpg","image/jpeg"},{".ico","image/x-icon"},{".txt","text/plain; charset=utf-8"}}) { if strings.has_suffix(path,pair[0]) { return pair[1] } }
    return "application/octet-stream"
}
serve_client :: proc(client: net.TCP_Socket) {
    defer net.close(client)
    arena:virtual.Arena; defer virtual.arena_destroy(&arena)
    context.allocator=virtual.arena_allocator(&arena)
    buf:[16384]byte; used:=0
    for used<len(buf) {
        n,err:=net.recv(client,buf[used:]); if err!=nil || n==0 { return }; used+=n
        if strings.contains(string(buf[:used]),"\r\n\r\n") { break }
    }
    lines:=strings.split_lines(string(buf[:used])); if len(lines)==0 { return }
    parts:=strings.split(lines[0]," "); if len(parts)!=3 { return }
    method:=parts[0]; path,ok:=public_path(parts[1])
    status:="200 OK"; body:=""; mime:="text/plain; charset=utf-8"; extra:=""
    if method!="GET" && method!="HEAD" { status="405 Method Not Allowed"; body="Method not allowed"; extra="Allow: GET, HEAD\r\n" } else {
        if !ok || !os.exists(concat("_site/",path)) { path="404.html"; status="404 Not Found" }
        bytes,err:=os.read_entire_file(concat("_site/",path),context.allocator)
        if err!=nil { status="404 Not Found"; body="Not found" } else { body=string(bytes); mime=content_type(path) }
    }
    header:=fmt.aprintf("HTTP/1.1 %s\r\nContent-Type: %s\r\nContent-Length: %d\r\nX-Content-Type-Options: nosniff\r\nConnection: close\r\n%s\r\n",status,mime,len(body),extra)
    response:=header; if method!="HEAD" { response=concat(header,body) }
    bytes:=transmute([]byte)response
    for len(bytes)>0 { n,err:=net.send(client,bytes); if err!=nil || n==0 { return }; bytes=bytes[n:] }
}
serve :: proc() {
    port:=8000
    if len(os.args)>2 { value,ok:=strconv.parse_int(os.args[2]); check(ok && value>0 && value<65536,"invalid port"); port=value }
    endpoint,ok:=net.parse_endpoint(fmt.aprintf("127.0.0.1:%d",port)); check(ok,"invalid preview endpoint")
    listener,err:=net.listen_tcp(endpoint); check(err==nil,fmt.aprintf("cannot listen on preview port: %v",err))
    defer net.close(listener)
    fmt.printf("Preview: http://127.0.0.1:%d\n",port)
    // Local preview only; bounded requests and sequential handling keep it small.
    for { client,_,accept_err:=net.accept_tcp(listener); if accept_err==nil { serve_client(client) } }
}
