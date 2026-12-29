#!/usr/bin/env python3
"""Convert the course Markdown sources to PDF.

Pipeline: collect files -> check -> render Mermaid (mmdc) -> HTML (Pandoc)
-> PDF (WeasyPrint). Only the Python standard library is required; the three
external programs are called as subprocesses.
"""

from __future__ import annotations

import argparse
import hashlib
import html
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import urllib.parse
from concurrent.futures import ThreadPoolExecutor
from dataclasses import dataclass, field
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TOOLS = ROOT / "tools"
BUILD = ROOT / "build"
CACHE = BUILD / "diagrams"
STYLE = TOOLS / "style"

PANDOC_FORMAT = (
    "markdown-tex_math_dollars-raw_tex-latex_macros-citations-subscript"
    "-superscript-example_lists-yaml_metadata_block-implicit_figures"
    "-strikeout-fancy_lists-definition_lists-line_blocks"
    "+lists_without_preceding_blankline+pipe_tables+autolink_bare_uris"
)

FENCE = re.compile(r"^(\s*)(`{3,}|~{3,})\s*([^\s`{]*)")
HEADING = re.compile(r"^(#{1,6})\s+(.+?)\s*#*\s*$")
CAPTION = re.compile(r"^\*Figure ([DI]\d+\.\d+)\. (.+?)\*\s*$")
LINK = re.compile(r"(!?)\[((?:[^\[\]]|\[[^\]]*\])*)\]\(\s*<?([^)\s>]+)>?(\s+\"[^\"]*\")?\s*\)")
INCLUDE = re.compile(r"^\{\{diagram (D\d+\.\d+)\}\}\s*$")
CALLOUTS = {
    "Note": "note",
    "Warning": "warning",
    "Legacy LTS (5.0)": "legacy",
    "Next release (6.1)": "next",
    "Trainer": "trainer",
}


class ConversionError(Exception):
    """A problem in the sources or in an external program."""


@dataclass
class Diagram:
    ident: str | None
    title: str
    source: str
    path: Path
    line: int

    @property
    def digest(self) -> str:
        config = (STYLE / "mermaid.json").read_bytes()
        return hashlib.sha256(config + self.source.encode()).hexdigest()[:20]

    @property
    def png(self) -> Path:
        return CACHE / f"{self.digest}.png"


@dataclass
class Document:
    path: Path
    lines: list[str]
    in_code: list[bool] = field(default_factory=list)
    headings: list[tuple[int, int, str, str]] = field(default_factory=list)
    diagrams: list[Diagram] = field(default_factory=list)
    captions: list[tuple[int, str]] = field(default_factory=list)

    @property
    def key(self) -> str:
        """Identifier prefix, unique in the repository."""
        rel = self.path.relative_to(ROOT) if self.path.is_relative_to(ROOT) else self.path
        return re.sub(r"[^a-z0-9]+", "-", str(rel.with_suffix("")).lower()).strip("-")

    @property
    def slugs(self) -> set[str]:
        return {h[3] for h in self.headings}


def github_slug(text: str) -> str:
    text = re.sub(r"\[([^\]]*)\]\([^)]*\)", r"\1", text)
    text = re.sub(r"[^\w\- ]", "", text.lower().replace("`", ""))
    return text.strip().replace(" ", "-")


def load(path: Path) -> Document:
    """Read a file and index its code blocks, headings, diagrams, and captions."""
    doc = Document(path, path.read_text(encoding="utf-8").splitlines())
    fence = None
    language = ""
    start = 0
    seen: dict[str, int] = {}
    for number, line in enumerate(doc.lines):
        match = FENCE.match(line)
        if fence:
            doc.in_code.append(True)
            closing = line.strip()
            if match and closing[0] == fence[0] and set(closing) == {fence[0]} and len(closing) >= len(fence):
                if language == "mermaid":
                    source = "\n".join(doc.lines[start + 1 : number]) + "\n"
                    doc.diagrams.append(Diagram(None, "", source, path, start))
                fence = None
            continue
        if match:
            fence, language, start = match.group(2), match.group(3), number
            doc.in_code.append(True)
            continue
        doc.in_code.append(False)
        if match := HEADING.match(line):
            slug = github_slug(match.group(2))
            count = seen.get(slug, 0)
            seen[slug] = count + 1
            if count:
                slug = f"{slug}-{count}"
            doc.headings.append((number, len(match.group(1)), match.group(2), slug))
        elif match := CAPTION.match(line):
            doc.captions.append((number, match.group(1)))
            # A caption names the Mermaid block that ends just above it.
            previous = number - 1
            while previous >= 0 and not doc.lines[previous].strip():
                previous -= 1
            if doc.diagrams and previous >= 0 and doc.in_code[previous]:
                diagram = doc.diagrams[-1]
                if diagram.ident is None and diagram.line < previous:
                    diagram.ident, diagram.title = match.group(1), match.group(2)
    if fence:
        raise ConversionError(f"{path}:{start + 1}: code block is never closed")
    return doc


