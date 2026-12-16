package main

import "core:fmt"
import "base:runtime"
import "core:os"
import "core:strings"
import "core:time"
import "core:c"
import "core:encoding/json"
import "core:strconv"
import curl "vendor:curl"

COUNTER_RELEASE :: "visitor-counter-interactive-v5"
COUNTER_ASSET :: "browsers.txt"
Snapshot :: struct { since: string, total: i64, lastUpdated, release: string }
Asset :: struct { id: i64, name, state: string, download_count: i64, created_at: string }
Release :: struct { id: i64, tag_name: string }
valid_snapshot :: proc(snapshot: Snapshot) -> bool {
    if snapshot.total < 0 { return false }
    if snapshot.since == "" { return snapshot.total == 0 && snapshot.lastUpdated == "" && snapshot.release == "" }
    if snapshot.release != COUNTER_RELEASE { return false }
    stamp := snapshot.lastUpdated
    if !valid_date(snapshot.since) || len(stamp) != 20 { return false }
    if !valid_date(stamp[:10]) || stamp[:10] < snapshot.since || stamp[10] != 'T' || stamp[13] != ':' || stamp[16] != ':' || stamp[19] != 'Z' { return false }
    hour, h_ok := strconv.parse_int(stamp[11:13])
    minute, m_ok := strconv.parse_int(stamp[14:16])
    second, s_ok := strconv.parse_int(stamp[17:19])
    return h_ok && m_ok && s_ok && hour >= 0 && hour < 24 && minute >= 0 && minute < 60 && second >= 0 && second < 60
}
read_snapshot :: proc() -> Snapshot {
    snapshot: Snapshot
    check(json.unmarshal((transmute([]byte)read("counter/visitors.json")), &snapshot) == nil, "invalid visitor snapshot")
    check(valid_snapshot(snapshot), "invalid lifetime visitor snapshot")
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
upload_beacon :: proc(release_id: i64) -> (string, int) {
    url := fmt.aprintf("https://uploads.github.com/repos/ai-mindset/ai-mindset.github.io/releases/%d/assets?name=%s", release_id, COUNTER_ASSET)
    return request("POST", url, "1\n", true, "text/plain")
}
counter_sync_snapshot :: proc(now: time.Time) -> (Snapshot, string) {
    today := iso_date(now)
    body, status := github_api("GET", concat("/releases/tags/", COUNTER_RELEASE))
    created := status == 404
    if created {
        payload, _ := json.marshal(struct {tag_name, target_commitish, name, body: string, make_latest: string}{COUNTER_RELEASE, "main", "Interactive browser estimate", "The blog uses this file to estimate browsers that interacted with a page. Please do not download, delete or replace it.", "false"})
        body, status = github_api("POST", "/releases", string(payload))
    }
    if status != 200 && status != 201 { return {}, fmt.aprintf("cannot ensure lifetime beacon release (HTTP %d)", status) }
    rel: Release
    if json.unmarshal((transmute([]byte)body), &rel) != nil || rel.id <= 0 || rel.tag_name != COUNTER_RELEASE {
        return {}, "invalid counter release response"
    }
    asset: Asset
    found := false
    for candidate in release_assets(rel.id) {
        if candidate.name == COUNTER_ASSET {
            if found { return {}, "duplicate lifetime beacon" }
            asset, found = candidate, true
        }
    }
    if !found {
        // Only a newly created release can start a new counting period.
        // An established release with a missing beacon must never reset silently.
        if !created { return {}, "lifetime beacon missing; refusing to reset the cumulative total" }
        body, status = github_upload(rel.id)
        if status != 201 { return {}, fmt.aprintf("cannot upload lifetime beacon (HTTP %d)", status) }
        if json.unmarshal((transmute([]byte)body), &asset) != nil { return {}, "invalid beacon response" }
    }
    if asset.state != "uploaded" { return {}, "counter asset upload incomplete" }
    if asset.id <= 0 || asset.name != COUNTER_ASSET || asset.download_count < 0 || len(asset.created_at) < 10 {
        return {}, "invalid lifetime beacon metadata"
    }
    hour, minute, second := time.clock_from_time(now)
    stamp := fmt.aprintf("%sT%02d:%02d:%02dZ", today, hour, minute, second)
    snapshot := Snapshot{asset.created_at[:10], asset.download_count, stamp, rel.tag_name}
    if !valid_snapshot(snapshot) { return {}, "invalid lifetime snapshot metadata" }
    return snapshot, ""
}
counter_sync :: proc() {
    snapshot, err := counter_sync_snapshot(time.now())
    check(err == "", err)
    snapshot_json, _ := json.marshal(snapshot, {})
    write("counter/visitors.json", string(snapshot_json))
    fmt.println("Updated interactive browser estimate since", snapshot.since)
}

// Injectable transports for deterministic, offline synchronization tests.
github_api: proc(method,path:string,payload:string="") -> (string,int) = api
github_upload: proc(release_id:i64) -> (string,int) = upload_beacon
