// Optional browser-logic regression tests; Node built-ins only, no npm dependencies.
import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import vm from "node:vm";
import { initializeCounter } from "../site/visitor-counter.js";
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

const COUNTER_KEY = "ai-mindset:interactive-browser:v5";

// Each page can see stale localStorage. Share the database and serialize
// readwrite transactions, staging changes until the success handler returns.
function counterDatabase(schedule = queueMicrotask) {
  const claims = new Map();
  let created = false;
  return {
    claims, opened: 0, closed: 0, beforeCommit: null,
    open() {
      const db = this;
      this.opened++;
      const request = { result: {
        createObjectStore() { created = true; },
        close: () => this.closed++,
        transaction(store, mode) {
          let aborted = false;
          const tx = {
            abort() { aborted = true; },
            objectStore: () => ({
              add(value, key) {
                const insert = {};
                schedule(() => {
                  if (!created || mode !== "readwrite" || store !== "claims" || claims.has(key)) {
                    return tx.onabort();
                  }
                  insert.onsuccess?.();
                  if (!aborted) db.beforeCommit?.(tx);
                  if (aborted) return tx.onabort();
                  claims.set(key, value);
                  tx.oncomplete();
                });
                return insert;
              },
              delete(key) {
                schedule(() => {
                  claims.delete(key);
                  tx.oncomplete();
                });
              },
            }),
          };
          return tx;
        },
      } };
      queueMicrotask(() => {
        if (!created) request.onupgradeneeded();
        request.onsuccess();
      });
      return request;
    },
  };
}

function counterFixture(indexedDB = counterDatabase()) {
  const values = new Map(), beacons = [];
  const env = {
    location: { origin: "https://ai-mindset.github.io" },
    navigator: { userAgent: "Mozilla/5.0", webdriver: false },
    indexedDB,
    localStorage: { getItem: key => values.get(key), setItem: (key, value) => values.set(key, value) },
    fetch: async (url, init) => { beacons.push({ url, init }); },
  };
  function open(release = "visitor-counter-interactive-v5") {
    const listeners = new Map();
    const doc = {
      visibilityState: "visible",
      querySelector: selector => selector === "[data-visitor-counter]" && release !== null
        ? { dataset: { visitorCounter: release } } : null,
      addEventListener: (type, fn) => listeners.set(type, fn),
      removeEventListener: (type, fn) => { if (listeners.get(type) === fn) listeners.delete(type); },
    };
    initializeCounter(doc, env);
    return { doc, listeners, fire: (type, isTrusted = true) => listeners.get(type)?.({ type, isTrusted }) };
  }
  return { env, open, beacons, values };
}

test("only trusted input on a visible page counts, once across later visits", async () => {
  for (const type of ["pointerdown", "keydown", "wheel", "click"]) {
    const { open, beacons, values } = counterFixture();
    const page = open();
    assert.equal(beacons.length, 0);
    await page.fire("scroll"); // Browser-restored scroll positions can fire trusted scroll events.
    await page.fire("mousemove");
    await page.fire(type, false);
    page.doc.visibilityState = "hidden";
    await page.fire(type);
    page.doc.visibilityState = "visible";
    assert.equal(values.size, 0);
    assert.equal(beacons.length, 0);
    await page.fire(type);
    assert.equal(page.listeners.size, 0);
    await page.fire("click");
    await open().fire(type);
    assert.equal(values.get(COUNTER_KEY), "attempted");
    assert.equal(beacons.length, 1);
    assert.match(beacons[0].url, /^https:\/\/github\.com\/ai-mindset\/ai-mindset\.github\.io\/releases\/download\/visitor-counter-interactive-v5\/browsers\.txt\?visit=\d+$/);
    assert.equal(beacons[0].init.mode, "no-cors");
    assert.equal(beacons[0].init.credentials, "omit");
    assert.equal(beacons[0].init.keepalive, true);
    assert.equal(beacons[0].init.referrerPolicy, "no-referrer");
  }
});

