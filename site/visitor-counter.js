const ROOT = "https://github.com/ai-mindset/ai-mindset.github.io/releases/download/";
const KEY = "ai-mindset:lifetime-browser:v4";

export async function recordBrowser({
  location = globalThis.location,
  fetcher = globalThis.fetch,
  now = () => new Date(),
  storage,
  locks = globalThis.navigator?.locks,
} = {}) {
  if (location?.hostname !== "ai-mindset.github.io" || location?.protocol !== "https:") return false;
  try {
    storage ??= globalThis.localStorage;
    const attempt = async () => {
      if (storage.getItem(KEY) === "attempted") return false;
      // An initialized snapshot confirms the permanent beacon was provisioned.
      const response = await fetcher("/counter/visitors.json", { cache: "no-store" });
      if (!response.ok) return false;
      const snapshot = await response.json();
      if (!snapshot || !/^\d{4}-\d{2}-\d{2}$/.test(snapshot.since) ||
          !Number.isSafeInteger(snapshot.total) || snapshot.total < 0) return false;
      // Recheck after the asynchronous read, also for browsers without Web Locks.
      if (storage.getItem(KEY) === "attempted") return false;
      const instant = now();
      // Opaque responses cannot acknowledge an increment. Never retry an attempt.
      storage.setItem(KEY, "attempted");
      await fetcher(`${ROOT}visitor-counter-lifetime-v4/browsers.txt?visit=${instant.getTime()}`, {
        mode: "no-cors", credentials: "omit", cache: "no-store",
        keepalive: true, referrerPolicy: "no-referrer",
      });
      return true;
    };
    return locks ? await locks.request(KEY, attempt) : await attempt();
  } catch {
    return false;
  }
}

if (typeof document !== "undefined") {
  const start = () => void recordBrowser();
  if (document.readyState === "loading") document.addEventListener("DOMContentLoaded", start, { once: true });
  else start();
}
