// Collision handling adapted from gingerBill's stackSidenotes footer script.
// Narrow screens expand the same notes beside their references instead.
export function stackSidenotes(boxes, styleFor = getComputedStyle) {
  for (const box of boxes) box.style.marginTop = "";
  let bottom = -Infinity;
  for (const box of boxes) {
    const rect = box.getBoundingClientRect();
    if (rect.height === 0) continue;
    const shift = Math.max(0, bottom - rect.top);
    if (shift > 0) box.style.marginTop = `${shift}px`;
    bottom = rect.bottom + shift + parseFloat(styleFor(box).fontSize) / 2;
  }
}

export function initializeSidenotes(doc = document, env = window) {
  const main = doc.querySelector(".post-content");
  if (!main) return;
  const boxes = [...main.querySelectorAll(".sidenote")];
  if (!boxes.length) return;
  const wide = env.matchMedia("(min-width: 1320px)");
  const references = new Map();
  for (const [index, box] of boxes.entries()) {
    box.id = `sidenote-group-${index + 1}`;
    references.set(box, []);
  }
  for (const link of main.querySelectorAll(".sidenote-number")) {
    const target = doc.getElementById(link.getAttribute("href").slice(1));
    const box = target?.closest(".sidenote");
    if (!box) continue;
    references.get(box).push(link);
    link.setAttribute("aria-controls", box.id);
    link.addEventListener("click", event => {
      if (wide.matches) return;
      event.preventDefault();
      const open = !box.classList.contains("is-open");
      for (const other of boxes) setOpen(other, other === box && open);
      if (open) box.scrollIntoView({ block: "nearest" });
    });
  }
  function setOpen(box, open) {
    box.classList.toggle("is-open", open);
    for (const link of references.get(box)) link.setAttribute("aria-expanded", String(wide.matches || open));
  }
  function revealFragment() {
    let fragment;
    try { fragment = decodeURIComponent(env.location.hash.slice(1)); } catch { return; }
    const target = doc.getElementById(fragment);
    const box = target?.closest(".sidenote");
    if (box && references.has(box)) setOpen(box, true);
  }
  doc.addEventListener("click", event => {
    if (!event.target.closest(".sidenote, .sidenote-number")) {
      for (const box of boxes) setOpen(box, false);
    }
  });
  doc.addEventListener("keydown", event => {
    if (event.key !== "Escape" || wide.matches) return;
    for (const box of boxes) {
      if (!box.classList.contains("is-open")) continue;
      setOpen(box, false);
      references.get(box)[0]?.focus({ preventScroll: true });
      event.preventDefault();
    }
  });
  let queued = false;
  function queue() {
    if (queued) return;
    queued = true;
    env.requestAnimationFrame(() => {
      queued = false;
      for (const box of boxes) setOpen(box, box.classList.contains("is-open"));
      if (wide.matches) stackSidenotes(boxes, box => env.getComputedStyle(box));
      else for (const box of boxes) box.style.marginTop = "";
    });
  }
  for (const box of boxes) setOpen(box, false);
  revealFragment();
  doc.documentElement.classList.add("sidenotes-ready");
  new env.MutationObserver(queue).observe(main, { childList: true, subtree: true });
  main.addEventListener("load", queue, true);
  env.addEventListener("resize", queue);
  env.addEventListener("hashchange", revealFragment);
  doc.fonts?.ready.then(queue);
  queue();
}

if (typeof document !== "undefined") initializeSidenotes();
