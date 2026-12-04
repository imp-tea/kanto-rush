"""Build the player guide from its Markdown sources. Run from any directory."""

import hashlib
import json
import os
import re
import shutil
import subprocess
from html import escape
from pathlib import Path
from string import Template
from urllib.parse import quote, unquote, urlsplit

import markdown
from bs4 import BeautifulSoup
from playwright.sync_api import sync_playwright


SITE = Path(__file__).resolve().parent
ROOT = SITE.parents[1]
GUIDE = SITE.parent / "guide"
OUT = ROOT / "build" / "guide-site"
CACHE = ROOT / "build" / "guide-tools"
NAV = {
    "Getting started": {"README": "Guide home", "battle": "First field battles", "combat-lab": "Combat Lab", "controls": "Controls and settings"},
    "Battles and your team": {"moves": "Field moves", "passives": "Passive abilities", "terrain": "Battlefield terrain",
                             "items": "Items and equipment", "opponents": "Opponent AI"},
    "Exploring Kanto": {"bosses": "Gym leaders and bosses", "maps": "Edited maps", "encounters": "Wild encounters",
                        "quests": "People and quests", "safari": "Safari Zone", "travel": "Flight and badges"},
    "Contributing": {"requesting-changes": "Designing changes"},
}
NAMES = {key: name for group in NAV.values() for key, name in group.items()}
MERMAID_URL = "https://cdn.jsdelivr.net/npm/mermaid@11.15.0/dist/mermaid.min.js"
MERMAID_SHA = "70137e77bb273bb2ef972b86e8b0400cca8be53cb25bfc45911a186dc98665de"


def filename(key):
    return ("index" if key == "README" else key) + ".html"


def slug(text, separator="-"):
    return re.sub(r"[^\w -]", "", text.lower()).strip().replace(" ", separator)


def github_link(target, repo_url, revision, fragment=""):
    kind = "tree" if target.is_dir() else "blob"
    path = quote(target.relative_to(ROOT).as_posix())
    return f"{repo_url}/{kind}/{revision}/{path}" + (f"#{fragment}" if fragment else "")


def navigation(current):
    sections = []
    for group, entries in NAV.items():
        links = []
        for key, name in entries.items():
            state = ' aria-current="page"' if key == current else ""
            links.append(f'<li><a href="{filename(key)}"{state}>{escape(name)}</a></li>')
        sections.append(f'<section><h2>{escape(group)}</h2><ul>{"".join(links)}</ul></section>')
    return "".join(sections)


def read_article(key, repo_url, revision):
    src = (GUIDE / f"{key}.md").read_text(encoding="utf-8")
    body = BeautifulSoup(markdown.markdown(src, extensions=["tables", "fenced_code", "sane_lists", "toc"],
        extension_configs={"toc": {"slugify": slug}}), "html.parser")
    for paragraph in body.find_all("p"):
        first = paragraph.find("a")
        if first and first.get("href") == "README.md" and first.get_text(strip=True) == "Player guide":
            paragraph.decompose()
            break
    for a in body.select("a[name]"):
        a["id"] = a.attrs.pop("name")
    for a in body.select("a[href]"):
        url = urlsplit(a["href"])
        if url.scheme or url.netloc or not url.path:
            continue
        path = (GUIDE / unquote(url.path)).resolve()
        if not path.exists() or not path.is_relative_to(ROOT):
            raise ValueError(f"Broken repository link in {key}: {a['href']}")
        if path.parent == GUIDE and path.stem in NAMES and path.suffix == ".md":
            a["href"] = filename(path.stem) + ("#" + url.fragment if url.fragment else "")
        else:
            a["href"] = github_link(path, repo_url, revision, url.fragment)
    return body


def search_entries(key, body):
    """Use row-level links for catalogs and heading links for prose."""
    page = filename(key)
    title = body.h1.get_text(strip=True)
    result = [[title, page, "Player guide", body.p.get_text(" ", strip=True)]]
    section = title
    current = result[0]
    for element in body.find_all(["h2", "h3", "tr", "p", "li"]):
        txt = element.get_text(" ", strip=True)
        if element.name in ("h2", "h3"):
            section = txt
            current = [section, page + "#" + element["id"], NAMES[key], ""]
            result.append(current)
        elif element.name == "tr" and element.td:
            anchor = element.find(id=True)
            if anchor and anchor["id"].startswith(("move-", "passive-")):
                name = element.td.get_text(" ", strip=True)
                href = "#" + anchor["id"]
                if not element.td.find("a", href=href):
                    link = body.new_tag("a", href=href)
                    link.string = name
                    element.td.clear()
                    element.td["id"] = anchor["id"]
                    element.td.append(link)
                result.append([name, page + href, NAMES[key] + " · " + section, txt[len(name):].strip()])
            else:
                current[3] += " " + txt
        elif element.name in ("p", "li") and not element.find(["ul","ol"]):
            current[3] += " " + txt
    return result