# --- Collection -------------------------------------------------------------


def book_files(part: int | None = None) -> list[Path]:
    book = ROOT / "book"
    if part is not None:
        folders = sorted(book.glob(f"part-{part:02d}-*"))
        if not folders:
            raise ConversionError(f"no folder for part {part}")
        return sorted(folders[0].glob("*.md"))
    files = [p for p in [book / "00-front-matter.md"] if p.exists()]
    for folder in sorted(book.glob("part-*")):
        files += sorted(folder.glob("*.md"))
    return files + sorted((book / "appendices").glob("*.md"))


def deck_files(part: int | None = None) -> list[Path]:
    pattern = "*.md" if part is None else f"part-{part:02d}*.md"
    return sorted((ROOT / "presentation").glob(pattern))


def lab_files(solutions: bool = True) -> list[Path]:
    files = [p for p in [ROOT / "labs" / "README.md"] if p.exists()]
    for folder in sorted((ROOT / "labs").glob("lab-*")):
        files.append(folder / "README.md")
        if solutions and (folder / "solution" / "README.md").exists():
            files.append(folder / "solution" / "README.md")
    return files


# --- Checks -----------------------------------------------------------------


def visible_links(line: str):
    """Yield the links of a line, ignoring inline code."""
    masked = re.sub(r"(`+)(?!`).*?(?<!`)\1(?!`)", lambda m: "\0" * len(m.group(0)), line)
    for match in LINK.finditer(masked):
        yield match


def check_document(doc: Document, loaded: dict[Path, Document]) -> list[str]:
    errors = []
    where = doc.path.relative_to(ROOT) if doc.path.is_relative_to(ROOT) else doc.path
    titles = [h for h in doc.headings if h[1] == 1]
    if len(titles) != 1:
        errors.append(f"{where}: expected one H1 title, found {len(titles)}")
    for number, line in enumerate(doc.lines):
        if doc.in_code[number]:
            fence = FENCE.match(line)
            opening = fence and (number == 0 or not doc.in_code[number - 1])
            if opening and not fence.group(3):
                errors.append(f"{where}:{number + 1}: code block has no language")
            continue
        for match in visible_links(line):
            target = match.group(3)
            if re.match(r"[a-z][a-z0-9+.-]*:", target):
                continue
            name, _, fragment = target.partition("#")
            other = (doc.path.parent / urllib.parse.unquote(name)).resolve() if name else doc.path
            if not other.exists():
                errors.append(f"{where}:{number + 1}: broken link: {target}")
            elif fragment and other.suffix == ".md":
                if other not in loaded:
                    loaded[other] = load(other)
                if fragment not in loaded[other].slugs:
                    errors.append(f"{where}:{number + 1}: unknown anchor: {target}")
    for diagram in doc.diagrams:
        if diagram.ident is None and "book" in doc.path.parts:
            errors.append(f"{where}:{diagram.line + 1}: diagram has no '*Figure D<n>.<m>. Title.*' caption")
    return errors


def outline_ids() -> tuple[set[str], dict[int, list[str]]]:
    """Read the figure identifiers and section numbers promised in README.md."""
    text = (ROOT / "README.md").read_text(encoding="utf-8")
    outline = text.split("## 5. Detailed outline", 1)[1].split("## 6. Labs", 1)[0]
    outline = outline.split("### Part I:", 1)[1]
    figures = set(re.findall(r"\b([DI]\d+\.\d+)\b", outline))
    sections: dict[int, list[str]] = {}
    for chapter, section in re.findall(r"^- (\d+)\.(\d+) ", outline, re.M):
        sections.setdefault(int(chapter), []).append(f"{chapter}.{section}")
    return figures, sections


