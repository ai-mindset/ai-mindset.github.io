const ROOT = "https://github.com/ai-mindset/ai-mindset.github.io/releases/download/";
const RELEASE = "visitor-counter-interactive-v5";
const KEY = "ai-mindset:interactive-browser:v5";
const INPUTS = ["pointerdown", "keydown", "click", "wheel"];
const AUTOMATION = /\b(?:bot|googlebot|bingbot|duckduckbot|yandexbot|gptbot|slurp)\b|bot\/\d|crawler|spider|headless|lighthouse|linkpreview|facebookexternalhit/i;

// A successful insert is still provisional. Only transaction completion
// authorizes delivery, even if another tab has a stale localStorage view.
async function recordBrowser(env, visible) {
  const db = await new Promise((resolve, reject) => {
    const open = env.indexedDB.open(KEY, 1);
    open.onupgradeneeded = () => open.result.createObjectStore("claims");
    open.onsuccess = () => resolve(open.result);
    open.onerror = () => reject(open.error);
  });
  try {
    const committed = await new Promise(resolve => {
      const tx = db.transaction("claims", "readwrite");
      tx.onabort = () => resolve(false);
      tx.oncomplete = () => resolve(true);
      const claim = tx.objectStore("claims").add("attempted", KEY);
      claim.onsuccess = () => {
        if (!visible()) tx.abort();
      };
    });
    if (!committed) return;

    // Release only a committed claim for which delivery never started.
    if (!visible() || !saveMarker(env)) {
      await new Promise((resolve, reject) => {
        const tx = db.transaction("claims", "readwrite");
        tx.onabort = () => reject(tx.error);
        tx.oncomplete = () => resolve();
        tx.objectStore("claims").delete(KEY);
      });
      return;
    }
    void sendBeacon(env);
  } finally {
    db.close();
  }
}

function saveMarker(env) {
  try {
    env.localStorage.setItem(KEY, "attempted");
    return true;
  } catch {
    return false;
  }
}

async function sendBeacon(env) {
  try {
    await env.fetch(`${ROOT}${RELEASE}/browsers.txt?visit=${Date.now()}`, {
      mode: "no-cors", credentials: "omit", cache: "no-store",
      keepalive: true, referrerPolicy: "no-referrer",
    });
  } catch {
    // Delivery is opaque. Never roll back or retry a started request.
  }
}

export function initializeCounter(doc = document, env = window) {
  if (env.location.origin !== "https://ai-mindset.github.io") return;
  const { webdriver, userAgent } = env.navigator;
  if (webdriver || AUTOMATION.test(userAgent)) return;
  if (doc.querySelector("[data-visitor-counter]")?.dataset.visitorCounter !== RELEASE) return;

  function listen() {
    for (const type of INPUTS) doc.addEventListener(type, onInput, { capture: true, passive: true });
  }

  async function onInput(event) {
    if (!event.isTrusted || doc.visibilityState !== "visible") return;
    for (const type of INPUTS) doc.removeEventListener(type, onInput, true);
    let hidden = false;
    try {
      // Skip opening the database on repeat visits.
      if (env.localStorage.getItem(KEY) === "attempted" || !env.indexedDB) return;
      await recordBrowser(env, () => {
        hidden = doc.visibilityState !== "visible";
        return !hidden;
      });
    } catch {
      // Storage is unavailable. Never fall back to an uncoordinated request.
    } finally {
      if (hidden) listen();
    }
  }

  listen();
}

if (typeof document !== "undefined") initializeCounter();
