const ROOT = "https://github.com/ai-mindset/ai-mindset.github.io/releases/download/";
const KEY = "ai-mindset:daily-browser:v3";

export function validWindow(window, day) {
  return window && /^\d{4}-\d{2}-\d{2}$/.test(window.first) &&
    /^\d{4}-\d{2}-\d{2}$/.test(window.last) && window.first <= day && day <= window.last;
}

export async function recordDailyBrowser({
  location = globalThis.location,
  fetcher = globalThis.fetch,
  now = () => new Date(),
  storage,
  locks = globalThis.navigator?.locks,
} = {}) {
  if (location?.hostname !== "ai-mindset.github.io" || location?.protocol !== "https:") return false;
  try {
    storage ??= globalThis.localStorage;
    const response = await fetcher("/counter/window.json", { cache: "no-store" });
    if (!response.ok) return false;
    const window = await response.json();
    const attempt = async () => {
      // Determine the day inside the lock, including when a tab waits across midnight.
      const instant = now();
      const day = instant.toISOString().slice(0, 10);
      if (!validWindow(window, day) || storage.getItem(KEY) === day) return false;
      // Opaque GitHub responses cannot acknowledge a visit. Never retry this day.
      storage.setItem(KEY, day);
      await fetcher(`${ROOT}visitor-counter-daily-v3-${day.slice(0, 4)}/${day}.txt?visit=${instant.getTime()}`, {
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
  const start = () => void recordDailyBrowser();
  if (document.readyState === "loading") document.addEventListener("DOMContentLoaded", start, { once: true });
  else start();
}
