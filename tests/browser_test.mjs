// Optional browser-logic regression tests; Node built-ins only, no npm dependencies.
import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import vm from "node:vm";
import { recordBrowser } from "../site/visitor-counter.js";
import { initializeSidenotes, stackSidenotes } from "../site/sidenotes.js";
import { initializeSearch, matchesSearch } from "../site/search.js";

function sidenoteFixture({ wide = false, hash = "" } = {}) {
  const classes = initial => {
    const values = new Set(initial);
    return { add: value => values.add(value), contains: value => values.has(value),
      toggle: (value, enabled) => enabled ? values.add(value) : values.delete(value) };
  };
  const listeners = new Map(), events = new Map(), frames = [];
  const box = { classList: classes(["sidenote"]), style: {}, scrollIntoView() {},
    getBoundingClientRect: () => ({ top: 100, bottom: 200, height: 100 }) };
  const target = { closest: () => box };
  const link = { attributes: new Map([["href", "#footnote-1"]]), focused: false,
    getAttribute(name) { return this.attributes.get(name); },
    setAttribute(name, value) { this.attributes.set(name, value); },
    addEventListener: (name, callback) => listeners.set(name, callback),
    focus() { this.focused = true; } };
  const main = { querySelectorAll: selector => selector === ".sidenote" ? [box] : [link], addEventListener() {} };
  const doc = { querySelector: () => main, getElementById: id => id === "footnote-1" ? target : null,
    documentElement: { classList: classes([]) },
    addEventListener: (name, callback) => events.set(name, callback) };
  const media = { matches: wide };
  const env = { matchMedia: () => media, location: { hash },
    MutationObserver: class { observe() {} },
    requestAnimationFrame: callback => frames.push(callback),
    getComputedStyle: () => ({ fontSize: "16px" }),
    addEventListener: (name, callback) => events.set(name, callback) };
  initializeSidenotes(doc, env);
  const click = () => {
    let prevented = false;
    listeners.get("click")({ preventDefault: () => prevented = true });
    return prevented;
  };
  return { box, link, click, events, media, frames };
}

test("narrow-screen note controls toggle, close with Escape, and preserve deep links", () => {
  const f = sidenoteFixture();
  assert.equal(f.link.getAttribute("aria-expanded"), "false");
  assert.equal(f.click(), true);
  assert.equal(f.box.classList.contains("is-open"), true);
  assert.equal(f.link.getAttribute("aria-expanded"), "true");
  f.click();
  assert.equal(f.box.classList.contains("is-open"), false);
  f.click();
  f.events.get("keydown")({ key: "Escape", preventDefault() {} });
  assert.equal(f.box.classList.contains("is-open"), false);
  assert.equal(f.link.focused, true);
  const deep = sidenoteFixture({ hash: "#footnote-1" });
  assert.equal(deep.box.classList.contains("is-open"), true);
  deep.events.get("click")({ target: { closest: () => null } });
  assert.equal(deep.box.classList.contains("is-open"), false);
});

test("wide-screen note links retain native navigation and update when resized", () => {
  const f = sidenoteFixture({ wide: true });
  assert.equal(f.link.getAttribute("aria-expanded"), "true");
  assert.equal(f.click(), false);
  f.media.matches = false;
  f.events.get("resize")();
  for (const frame of f.frames.splice(0)) frame();
  assert.equal(f.link.getAttribute("aria-expanded"), "false");
});

test("margin notes stack without overlaps and reset when their layout changes", () => {
  const box = (top, height) => ({
    style: { marginTop: "999px" },
    getBoundingClientRect: () => ({ top, bottom: top + height, height }),
  });
  const first = box(100, 80), second = box(120, 30), hidden = box(0, 0), third = box(400, 20);
  const boxes = [first, second, hidden, third];
  stackSidenotes(boxes, () => ({ fontSize: "16px" }));
  assert.equal(first.style.marginTop, "");
  assert.equal(second.style.marginTop, "68px");
  assert.equal(hidden.style.marginTop, "");
  assert.equal(third.style.marginTop, "");
  second.getBoundingClientRect = () => ({ top: 250, bottom: 280, height: 30 });
  stackSidenotes(boxes, () => ({ fontSize: "16px" }));
  assert.equal(second.style.marginTop, "");
});

const COUNTER_KEY = "ai-mindset:lifetime-browser:v4";

function fixture() {
  const values = new Map();
  const beacons = [], requests = [];
  const options = {
    location: { hostname: "ai-mindset.github.io", protocol: "https:" },
    now: () => new Date("2026-12-31T23:59:59Z"),
    storage: { getItem: key => values.get(key), setItem: (key, value) => values.set(key, value) },
    locks: null,
    fetcher: async (url, init) => {
      requests.push(url);
      if (url === "/counter/visitors.json") return { ok: true, json: async () => ({ since: "2026-12-10", total: 42, lastUpdated: "2026-12-31T23:00:00Z" }) };
      beacons.push({ url, init });
      return {};
    },
  };
  return { options, beacons, values, requests };
}

