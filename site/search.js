// Optional enhancement: filter Odin-generated cards without rebuilding the page.
export function matchesSearch(text, query) {
  const terms = query.toLowerCase().match(/"[^"]+"|\S+/g) || [];
  const plain = text.toLowerCase().replace(/\s+/g, " ");
  return terms.every(term => plain.includes(term.replace(/^"|"$/g, "").replace(/\s+/g, " ")));
}

export function initializeSearch(doc = document, fetcher = fetch) {
  const controls = doc.querySelector("[data-search]");
  if (!controls) return;
  const form = controls.querySelector("form");
  const input = controls.querySelector("input");
  const status = controls.querySelector('[role="status"]');
  const cards = [...doc.querySelectorAll("[data-post-url]")];
  let index, revision = 0;
  const showAll = () => cards.forEach(card => card.hidden = false);
  async function update() {
    const request = ++revision;
    const query = input.value.trim();
    if (!query) { showAll(); status.textContent = ""; return; }
    status.textContent = "Searching…";
    try {
      index ||= fetcher("/search-index.json").then(async response => {
        if (!response.ok) throw Error("Search unavailable");
        const data = await response.json();
        if (!data || cards.some(card => typeof data[card.dataset.postUrl] !== "string")) {
          throw Error("Incomplete search index");
        }
        return data;
      });
      const data = await index;
      if (request !== revision) return;
      let count = 0;
      for (const card of cards) {
        card.hidden = !matchesSearch(data[card.dataset.postUrl], query);
        if (!card.hidden) count++;
      }
      status.textContent = `${count} of ${cards.length} posts match.`;
    } catch {
      index = undefined;
      if (request !== revision) return;
      showAll();
      status.textContent = "Search unavailable. Browse by tag or date, or use your browser’s Find.";
    }
  }
  form.addEventListener("submit", event => event.preventDefault());
  form.addEventListener("reset", () => { input.value = ""; void update(); input.focus(); });
  input.addEventListener("input", update);
  // History restoration can happen after the event, without an input event.
  const restore = () => setTimeout(update, 0);
  doc.defaultView?.addEventListener("pageshow", restore);
  doc.defaultView?.addEventListener("popstate", restore);
  controls.hidden = false;
  void update();
}

if (typeof document !== "undefined") initializeSearch();
