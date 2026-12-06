// Two small things shared by every page: where the page is, and which theme it is in.

const root = document.documentElement;
const mark = () => root.classList.toggle("at-top", scrollY === 0);
addEventListener("scroll", mark, { passive: true });
mark();

const KEY = "moongraph-theme";
const nav = performance.getEntriesByType?.("navigation")?.[0];
if (nav && nav.type === "reload") {
  try { sessionStorage.removeItem(KEY); } catch {}
}

const media = matchMedia?.("(prefers-color-scheme: light)");
const systemTheme = () => (media?.matches ? "light" : "dark");

function applyTheme(theme) {
  root.dataset.theme = theme;
  for (const button of document.querySelectorAll("[data-theme-toggle]")) {
    button.setAttribute("aria-label", theme === "dark" ? "Switch to the light theme" : "Switch to the dark theme");
  }
}

let stored = null;
try { stored = sessionStorage.getItem(KEY); } catch {}
applyTheme(stored === "light" || stored === "dark" ? stored : systemTheme());

media?.addEventListener?.("change", () => {
  let override = null;
  try { override = sessionStorage.getItem(KEY); } catch {}
  if (!override) applyTheme(systemTheme());
});

for (const button of document.querySelectorAll("[data-theme-toggle]")) {
  button.addEventListener("click", () => {
    const next = root.dataset.theme === "dark" ? "light" : "dark";
    applyTheme(next);
    try { sessionStorage.setItem(KEY, next); } catch {}
  });
}