test("old markers stay intact and stale or uninitialized pages cannot claim the new period", async () => {
  const { open, beacons, values } = counterFixture();
  values.set("ai-mindset:daily-browser:v3", "2026-12-11");
  values.set("ai-mindset:lifetime-browser:v4", "attempted");
  for (const release of [null, "", "visitor-counter-lifetime-v4"]) await open(release).fire("click");
  assert.equal(beacons.length, 0);
  assert.equal(values.has(COUNTER_KEY), false);
  await open().fire("click");
  assert.equal(beacons.length, 1);
  assert.equal(values.get("ai-mindset:lifetime-browser:v4"), "attempted");
  assert.equal(values.get(COUNTER_KEY), "attempted");
});

test("mobile device names containing bot do not disqualify a browser", async () => {
  const { env, open, beacons } = counterFixture();
  env.navigator.userAgent = "Mozilla/5.0 (Linux; Android 12; CUBOT X50) AppleWebKit/537.36";
  await open().fire("pointerdown");
  assert.equal(beacons.length, 1);
});

test("previews, automation and blocked storage never send a beacon", async () => {
  for (const change of [
    env => env.location.origin = "https://localhost",
    env => env.location.origin = "http://ai-mindset.github.io",
    env => env.navigator.webdriver = true,
    env => env.navigator.userAgent = "Mozilla/5.0 HeadlessChrome/130.0",
    env => env.navigator.userAgent = "Mozilla/5.0 (compatible; Googlebot/2.1)",
    env => env.navigator.userAgent = "ExampleCrawler/1.0",
    env => env.navigator.userAgent = "ExampleBot/1.0",
    env => env.navigator.userAgent = "bingbot",
    env => env.indexedDB = undefined,
    env => {
      env.indexedDB = { open() { throw Error("blocked"); } };
    },
    env => Object.defineProperty(env, "localStorage", { get() { throw Error("blocked"); } }),
    env => env.localStorage.setItem = () => { throw Error("blocked"); },
    env => env.indexedDB = { open() {
      const request = {};
      queueMicrotask(() => request.onerror());
      return request;
    } },
  ]) {
    const { env, open, beacons, values } = counterFixture();
    change(env);
    await open().fire("pointerdown");
    assert.equal(beacons.length, 0);
    assert.equal(values.size, 0);
  }
});

test("delivery errors never release a claim, even with a stale localStorage view", async () => {
  for (const synchronous of [true, false]) {
    const db = counterDatabase();
    const a = counterFixture(db), b = counterFixture(db);
    const attempts = [];
    a.env.fetch = () => {
      attempts.push(a.values.get(COUNTER_KEY));
      if (synchronous) throw Error("fetch threw");
      return Promise.reject(Error("delivery unknown"));
    };
    await a.open().fire("click");
    await a.open().fire("click");
    await b.open().fire("click");
    assert.deepEqual(attempts, ["attempted"]);
    assert.equal(b.beacons.length, 0);
    assert.equal(db.claims.get(COUNTER_KEY), "attempted");
  }
});

test("only one tab sends after simultaneous claims with independent storage views", async () => {
  for (const locksAvailable of [true, false]) {
    const pending = [];
    const db = counterDatabase(commit => pending.push(commit));
    const a = counterFixture(db), b = counterFixture(db);
    if (locksAvailable) {
      const locks = { request: (_key, fn) => fn() };
      a.env.navigator.locks = b.env.navigator.locks = locks;
    }
    const page = a.open();
    const inputs = [page.fire("pointerdown"), page.fire("click"), b.open().fire("wheel")];
    await new Promise(setImmediate);
    assert.equal(pending.length, 2);
    assert.equal(a.beacons.length + b.beacons.length, 0);
    // Give the second tab the first commit. Both localStorage views started empty.
    for (const commit of pending.reverse()) commit();
    await Promise.all(inputs);
    assert.equal(db.closed, 2);
    assert.deepEqual([...db.claims], [[COUNTER_KEY, "attempted"]]);
    assert.equal(a.beacons.length, 0);
    assert.equal(b.beacons.length, 1);
    assert.equal(b.values.get(COUNTER_KEY), "attempted");
  }
});