test("one lifetime attempt survives page visits, year rollover and later years", async () => {
  const { options, beacons, values, requests } = fixture();
  assert.equal(await recordBrowser(options), true);
  assert.equal(await recordBrowser(options), false);
  for (const date of ["2027-01-01T00:00:00Z", "2028-02-10T12:00:00Z"]) {
    options.now = () => new Date(date);
    assert.equal(await recordBrowser(options), false);
  }
  assert.equal(values.get(COUNTER_KEY), "attempted");
  assert.equal(beacons.length, 1);
  assert.equal(requests.length, 2); // Already counted browsers make no requests.
  assert.match(beacons[0].url, /visitor-counter-lifetime-v4\/browsers.txt\?visit=/);
  assert.equal(beacons[0].init.mode, "no-cors");
  assert.equal(beacons[0].init.credentials, "omit");
  assert.equal(beacons[0].init.referrerPolicy, "no-referrer");
});

test("daily markers do not exclude a browser from the new counting period", async () => {
  const { options, beacons, values } = fixture();
  values.set("ai-mindset:daily-browser:v3", "2026-12-31");
  assert.equal(await recordBrowser(options), true);
  assert.equal(await recordBrowser(options), false);
  assert.equal(beacons.length, 1);
});

test("failed beacon retains claim and is never retried on later days", async () => {
  const { options, values } = fixture();
  let attempts = 0;
  const fetch = options.fetcher;
  options.fetcher = async (url, init) => {
    if (url === "/counter/visitors.json") return fetch(url, init);
    assert.equal(values.get(COUNTER_KEY), "attempted");
    attempts++;
    throw new Error("delivery unknown");
  };
  assert.equal(await recordBrowser(options), false);
  options.now = () => new Date("2027-01-01T00:00:00Z");
  assert.equal(await recordBrowser(options), false);
  assert.equal(attempts, 1);
});

test("local previews and blocked storage send no beacon", async () => {
  for (const change of [
    o => o.location.hostname = "localhost",
    o => o.location.protocol = "http:",
    o => o.storage.getItem = () => { throw Error("disabled"); },
    o => o.storage.setItem = () => { throw Error("disabled"); },
  ]) {
    const { options, beacons } = fixture();
    change(options);
    assert.equal(await recordBrowser(options), false);
    assert.equal(beacons.length, 0);
  }
});

test("uninitialized, invalid and unavailable snapshots leave the browser eligible", async () => {
  for (const response of [
    { ok: false },
    { ok: true, json: async () => { throw Error("invalid JSON"); } },
    { ok: true, json: async () => null },
    { ok: true, json: async () => ({ since: "", total: 0 }) },
    { ok: true, json: async () => ({ date: "2026-12-31", total: 42 }) },
    { ok: true, json: async () => ({ since: "2026-12-10", total: -1 }) },
    { ok: true, json: async () => ({ since: "2026-12-10", total: 1.5 }) },
  ]) {
    const { options, beacons, values } = fixture();
    const fetch = options.fetcher;
    options.fetcher = async () => response;
    assert.equal(await recordBrowser(options), false);
    assert.equal(values.has(COUNTER_KEY), false);
    assert.equal(beacons.length, 0);
    options.fetcher = fetch;
    assert.equal(await recordBrowser(options), true);
    assert.equal(beacons.length, 1);
  }
});

test("Web Locks serialize simultaneous tabs for the lifetime marker", async () => {
  const { options, beacons } = fixture();
  let queue = Promise.resolve();
  options.locks = { request: (_key, callback) => {
    const next = queue.then(callback);
    queue = next.catch(() => {});
    return next;
  } };
  await Promise.all([recordBrowser(options), recordBrowser(options)]);
  assert.equal(beacons.length, 1);
});

test("recheck after snapshot fetch suppresses duplicate attempts without Web Locks", async () => {
  const { options, beacons } = fixture();
  await Promise.all([recordBrowser(options), recordBrowser(options)]);
  assert.equal(beacons.length, 1);
});

test("theme initialization defaults dark, restores light, and tolerates blocked storage", () => {
  const source = readFileSync(new URL("../site/theme.js", import.meta.url), "utf8");
  for (const [saved, expected] of [[null, true], ["dark", true], ["light", false], ["invalid", true]]) {
    let dark = true;
    vm.runInNewContext(source, {
      document: { documentElement: { classList: { toggle: (_name, value) => dark = value } }, addEventListener() {} },
      localStorage: { getItem: () => saved },
    });
    assert.equal(dark, expected);
  }
  vm.runInNewContext(source, { document: { addEventListener() {} }, localStorage: { getItem: () => { throw Error("disabled"); } } });
});

test("theme toggle remains usable when saving the preference is blocked", () => {
  const source = readFileSync(new URL("../site/theme.js", import.meta.url), "utf8");
  let dark = true, ready, click;
  const button = { hidden: true, attributes: {},
    setAttribute(name, value) { this.attributes[name] = value; },
    addEventListener(_name, callback) { click = callback; } };
  vm.runInNewContext(source, {
    document: { documentElement: { classList: {
      toggle(_name, value) { dark = value ?? !dark; }, contains: () => dark,
    } }, querySelector: () => button, addEventListener(_name, callback) { ready = callback; } },
    localStorage: { getItem: () => "light", setItem: () => { throw Error("disabled"); } },
  });
  assert.equal(dark, false);
  ready();
  assert.equal(button.hidden, false);
  assert.equal(button.attributes["aria-pressed"], "false");
  click();
  assert.equal(dark, true);
  assert.equal(button.attributes["aria-pressed"], "true");
});

