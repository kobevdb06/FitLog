// Marks in the table of contents which part is being read.
(function () {
  "use strict";
  const toc = document.querySelector(".toc");
  const links = [...toc.querySelectorAll("a")];
  const parts = links.map((link) => document.getElementById(link.hash.slice(1)));
  let waiting = false;

  function mark() {
    waiting = false;
    const line = Math.min(160, innerHeight / 3);
    let now = 0;
    parts.forEach((part, i) => {
      if (part.offsetParent && part.getBoundingClientRect().top <= line) now = i;
    });
    // The last parts can be too short to ever reach the line.
    if (innerHeight + scrollY >= document.documentElement.scrollHeight - 2) {
      now = parts.length - 1;
    }
    if (links[now].hasAttribute("aria-current")) return;
    links.forEach((link, i) => {
      if (i === now) link.setAttribute("aria-current", "true");
      else link.removeAttribute("aria-current");
    });
    // Only the strip itself moves, never the page.
    const link = links[now];
    if (toc.scrollWidth > toc.clientWidth) {
      toc.scrollLeft = link.offsetLeft - (toc.clientWidth - link.offsetWidth) / 2;
    }
  }

  addEventListener("scroll", () => {
    if (!waiting) { waiting = true; requestAnimationFrame(mark); }
  }, { passive: true });
  mark();
})();
