"use strict";

const menuButton = document.querySelector("#menu-button");
const topics = document.querySelector("#topics");
menuButton.addEventListener("click", () => {
  const open = topics.classList.toggle("open");
  menuButton.setAttribute("aria-expanded", String(open));
});

const dialog = document.querySelector("#search");
const query = document.querySelector("#query");
const results = document.querySelector("#results");
const statusLine = document.querySelector("#search-status");
function normalize(value) {
  return value.normalize("NFKD").replace(/\p{M}/gu, "").toLowerCase()
    .replace(/[^\p{L}\p{N}]+/gu, " ").trim();
}

const entries = window.guideIndex.map(([title, href, group, body]) => {
  const name = normalize(title);
  return { title, href, group, name, words: name.split(" "), text: normalize(group + " " + body) };
});

function rank(entry, phrase, words) {
  if (entry.name === phrase) return 100;
  if (entry.name.startsWith(phrase)) return 80;
  if (entry.name.includes(phrase)) return 64;
  if (words.every(word => entry.words.some(part => part.startsWith(word)))) return 50;
  if (entry.text.includes(phrase)) return 20;
  if (words.every(word => entry.name.includes(word) || entry.text.includes(word))) return 10;
  return 0;
}

function updateResults() {
  const phrase = normalize(query.value);
  results.replaceChildren();
  if (!phrase) {
    statusLine.textContent = "Search by move, passive, trainer, place, or game mechanic.";
    return;
  }
  const words = phrase.split(" ");
  const matches = entries.map(entry => ({ entry, score: rank(entry, phrase, words) }))
    .filter(match => match.score).sort((a, b) => b.score - a.score);
  const visible = matches.slice(0, 24);
  statusLine.textContent = matches.length === 0 ? "No matches. Try a shorter name or a different spelling."
    : matches.length > visible.length ? `Showing ${visible.length} of ${matches.length} matches.`
    : `${matches.length} ${matches.length === 1 ? "match" : "matches"}`;
  for (const {entry} of visible) {
    const row = document.createElement("li");
    const link = document.createElement("a");
    const category = document.createElement("small");
    link.href = entry.href;
    link.textContent = entry.title;
    category.textContent = entry.group;
    link.append(category);
    row.append(link);
    results.append(row);
  }
}

function openSearch() {
  if (!dialog.open) dialog.showModal();
  query.focus();
  query.select();
  updateResults();
}
document.querySelector("#search-button").addEventListener("click", openSearch);
document.querySelector("#close-search").addEventListener("click", () => dialog.close());
dialog.addEventListener("click", event => { if (event.target === dialog || event.target.closest("#results a")) dialog.close(); });
query.addEventListener("input", updateResults);
dialog.addEventListener("keydown", event => {
  if (event.key === "Escape") {
    event.preventDefault();
    dialog.close();
    return;
  }
  const links = Array.from(results.querySelectorAll("a"));
  if (!links.length) return;
  const index = links.indexOf(document.activeElement);
  if (event.key === "ArrowDown" || event.key === "ArrowUp") {
    event.preventDefault();
    const next = index + (event.key === "ArrowDown" ? 1 : -1);
    if (next < 0) query.focus();
    else links[Math.min(next, links.length - 1)].focus();
  } else if (event.key === "Enter" && document.activeElement === query) {
    event.preventDefault();
    links[0].click();
  }
});
document.addEventListener("keydown", event => {
  if (event.key === "/" && !dialog.open && !event.metaKey && !event.ctrlKey && !event.altKey &&
      !event.target.closest("input, textarea, [contenteditable=true]")) {
    event.preventDefault();
    openSearch();
  }
});