def check_book(docs: list[Document]) -> list[str]:
    """Compare the whole book with the outline."""
    errors = []
    figures: dict[str, Path] = {}
    chapters: dict[int, Document] = {}
    for doc in docs:
        match = re.match(r"(\d\d)-", doc.path.name)
        chapter = int(match.group(1)) if match and doc.path.parent.name.startswith("part-") else 0
        if chapter:
            chapters[chapter] = doc
        for number, ident in doc.captions:
            if ident in figures:
                errors.append(f"{doc.path.name}:{number + 1}: duplicate figure {ident}")
            figures[ident] = doc.path
            if chapter and int(ident[1:].split(".")[0]) != chapter:
                errors.append(f"{doc.path.name}:{number + 1}: figure {ident} is in the wrong chapter")
    promised, sections = outline_ids()
    for ident in sorted(promised - figures.keys()):
        errors.append(f"outline: figure {ident} is missing from the book")
    for ident in sorted(figures.keys() - promised):
        errors.append(f"outline: figure {ident} is not listed in README.md")
    for chapter, wanted in sections.items():
        if chapter not in chapters:
            errors.append(f"outline: chapter {chapter} is missing")
            continue
        found = [m.group(1) for h in chapters[chapter].headings if (m := re.match(r"(\d+\.\d+) ", h[2]))]
        if found != wanted:
            errors.append(f"outline: chapter {chapter} has sections {found}, expected {wanted}")
    return errors


# --- Mermaid ----------------------------------------------------------------


def find_mmdc() -> str:
    local = TOOLS / "node_modules" / ".bin" / "mmdc"
    program = str(local) if local.exists() else shutil.which("mmdc")
    if not program:
        raise ConversionError("mmdc not found: run 'npm install' in tools/")
    return program


def render_diagrams(diagrams: list[Diagram], jobs: int) -> None:
    pending = list({d.digest: d for d in diagrams if not d.png.exists()}.values())
    if not pending:
        return
    mmdc = find_mmdc()
    CACHE.mkdir(parents=True, exist_ok=True)
    environment = dict(os.environ)
    if "PUPPETEER_EXECUTABLE_PATH" not in environment:
        for name in ("google-chrome", "google-chrome-stable", "chromium-browser"):
            if browser := shutil.which(name):
                environment["PUPPETEER_EXECUTABLE_PATH"] = browser
                break

    def render(diagram: Diagram) -> str | None:
        with tempfile.TemporaryDirectory(dir=CACHE) as folder:
            source = Path(folder, "in.mmd")
            output = Path(folder, "out.png")
            source.write_text(diagram.source, encoding="utf-8")
            command = [mmdc, "-q", "-i", str(source), "-o", str(output), "-s", "3", "-b", "white",
                       "-c", str(STYLE / "mermaid.json")]
            if os.environ.get("MD2PDF_NO_SANDBOX"):
                config = Path(folder, "puppeteer.json")
                config.write_text(json.dumps({"args": ["--no-sandbox"]}), encoding="utf-8")
                command += ["-p", str(config)]
            try:
                result = subprocess.run(command, env=environment, capture_output=True, text=True, timeout=120)
            except subprocess.TimeoutExpired:
                return f"{diagram.path}:{diagram.line + 1}: mmdc timed out"
            if result.returncode or not output.exists():
                message = (result.stderr or result.stdout).strip()
                return f"{diagram.path}:{diagram.line + 1}: mmdc failed:\n{message[:900]}"
            output.replace(diagram.png)
        return None

    print(f"Rendering {len(pending)} diagram(s)")
    with ThreadPoolExecutor(jobs) as pool:
        errors = [e for e in pool.map(render, pending) if e]
    if errors:
        raise ConversionError("\n".join(errors))


# --- Markdown to HTML -------------------------------------------------------


def png_size_mm(path: Path) -> tuple[float, float]:
    """Natural size of a diagram rendered at scale 3 (96 dpi CSS pixels)."""
    header = path.read_bytes()[:24]
    width, height = (int.from_bytes(header[i : i + 4], "big") / 3 * 25.4 / 96 for i in (16, 20))
    return width, height


def figure(diagram: Diagram, caption: bool) -> list[str]:
    natural, height = png_size_mm(diagram.png)
    # Reduced to portrait width, the text of a wide diagram would be too small
    # to read: such a diagram gets a landscape page.
    wide = caption and 168 / natural < 0.5 and natural > height
    scale = min(0.85, 250 / natural, 145 / height) if wide else min(0.85, 168 / natural, 205 / height)
    width = natural * scale
    alt = html.escape(diagram.title or "Diagram", quote=True)
    image = f'<img src="{diagram.png.as_uri()}" alt="{alt}" style="width:{width:.0f}mm"/>'
    text = ""
    if caption and diagram.ident:
        text = f"<figcaption>Figure {diagram.ident}. {inline_html(diagram.title)}</figcaption>"
    kind = "diagram wide" if wide else "diagram"
    return ["", f'<figure class="{kind}">{image}{text}</figure>', ""]