test("a late abort cannot start delivery or leave a marker before a competing tab commits", async () => {
  const db = counterDatabase();
  const a = counterFixture(db), b = counterFixture(db);
  const before = [];
  db.beforeCommit = tx => {
    before.push([a.beacons.length + b.beacons.length, a.values.size + b.values.size]);
    if (before.length === 1) tx.abort();
  };
  await Promise.all([a.open().fire("click"), b.open().fire("click")]);
  assert.deepEqual(before, [[0, 0], [0, 0]]);
  assert.equal(a.beacons.length, 0);
  assert.equal(a.values.size, 0);
  assert.equal(b.beacons.length, 1);
  assert.equal(db.claims.get(COUNTER_KEY), "attempted");
  assert.equal(db.closed, db.opened);
});

test("visibility lost during commit releases only the unsent claim", async () => {
  const db = counterDatabase();
  const a = counterFixture(db), b = counterFixture(db);
  const page = a.open();
  db.beforeCommit = () => { page.doc.visibilityState = "hidden"; };
  await page.fire("click");
  assert.equal(a.beacons.length, 0);
  assert.equal(a.values.size, 0);
  assert.equal(db.claims.size, 0);
  await b.open().fire("click");
  assert.equal(b.beacons.length, 1);
  page.doc.visibilityState = "visible";
  await page.fire("click");
  assert.equal(a.beacons.length, 0);
});

test("repeat visits skip the database and a stale localStorage view cannot resend", async () => {
  const db = counterDatabase();
  const { open, values, beacons } = counterFixture(db);
  await open().fire("click");
  await open().fire("click");
  assert.equal(db.opened, 1);
  values.clear();
  await open().fire("click");
  assert.equal(db.opened, 2);
  assert.equal(db.closed, 2);
  assert.equal(beacons.length, 1);
});

test("a slow download does not hold a transaction or block another tab", async () => {
  const db = counterDatabase();
  const a = counterFixture(db), b = counterFixture(db);
  const { promise, resolve } = Promise.withResolvers();
  a.env.fetch = () => promise;
  const pending = a.open().fire("click");
  await new Promise(setImmediate);
  assert.equal(a.values.get(COUNTER_KEY), "attempted");
  assert.equal(db.closed, 1);
  await b.open().fire("click");
  assert.equal(b.beacons.length, 0);
  resolve();
  await pending;
});

test("an abandoned hidden page cannot exclude later pages or a visible competing tab", async () => {
  for (const concurrent of [true, false]) {
    const db = counterDatabase();
    const a = counterFixture(db), b = counterFixture(db);
    const hidden = a.open();
    const pending = hidden.fire("click");
    hidden.doc.visibilityState = "hidden";
    if (!concurrent) await pending;
    await Promise.all([pending, b.open().fire("keydown")]);
    assert.equal(a.beacons.length, 0);
    assert.equal(b.beacons.length, 1);
    // The old document can come back, but it no longer owns a claim.
    hidden.doc.visibilityState = "visible";
    await hidden.fire("wheel");
    assert.equal(a.beacons.length, 0);
    assert.equal(db.opened, db.closed);
  }
});

test("hidden pages wait for fresh visible input without reserving a count", async () => {
  const db = counterDatabase();
  const { open, beacons, values } = counterFixture(db);
  const page = open();
  const pending = page.fire("click");
  page.doc.visibilityState = "hidden";
  await pending;
  page.doc.visibilityState = "visible";
  assert.equal(beacons.length, 0);
  assert.equal(values.size, 0);
  assert.equal(db.claims.size, 0);
  await page.fire("wheel");
  assert.equal(beacons.length, 1);
});

test("a temporary storage write failure leaves the next page eligible", async () => {
  const db = counterDatabase();
  const { open, env, beacons, values } = counterFixture(db);
  const write = env.localStorage.setItem;
  env.localStorage.setItem = () => { throw Error("quota"); };
  await open().fire("click");
  assert.equal(beacons.length, 0);
  assert.equal(db.claims.size, 0);
  assert.equal(values.size, 0);
  env.localStorage.setItem = write;
  await open().fire("click");
  assert.equal(beacons.length, 1);
  assert.equal(db.closed, db.opened);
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
