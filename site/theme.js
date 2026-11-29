// Runs in <head> before styles and first paint. An absent/invalid choice is dark.
try {
  document.documentElement.classList.toggle("dark-theme", localStorage.getItem("theme") !== "light");
} catch { /* The HTML already defaults to dark. */ }

document.addEventListener("DOMContentLoaded", () => {
  const button = document.querySelector("[data-theme-toggle]");
  if (!button) return;
  const root = document.documentElement;
  const sync = () => button.setAttribute("aria-pressed", String(root.classList.contains("dark-theme")));
  sync();
  button.hidden = false;
  button.addEventListener("click", () => {
    root.classList.toggle("dark-theme");
    sync();
    try { localStorage.setItem("theme", root.classList.contains("dark-theme") ? "dark" : "light"); }
    catch { /* Keep the choice for this page. */ }
  });
});