def inline_html(text: str) -> str:
    return re.sub(r"`([^`]+)`", r"<code>\1</code>", html.escape(text, quote=False))


def prepare(doc: Document, included: dict[Path, Document], library: dict[str, Diagram]) -> str:
    """Return the Markdown of one file with absolute targets and global anchors."""
    headings = {h[0]: h for h in doc.headings}
    diagrams = {d.line: d for d in doc.diagrams}
    out: list[str] = []
    number = 0
    while number < len(doc.lines):
        line = doc.lines[number]
        if number in diagrams:
            diagram = diagrams[number]
            out += figure(diagram, caption=True)
            number += diagram.source.count("\n") + 2
            if diagram.ident:
                while not CAPTION.match(doc.lines[number]):
                    number += 1
                number += 1
            continue
        if doc.in_code[number]:
            out.append(line)
            number += 1
            continue
        if number in headings:
            _, level, text, slug = headings[number]
            anchor = doc.key if level == 1 else f"{doc.key}--{slug}"
            out.append(f"{'#' * level} {text} {{#{anchor}}}")
            number += 1
            continue
        if match := INCLUDE.match(line):
            if match.group(1) not in library:
                raise ConversionError(f"{doc.path}:{number + 1}: unknown diagram {match.group(1)}")
            out += figure(library[match.group(1)], caption=False)
            number += 1
            continue
        if match := CAPTION.match(line):
            out += ["", f'<p class="caption">Figure {match.group(1)}. {inline_html(match.group(2))}</p>', ""]
            number += 1
            continue
        for match in reversed(list(visible_links(line))):
            line = line[: match.start(3)] + resolve(doc, match.group(3), included) + line[match.end(3) :]
        out.append(line)
        number += 1
    return "\n".join(out) + "\n"


def resolve(doc: Document, target: str, included: dict[Path, Document]) -> str:
    if re.match(r"[a-z][a-z0-9+.-]*:", target):
        return target
    name, _, fragment = target.partition("#")
    other = (doc.path.parent / urllib.parse.unquote(name)).resolve() if name else doc.path
    if other in included:
        key = included[other].key
        return f"#{key}--{fragment}" if fragment else f"#{key}"
    if other.suffix in {".png", ".svg", ".jpg", ".jpeg"}:
        return other.as_uri()
    # The target is not part of this PDF: point to the title of this file.
    return f"#{doc.key}"


def pandoc(markdown: str, toc: bool) -> tuple[str, str]:
    """Return (table of contents, body)."""
    template = "$if(toc)$$toc$$endif$\n<!--BODY-->\n$body$\n<!--CSS-->\n$highlighting-css$\n"
    with tempfile.TemporaryDirectory() as folder:
        path = Path(folder, "template.html")
        path.write_text(template, encoding="utf-8")
        command = ["pandoc", "-f", PANDOC_FORMAT, "-t", "html5", "--standalone", "--template", str(path),
                   "--metadata", "title=x", "--highlight-style", "tango"]
        if toc:
            command += ["--toc", "--toc-depth", "2"]
        try:
            result = subprocess.run(command, input=markdown, capture_output=True, text=True, check=True)
        except FileNotFoundError:
            raise ConversionError("pandoc not found") from None
        except subprocess.CalledProcessError as error:
            raise ConversionError(f"pandoc failed: {error.stderr}") from None
    contents, rest = result.stdout.split("<!--BODY-->", 1)
    body, css = rest.rsplit("<!--CSS-->", 1)
    # Pandoc fixes column widths for long tables: let the layout engine choose.
    body = re.sub(r"<colgroup>.*?</colgroup>", "", body, flags=re.S)
    return contents, f"<style>{css}</style>\n{body}"


def style_callouts(body: str) -> str:
    for label, name in CALLOUTS.items():
        body = re.sub(
            rf"<blockquote>\s*<p><strong>{re.escape(label)}:?</strong>:?",
            f'<blockquote class="{name}"><p><strong>{label}:</strong>',
            body,
        )
    return body