def diagrams(articles):
    graphs = [(key, i, block) for key, doc in articles.items()
              for i, block in enumerate(doc.select("pre > code.language-mermaid"), 1)]
    if not graphs:
        return
    CACHE.mkdir(parents=True, exist_ok=True)
    bundle = CACHE / "mermaid.min.js"
    if not bundle.exists() or hashlib.sha256(bundle.read_bytes()).hexdigest() != MERMAID_SHA:
        subprocess.run(["curl", "--fail", "--location", "--silent", "--show-error", "--retry", "2",
                        MERMAID_URL, "--output", str(bundle)], check=True)
    if hashlib.sha256(bundle.read_bytes()).hexdigest() != MERMAID_SHA:
        raise ValueError("Mermaid download failed its integrity check")
    with sync_playwright() as playwright:
        browser = playwright.chromium.launch(executable_path=os.getenv("GUIDE_CHROMIUM") or None)
        page = browser.new_page()
        page.set_content('<meta charset="utf-8"><main></main>')
        page.add_script_tag(path=str(bundle))
        # SVG images are standalone, so bake the guide's palette and type into them.
        page.add_style_tag(path=str(SITE / "guide.css"))
        page.evaluate("""() => {
            const style = getComputedStyle(document.documentElement);
            const token = name => style.getPropertyValue(name).trim();
            mermaid.initialize({
                startOnLoad: false, theme: "base", securityLevel: "strict",
                flowchart: {htmlLabels: false, useMaxWidth: false},
                themeVariables: {
                    darkMode: true, background: token("--paper"), fontFamily: token("--mono"),
                    primaryColor: token("--raised"), primaryTextColor: token("--ink"),
                    primaryBorderColor: token("--purple"), lineColor: token("--cyan"),
                    edgeLabelBackground: token("--panel"), textColor: token("--ink"),
                },
            });
        }""")
        for key, i, block in graphs:
            name = f"{key}-diagram-{i}"
            svg = page.evaluate("async ([id, source]) => (await mermaid.render(id, source)).svg",
                                [name, block.get_text()])
            (OUT / (name + ".svg")).write_text(svg, encoding="utf-8")
            heading = block.find_previous(["h2", "h3"]).get_text(" ", strip=True)
            img = articles[key].new_tag("img", src=name + ".svg", alt=heading + " flowchart")
            img["class"] = "diagram"
            block.parent.replace_with(img)
        browser.close()


def home_cards(doc):
    for table in doc.find_all("table"):
        group = doc.new_tag("ul", attrs={"class": "topic-cards"})
        for row in table.select("tbody tr"):
            desc, destination = row.find_all("td", recursive=False)
            link = destination.a.extract()
            card = doc.new_tag("li")
            detail = doc.new_tag("span")
            detail.string = desc.get_text(" ", strip=True)
            link.append(detail)
            card.append(link)
            group.append(card)
        table.replace_with(group)


def main():
    if {p.stem for p in GUIDE.glob("*.md")} != set(NAMES):
        raise ValueError("Every guide page must have an entry in the navigation")
    revision = os.getenv("GITHUB_SHA") or subprocess.check_output(
        ["git", "-C", str(ROOT), "rev-parse", "HEAD"], text=True).strip()
    repo = "https://github.com/" + os.getenv("GITHUB_REPOSITORY", "imp-tea/kanto-rush")
    articles = {key: read_article(key, repo, revision) for key in NAMES}
    OUT.mkdir(parents=True, exist_ok=True)
    diagrams(articles)
    template = Template((SITE / "layout.html").read_text(encoding="utf-8"))
    index = []
    anchors = {}
    local_links = []
    for key, doc in articles.items():
        index.extend(search_entries(key, doc))
        title = doc.h1.get_text(" ", strip=True)
        desc = doc.p.get_text(" ", strip=True)
        if key == "README":
            home_cards(doc)
        for table in doc.find_all("table"):
            table.wrap(doc.new_tag("div", attrs={"class": "table-scroll", "tabindex": "0",
                       "role": "region", "aria-label": table.find_previous(["h1","h2","h3"]).get_text(strip=True)}))
        toc = "".join(f'<li><a href="#{escape(h["id"])}">{escape(h.get_text(" ", strip=True))}</a></li>'
                      for h in doc.select("h2"))
        for h in doc.select("h2, h3"):
            link = doc.new_tag("a", href="#" + h["id"], attrs={"class": "heading-link", "aria-label": "Link to " + h.get_text(strip=True)})
            link.string = "#"
            h.append(link)
        body = template.substitute(title=escape(title), description=escape(desc[:200], quote=True),
            nav=navigation(key), toc=toc, content=str(doc), home=" home" if key == "README" else "",
            section=escape(next(g for g, entries in NAV.items() if key in entries)), page=escape(NAMES[key]),
            source=escape(github_link(GUIDE / (key + ".md"), repo, revision)))
        file = filename(key)
        (OUT / file).write_text(body, encoding="utf-8")
        rendered = BeautifulSoup(body, "html.parser")
        ids = [tag["id"] for tag in rendered.select("[id]")]
        if len(ids) != len(set(ids)):
            raise ValueError(f"Duplicate HTML ID in {file}")
        anchors[file] = set(ids)
        for link in rendered.select("a[href]"):
            url = urlsplit(link["href"])
            if not url.scheme and not url.netloc:
                local_links.append((file, url.path or file, url.fragment))
    for source, dest, fragment in local_links:
        if dest not in anchors or fragment and unquote(fragment) not in anchors[dest]:
            raise ValueError(f"Broken guide link in {source}: {dest}#{fragment}")
    (OUT / "search-index.js").write_text("window.guideIndex=" + json.dumps(index, ensure_ascii=False,
        separators=(",", ":")) + ";\n", encoding="utf-8")
    for asset in ("guide.css", "guide.js"):
        shutil.copyfile(SITE / asset, OUT / asset)
    print(f"Built {len(articles)} pages and {len(index)} search entries in {OUT}")


if __name__ == "__main__":
    main()