function searchFixture(fetcher, value = "") {
  const handlers = {}, formHandlers = {}, viewHandlers = {};
  const cards = ["/posts/one.html", "/posts/two.html"].map(url => ({ dataset: { postUrl: url }, hidden: false }));
  const input = { value, focus() {}, addEventListener: (name, callback) => handlers[name] = callback };
  const status = { textContent: "" };
  const form = { addEventListener: (name, callback) => formHandlers[name] = callback };
  const controls = { hidden: true, querySelector: selector => selector === "form" ? form : selector === "input" ? input : status };
  initializeSearch({ querySelector: () => controls, querySelectorAll: () => cards,
    defaultView: { addEventListener: (name, callback) => viewHandlers[name] = callback } }, fetcher);
  return { input, status, cards, controls, formHandlers, viewHandlers,
    update: query => { input.value = query; return handlers.input(); } };
}

const afterTask = () => new Promise(resolve => setTimeout(resolve, 0));

test("initial and history-restored search values match the visible cards", async () => {
  let requests = 0;
  const f = searchFixture(async () => {
    requests++;
    return { ok: true, json: async () => ({ "/posts/one.html": "Odin", "/posts/two.html": "Go" }) };
  }, "odin");
  await afterTask();
  assert.deepEqual(f.cards.map(c => c.hidden), [false, true]);
  assert.equal(f.status.textContent, "1 of 2 posts match.");
  // Form restoration can occur after the history event, without an input event.
  f.viewHandlers.popstate();
  f.input.value = "go";
  await afterTask();
  assert.deepEqual(f.cards.map(c => c.hidden), [true, false]);
  // The cached document can also return with the query cleared by the browser.
  f.viewHandlers.pageshow({ persisted: true });
  f.input.value = "";
  await afterTask();
  assert.deepEqual(f.cards.map(c => c.hidden), [false, false]);
  assert.equal(f.status.textContent, "");
  assert.equal(requests, 1);
});

test("an empty restored search stays lazy and supersedes a pending search", async () => {
  let requests = 0, finish;
  const f = searchFixture(() => {
    requests++;
    return new Promise(resolve => finish = resolve);
  });
  f.viewHandlers.pageshow({ persisted: false });
  await afterTask();
  assert.equal(requests, 0);
  f.viewHandlers.popstate();
  f.input.value = "odin";
  await afterTask();
  assert.equal(requests, 1);
  f.viewHandlers.pageshow({ persisted: true });
  f.input.value = "";
  await afterTask();
  finish({ ok: true, json: async () => ({ "/posts/one.html": "Odin", "/posts/two.html": "Go" }) });
  await afterTask();
  assert.deepEqual(f.cards.map(c => c.hidden), [false, false]);
  assert.equal(f.status.textContent, "");
});

test("full-text search is lazy, reuses generated cards, and supports literal terms and phrases", async () => {
  let requests = 0;
  const f = searchFixture(async url => {
    requests++;
    assert.equal(url, "/search-index.json");
    return { ok: true, json: async () => ({ "/posts/one.html": "Odin C++ café machine learning", "/posts/two.html": "Go data science" }) };
  });
  assert.equal(f.controls.hidden, false);
  assert.equal(requests, 0);
  await f.update('ODIN "machine learning"');
  assert.deepEqual(f.cards.map(c => c.hidden), [false, true]);
  assert.equal(f.status.textContent, "1 of 2 posts match.");
  await f.update("C++ café");
  assert.equal(requests, 1);
  assert.equal(matchesSearch("C++", "[.*]"), false);
  assert.equal(matchesSearch("machine   learning", '"machine learning"'), true);
  await f.update("unfindable");
  assert.deepEqual(f.cards.map(c => c.hidden), [true, true]);
  f.formHandlers.reset();
  assert.equal(f.input.value, "");
  assert.deepEqual(f.cards.map(c => c.hidden), [false, false]);
  assert.equal(f.status.textContent, "");
});

test("search failures preserve navigation and a cleared query wins over pending results", async () => {
  for (const fetcher of [async () => { throw Error("offline"); }, async () => ({ ok: false }),
    async () => ({ ok: true, json: async () => ({}) })]) {
    const f = searchFixture(fetcher);
    await f.update("odin");
    assert.deepEqual(f.cards.map(c => c.hidden), [false, false]);
    assert.match(f.status.textContent, /Search unavailable/);
  }
  let finish;
  const f = searchFixture(() => new Promise(resolve => finish = resolve));
  const pending = f.update("odin");
  await f.update("");
  finish({ ok: true, json: async () => ({ "/posts/one.html": "Odin", "/posts/two.html": "Go" }) });
  await pending;
  assert.deepEqual(f.cards.map(c => c.hidden), [false, false]);
  assert.equal(f.status.textContent, "");
});