def page(title: str, subtitle: str, stylesheet: str, contents: str, body: str, cover: bool) -> str:
    front = ""
    if cover:
        front = (f'<section class="cover"><h1>{html.escape(title)}</h1>'
                 f'<p class="subtitle">{html.escape(subtitle)}</p></section>')
    # The sections that every chapter has would only make the contents longer.
    for name in ("Objectives", "Common failures", "Summary", "Review questions"):
        contents = re.sub(rf"<li><a [^>]*>{name}</a></li>\s*", "", contents)
    contents = re.sub(r"<li><a [^>]*>[A-Z0-9]( (to|and) [A-Z])?</a></li>\s*", "", contents)
    if contents.strip():
        front += f'<nav class="toc"><h1>Contents</h1>{contents}</nav>'
    css = (STYLE / stylesheet).as_uri()
    return (f'<!DOCTYPE html><html lang="en-US"><head><meta charset="utf-8"/>'
            f"<title>{html.escape(title)}</title><link rel=\"stylesheet\" href=\"{css}\"/></head>"
            f"<body>{front}<main>{style_callouts(body)}</main></body></html>")


def write_pdf(document: str, output: Path) -> None:
    program = shutil.which("weasyprint")
    if not program:
        raise ConversionError("weasyprint not found: pip install -r tools/requirements.txt")
    output.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as folder:
        source = Path(folder, "document.html")
        source.write_text(document, encoding="utf-8")
        result = subprocess.run([program, "-q", str(source), str(output)], capture_output=True, text=True)
    if result.returncode:
        raise ConversionError(f"weasyprint failed: {result.stderr[-1500:]}")
    print(f"Wrote {output.relative_to(ROOT) if output.is_relative_to(ROOT) else output}")


# --- Commands ---------------------------------------------------------------


def book_library() -> dict[str, Diagram]:
    return {d.ident: d for path in book_files() for d in load(path).diagrams if d.ident}


def convert(paths: list[Path], output: Path, title: str, subtitle: str, args, toc: bool = True) -> None:
    docs = {p: load(p) for p in paths}
    render_diagrams([d for doc in docs.values() for d in doc.diagrams], args.jobs)
    markdown = "\n\n".join(prepare(doc, docs, {}) for doc in docs.values())
    contents, body = pandoc(markdown, toc)
    write_pdf(page(title, subtitle, "book.css", contents, body, cover=toc), output)


def convert_deck(path: Path, output: Path, args, library: dict[str, Diagram]) -> None:
    doc = load(path)
    used = [library[m.group(1)] for line in doc.lines if (m := INCLUDE.match(line)) and m.group(1) in library]
    render_diagrams(doc.diagrams + used, args.jobs)
    _, body = pandoc(prepare(doc, {path: doc}, library), toc=False)
    if not args.notes:
        body = re.sub(r"<blockquote>\s*<p><strong>Trainer:</strong>.*?</blockquote>", "", body, flags=re.S)
    # One slide per H1 or H2.
    head, *slides = re.split(r"(?=<h[12][ >])", body)
    sections = "".join(
        f'<section class="{"title" if s.startswith("<h1") else "slide"}">{s}</section>' for s in slides
    )
    write_pdf(page(doc.headings[0][2], "", "slides.css", "", head + sections, cover=False), output)
    check_slides(output, len(slides), doc)


def convert_refcard(path: Path, output: Path, args) -> None:
    doc = load(path)
    render_diagrams(doc.diagrams, args.jobs)
    _, body = pandoc(prepare(doc, {path: doc}, {}), toc=False)
    # Keep each block of the card in one column.
    head, *blocks = re.split(r"(?=<h2[ >])", body)
    body = head + "".join(f"<section>{block}</section>" for block in blocks)
    write_pdf(page(doc.headings[0][2], "", "refcard.css", "", body, cover=False), output)


def check_slides(output: Path, expected: int, doc: Document) -> None:
    """Warn when the content of a slide runs over to a second page."""
    if not shutil.which("pdftotext"):
        return
    text = subprocess.run(["pdftotext", "-layout", str(output), "-"], capture_output=True, text=True).stdout
    pages = text.split("\f")[:-1]
    if len(pages) == expected:
        return
    titles = {re.sub(r"\W+", "", h[2]) for h in doc.headings}
    print(f"warning: {doc.path.name}: {len(pages)} pages for {expected} slides", file=sys.stderr)
    for number, content in enumerate(pages, 1):
        first = next((line for line in content.splitlines() if line.strip()), "")
        start = re.sub(r"\W+", "", first)
        if not any(t.startswith(start) or start.startswith(t) for t in titles):
            print(f"  page {number} continues the previous slide: {first.strip()[:70]}", file=sys.stderr)


