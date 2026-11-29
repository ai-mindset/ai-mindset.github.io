package main

import "core:fmt"
import "base:runtime"
import "core:os"
import "core:strings"
import "core:time"
import "core:c"
import "core:encoding/json"
import curl "vendor:curl"

Snapshot :: struct { date: string, total: i64, lastUpdated: string }
Window :: struct { first, last: string }
Asset :: struct { id: i64, name: string, download_count: i64 }
Release :: struct { id: i64 }
read_snapshot :: proc() -> Snapshot {
    snapshot: Snapshot
    check(json.unmarshal((transmute([]byte)read("counter/visitors.json")), &snapshot) == nil, "invalid visitor snapshot")
    check(snapshot.total >= 0, "negative visitor total")
    if snapshot.date != "" { check(valid_date(snapshot.date) && strings.has_prefix(snapshot.lastUpdated, concat(snapshot.date, "T")), "invalid snapshot time") }
    return snapshot
}
// Curl invokes callbacks outside Odin's calling convention. The active context is
// deliberately restored, and no authenticated URLs or headers enter diagnostics.
receive_body :: proc "c" (data: rawptr, size, count: c.size_t, user: rawptr) -> c.size_t {
    context = runtime_context
    b := cast(^strings.Builder)user
    n := int(size*count)
    if len(b.buf)+n > 32*1024*1024 { return 0 }
    strings.write_bytes(b, (cast([^]byte)data)[:n])
    return size*count
}
runtime_context: runtime.Context
request :: proc(method, url: string, payload := "", authenticated := true, content_type := "application/json") -> (string, int) {
    runtime_context = context
    handle := curl.easy_init(); check(handle != nil, "cannot initialize HTTP client")
    defer curl.easy_cleanup(handle)
    b := strings.builder_make()
    curl.easy_setopt(handle, .URL, strings.clone_to_cstring(url))
    curl.easy_setopt(handle, .CUSTOMREQUEST, strings.clone_to_cstring(method))
    if method == "HEAD" { curl.easy_setopt(handle, .NOBODY, c.long(1)) }
    if !authenticated { curl.easy_setopt(handle, .FOLLOWLOCATION, c.long(1)); curl.easy_setopt(handle, .MAXREDIRS, c.long(5)) }
    curl.easy_setopt(handle, .USERAGENT, cstring("ai-mindset-site/3"))
    curl.easy_setopt(handle, .TIMEOUT, c.long(30))
    curl.easy_setopt(handle, .CONNECTTIMEOUT, c.long(10))
    curl.easy_setopt(handle, .WRITEFUNCTION, receive_body)
    curl.easy_setopt(handle, .WRITEDATA, &b)
    headers: ^curl.slist
    if authenticated { headers = curl.slist_append(headers, "Accept: application/vnd.github+json") } else { headers = curl.slist_append(headers, "Accept: */*") }
    headers = curl.slist_append(headers, "X-GitHub-Api-Version: 2022-11-28")
    headers = curl.slist_append(headers, strings.clone_to_cstring(concat("Content-Type: ", content_type)))
    if authenticated {
        token, exists := os.lookup_env("GITHUB_TOKEN", context.allocator)
        check(exists && token != "", "counter-sync requires GITHUB_TOKEN")
        headers = curl.slist_append(headers, strings.clone_to_cstring(concat("Authorization: Bearer ", token)))
    }
    defer curl.slist_free_all(headers)
    curl.easy_setopt(handle, .HTTPHEADER, headers)
    if payload != "" {
        curl.easy_setopt(handle, .POSTFIELDS, raw_data(payload))
        curl.easy_setopt(handle, .POSTFIELDSIZE, c.long(len(payload)))
    }
    code := curl.easy_perform(handle)
    check(code == .E_OK, fmt.aprintf("HTTP transport failed (%v)", code))
    status: c.long
    curl.easy_getinfo(handle, .RESPONSE_CODE, &status)
    return strings.to_string(b), int(status)
}
api :: proc(method, path: string, payload := "") -> (string, int) {
    return request(method, concat("https://api.github.com/repos/ai-mindset/ai-mindset.github.io", path), payload)
}
iso_date :: proc(t: time.Time) -> string {
    y,m,d := time.date(t)
    return fmt.aprintf("%04d-%02d-%02d", y, int(m), d)
}
release_tag :: proc(day: string) -> string { return concat("visitor-counter-daily-v3-", day[:4]) }
release_assets :: proc(id: i64) -> [dynamic]Asset {
    all: [dynamic]Asset
    for page := 1; ; page += 1 {
        body, status := github_api("GET", fmt.aprintf("/releases/%d/assets?per_page=100&page=%d", id, page))
        check(status == 200, fmt.aprintf("cannot list beacon assets (HTTP %d)", status))
        assets: []Asset
        check(json.unmarshal((transmute([]byte)body), &assets) == nil, "invalid asset response")
        append(&all, ..assets)
        if len(assets)<100 { break }
    }
    return all
}
counter_sync :: proc() {
    now := time.now()
    today := iso_date(now)
    totals := make(map[string]i64)
    releases := make(map[string]Release)
    known := make(map[string]bool)
    // Ensure every day's asset first. Uploads never download the beacon.
    for offset in 0..<8 {
        day := iso_date(time.time_add(now, time.Duration(offset)*24*time.Hour))
        tag := release_tag(day)
        rel, exists := releases[tag]
        if !exists {
            body, status := api("GET", concat("/releases/tags/", tag))
            if status == 404 {
                payload, _ := json.marshal(struct {tag_name, target_commitish, name, body: string, make_latest: string}{tag, "main", concat("Daily browser estimate ", day[:4]), "Dated download beacons for an approximate daily browser count. Not visitor identities.", "false"})
                body, status = api("POST", "/releases", string(payload))
            }
            check(status == 200 || status == 201, fmt.aprintf("cannot ensure beacon release (HTTP %d)", status))
            check(json.unmarshal((transmute([]byte)body), &rel) == nil && rel.id > 0, "invalid release response")
            releases[tag] = rel
            for asset in release_assets(rel.id) { known[concat(concat(tag, "/"), asset.name)] = true; totals[asset.name] = asset.download_count }
        }
        name := concat(day, ".txt")
        if !known[concat(concat(tag, "/"), name)] {
            url := fmt.aprintf("https://uploads.github.com/repos/ai-mindset/ai-mindset.github.io/releases/%d/assets?name=%s", rel.id, name)
            _, status := request("POST", url, "1\n", true, "text/plain")
            check(status == 201, fmt.aprintf("cannot upload dated beacon (HTTP %d)", status))
        }
    }
    // Re-read current metadata; no request ever follows a download URL.
    for asset in release_assets(releases[release_tag(today)].id) { totals[asset.name] = asset.download_count }
    total, exists := totals[concat(today, ".txt")]
    check(exists && total >= 0, "current beacon missing from snapshot")
    hour, minute, second := time.clock_from_time(now)
    stamp := fmt.aprintf("%sT%02d:%02d:%02dZ", today, hour, minute, second)
    snapshot_json, _ := json.marshal(Snapshot{today,total,stamp}, {})
    window_json, _ := json.marshal(Window{today,iso_date(time.time_add(now,7*24*time.Hour))}, {})
    write("counter/visitors.json", string(snapshot_json))
    write("counter/window.json", string(window_json))
    fmt.println("Updated daily estimate for", today)
}

// Injectable transport for deterministic, offline pagination tests.
github_api: proc(method,path:string,payload:string="") -> (string,int) = api