def run_checks(paths: list[Path], whole_book: bool) -> None:
    loaded: dict[Path, Document] = {}
    errors = []
    for path in paths:
        try:
            loaded.setdefault(path, load(path))
        except ConversionError as error:
            errors.append(str(error))
            continue
        errors += check_document(loaded[path], loaded)
    if whole_book and not errors:
        errors += check_book([load(p) for p in book_files()])
    if not errors:
        known = None
        for path in paths:
            for number, line in enumerate(loaded[path].lines):
                if match := INCLUDE.match(line):
                    known = known if known is not None else book_library()
                    if match.group(1) not in known:
                        errors.append(f"{path.name}:{number + 1}: unknown diagram {match.group(1)}")
    if errors:
        raise ConversionError("\n".join(errors) + f"\n{len(errors)} problem(s) found")
    print(f"Checked {len(paths)} file(s): no problem found")


def parse_arguments() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    common = argparse.ArgumentParser(add_help=False)
    common.add_argument("--check", action="store_true", help="validate the sources, write no PDF")
    common.add_argument("-o", "--output", type=Path, help="output file (one document) or folder")
    common.add_argument("-j", "--jobs", type=int, default=4, help="parallel Mermaid renderings (default: 4)")
    commands = parser.add_subparsers(dest="command", required=True)
    book = commands.add_parser("book", parents=[common], help="reference book")
    book.add_argument("--part", type=int, help="convert only this part")
    slides = commands.add_parser("slides", parents=[common], help="slide decks")
    slides.add_argument("--part", type=int, help="convert only this part")
    slides.add_argument("--notes", action="store_true", help="print the trainer notes on the slides")
    labs = commands.add_parser("labs", parents=[common], help="lab handbook")
    labs.add_argument("--no-solutions", action="store_true", help="leave the solutions out")
    single = commands.add_parser("file", parents=[common], help="any Markdown file")
    single.add_argument("path", type=Path)
    commands.add_parser("refcard", parents=[common], help="BitBake reference card")
    commands.add_parser("all", parents=[common], help="book, slides, labs, and reference card")
    return parser.parse_args()


def main() -> int:
    args = parse_arguments()
    args.notes = getattr(args, "notes", False)
    part = getattr(args, "part", None)
    everything = args.command == "all"
    solutions = not getattr(args, "no_solutions", False)
    title = "Yocto Project: Technical Reference and Training Course"
    folder = args.output if args.output and args.command in ("all", "slides", "refcard") else BUILD
    try:
        groups: dict[str, list[Path]] = {}
        if everything or args.command == "book":
            groups["book"] = book_files(part)
        if everything or args.command == "slides":
            groups["slides"] = deck_files(part)
        if everything or args.command == "labs":
            groups["labs"] = lab_files(solutions)
        if everything or args.command == "refcard":
            groups["refcard"] = sorted((ROOT / "refcard").glob("*.md"))
        if args.command == "file":
            groups["file"] = [args.path.resolve()]
        for name, paths in groups.items():
            if not paths:
                raise ConversionError(f"no source file for '{name}'")
        run_checks([p for paths in groups.values() for p in paths], "book" in groups and part is None)
        if args.check:
            return 0
        if "book" in groups:
            name = "yocto-reference-book.pdf" if part is None else f"yocto-reference-part-{part:02d}.pdf"
            output = folder / name if everything else args.output or BUILD / name
            subtitle = "Reference book, Yocto Project 6.0 (Wrynose)"
            convert(groups["book"], output.resolve(), title, subtitle, args)
        if "slides" in groups:
            library = book_library()
            for path in groups["slides"]:
                convert_deck(path, (folder / "slides" / f"{path.stem}.pdf").resolve(), args, library)
        if "labs" in groups:
            name = "yocto-labs.pdf" if solutions else "yocto-labs-participant.pdf"
            output = folder / name if everything else args.output or BUILD / name
            convert(groups["labs"], output.resolve(), "Yocto Project: Labs",
                    "Exercises and solutions" if solutions else "Participant handout", args)
        if "refcard" in groups:
            for path in groups["refcard"]:
                convert_refcard(path, (folder / f"{path.stem}.pdf").resolve(), args)
        if "file" in groups:
            path = groups["file"][0]
            output = args.output or BUILD / f"{path.stem}.pdf"
            convert([path], output.resolve(), path.stem, "", args, toc=False)
    except ConversionError as error:
        print(f"error: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
