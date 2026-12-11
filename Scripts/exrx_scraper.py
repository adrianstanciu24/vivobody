#!/usr/bin/env python3
"""Download ExRx exercise pages into resumable JSON Lines.

Discover and scrape every public weight-training, stretch, plyometric, and
aerobic exercise linked from ExRx's sitemap and exercise directory:

    python3 Scripts/exrx_scraper.py

The default output is .verify/exrx/exercises.jsonl. Rerunning the command skips
URLs already present in that file. Failed pages are recorded separately and
retried on the next run. Use --list-only to inspect discovery without scraping
exercise pages, or repeat --url to scrape specific pages.

Only public HTML is requested. ExRx exposes roughly 1,000 of its 2,200+
exercises publicly; Premium and the licensed Exercise API provide the rest.
Videos and images are recorded as URLs, not downloaded. This tool does not
grant content redistribution rights; review ExRx's terms and its official
Exercise API before bundling data in a product.
"""

from __future__ import annotations

import argparse
import json
import re
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
import urllib.robotparser
import xml.etree.ElementTree as ET
from dataclasses import dataclass, field
from datetime import datetime, timezone
from email.utils import parsedate_to_datetime
from html.parser import HTMLParser
from pathlib import Path
from typing import Iterable


ROOT = Path(__file__).resolve().parents[1]
BASE_URL = "https://exrx.net"
SITEMAP_URL = f"{BASE_URL}/sitemap.xml"
DIRECTORY_URL = f"{BASE_URL}/Lists/Directory"
ROBOTS_URL = f"{BASE_URL}/robots.txt"
DIRECTORY_LIST_PATHS = {
    "/Lists/OlympicWeightlifting",
    "/Lists/PowerExercises",
    "/Lists/CardioExercises",
    "/Lists/KettlebellExercises",
    "/Lists/OtherExercises",
    "/Lists/Plyometrics",
}
DEFAULT_OUTPUT = ROOT / ".verify" / "exrx" / "exercises.jsonl"
DEFAULT_USER_AGENT = "VivobodyExRxCatalogScraper/1.0"
RETRYABLE_STATUSES = {429, 500, 502, 503, 504}
VOID_ELEMENTS = {
    "area",
    "base",
    "br",
    "col",
    "embed",
    "hr",
    "img",
    "input",
    "link",
    "meta",
    "param",
    "source",
    "track",
    "wbr",
}
INSTRUCTION_LABELS = {"preparation", "execution"}
STANDARD_SECTIONS = {"classification", "instructions", "comments", "muscles"}


class ScraperError(RuntimeError):
    """A concise, expected scraping failure."""


@dataclass
class Element:
    tag: str
    attributes: dict[str, str]
    children: list[Element | str] = field(default_factory=list)
    parent: Element | None = field(default=None, repr=False)

    def find_all(self, tag: str) -> list[Element]:
        found = []
        for child in self.children:
            if not isinstance(child, Element):
                continue
            if child.tag == tag:
                found.append(child)
            found.extend(child.find_all(tag))
        return found

    def find(self, tag: str) -> Element | None:
        return next(iter(self.find_all(tag)), None)

    def direct_children(self, tag: str) -> list[Element]:
        return [
            child
            for child in self.children
            if isinstance(child, Element) and child.tag == tag
        ]

    @property
    def text(self) -> str:
        return clean_text(text_content(self))


class DocumentParser(HTMLParser):
    """Small forgiving DOM builder, avoiding a third-party HTML dependency."""

    def __init__(self) -> None:
        super().__init__(convert_charrefs=True)
        self.root = Element("document", {})
        self.stack = [self.root]

    def handle_starttag(self, tag: str, attrs: list[tuple[str, str | None]]) -> None:
        tag = tag.lower()
        element = Element(
            tag,
            {name.lower(): value or "" for name, value in attrs},
            parent=self.stack[-1],
        )
        self.stack[-1].children.append(element)
        if tag not in VOID_ELEMENTS:
            self.stack.append(element)

    def handle_startendtag(self, tag: str, attrs: list[tuple[str, str | None]]) -> None:
        self.handle_starttag(tag, attrs)
        if tag.lower() not in VOID_ELEMENTS:
            self.handle_endtag(tag)

    def handle_endtag(self, tag: str) -> None:
        tag = tag.lower()
        for index in range(len(self.stack) - 1, 0, -1):
            if self.stack[index].tag == tag:
                del self.stack[index:]
                return

    def handle_data(self, data: str) -> None:
        self.stack[-1].children.append(data)


def text_content(element: Element) -> str:
    if element.tag in {"script", "style"}:
        return ""
    parts = []
    for child in element.children:
        parts.append(child if isinstance(child, str) else text_content(child))
    return " ".join(parts)


def clean_text(value: str) -> str:
    return re.sub(r"\s+", " ", value).strip()


def key(value: str) -> str:
    value = value.strip().rstrip(":").lower()
    value = re.sub(r"[^a-z0-9]+", "_", value)
    return value.strip("_")


def section_elements(article: Element, title: str) -> list[Element]:
    heading = next(
        (
            element
            for element in article.find_all("h2")
            if element.text.lower().rstrip(":") == title
        ),
        None,
    )
    if heading is None or heading.parent is None:
        return []

    siblings = heading.parent.children
    heading_index = siblings.index(heading)
    elements = []
    for sibling in siblings[heading_index + 1 :]:
        if isinstance(sibling, Element) and sibling.tag == "h2":
            break
        if isinstance(sibling, Element):
            elements.append(sibling)
    return elements


def parse_classification(article: Element) -> dict[str, str]:
    classification = {}
    for element in section_elements(article, "classification"):
        for table in ([element] if element.tag == "table" else element.find_all("table")):
            for row in table.find_all("tr"):
                cells = [
                    child
                    for child in row.children
                    if isinstance(child, Element) and child.tag in {"td", "th"}
                ]
                if len(cells) >= 2 and cells[0].text:
                    classification[key(cells[0].text)] = cells[1].text
    return classification


def block_text(element: Element) -> str:
    if element.tag not in {"ul", "ol"}:
        return element.text
    return "\n".join(
        f"- {item.text}" for item in element.direct_children("li") if item.text
    )


def parse_instructions(article: Element) -> dict[str, list[str]]:
    instructions: dict[str, list[str]] = {}
    current_label = "other"
    for element in section_elements(article, "instructions"):
        if element.tag not in {"p", "ul", "ol"}:
            continue
        text = block_text(element)
        if not text:
            continue
        label = key(text)
        if element.tag == "p" and label in INSTRUCTION_LABELS:
            current_label = label
            instructions.setdefault(current_label, [])
        else:
            instructions.setdefault(current_label, []).append(text)
    return instructions


def parse_comments(article: Element) -> list[str]:
    comments = []
    for element in section_elements(article, "comments"):
        if element.tag not in {"p", "ul", "ol"}:
            continue
        text = block_text(element)
        if text.lower().rstrip(":") == "also see":
            break
        if text:
            comments.append(text)
    return comments


def parse_muscles(article: Element) -> dict[str, list[str]]:
    muscles: dict[str, list[str]] = {}
    current_label = "other"
    for element in section_elements(article, "muscles"):
        if element.tag == "p" and element.text:
            current_label = key(element.text)
            muscles.setdefault(current_label, [])
        elif element.tag == "ul":
            values = muscles.setdefault(current_label, [])
            for item in element.direct_children("li"):
                if item.text and item.text not in values:
                    values.append(item.text)
    return muscles


def parse_additional_sections(article: Element) -> dict[str, dict[str, object]]:
    additional = {}
    for heading in article.find_all("h2"):
        title = heading.text.rstrip(":")
        section_key = key(title)
        if not title or section_key in STANDARD_SECTIONS:
            continue
        blocks = [
            block_text(element)
            for element in section_elements(article, title.lower())
            if element.tag in {"p", "ul", "ol"} and block_text(element)
        ]
        additional[section_key] = {"title": title, "content": blocks}
    return additional


def parse_media(article: Element, html: str) -> dict[str, object]:
    vimeo_urls = set()
    for match in re.finditer(
        r"https://player\.vimeo\.com/video/\d+(?:\?[^\s\"'<>]*)?", html
    ):
        vimeo_urls.add(match.group(0).replace("&amp;", "&"))

    image_urls = set()
    for image in article.find_all("img"):
        source = image.attributes.get("src") or image.attributes.get("data-src")
        if source:
            image_urls.add(urllib.parse.urljoin(BASE_URL, source))

    video_id = re.search(r"\bconst\s+fID\s*=\s*(\d+)", html)
    return {
        "exrx_video_id": video_id.group(1) if video_id else None,
        "vimeo_urls": sorted(vimeo_urls),
        "image_urls": sorted(image_urls),
    }


def canonical_url(value: str) -> str:
    url = urllib.parse.urljoin(BASE_URL, value)
    parsed = urllib.parse.urlsplit(urllib.parse.urldefrag(url).url)
    if parsed.scheme not in {"http", "https"} or parsed.hostname not in {
        "exrx.net",
        "www.exrx.net",
    }:
        raise ScraperError(f"Only public exrx.net exercise URLs are supported: {value}")
    path = re.sub(r"/{2,}", "/", parsed.path).rstrip("/")
    return urllib.parse.urlunsplit(("https", "exrx.net", path, parsed.query, ""))


def exercise_type(url: str) -> str | None:
    parts = urllib.parse.urlsplit(url).path.strip("/").split("/")
    if len(parts) == 3 and parts[0] == "WeightExercises":
        return "weight_training"
    if len(parts) == 3 and parts[0] == "Stretches":
        return "stretch"
    if len(parts) == 2 and parts[0] == "Plyometrics":
        return "plyometric"
    if len(parts) == 3 and parts[:2] == ["Aerobic", "Exercises"]:
        return "cardio"
    return None


def parse_exercise(html: str, url: str) -> dict[str, object]:
    parser = DocumentParser()
    parser.feed(html)
    heading = parser.root.find("h1")
    main = parser.root.find("main")
    article = main.find("article") if main else None
    if heading is None or not heading.text or article is None:
        raise ScraperError(f"Unrecognized exercise page structure: {url}")

    kind = exercise_type(url)
    if kind is None:
        raise ScraperError(f"Not a supported exercise URL: {url}")
    parts = urllib.parse.urlsplit(url).path.strip("/").split("/")
    group = parts[1] if kind in {"weight_training", "stretch"} else None
    return {
        "id": parts[-1],
        "name": heading.text,
        "url": url,
        "type": kind,
        "group": group,
        "classification": parse_classification(article),
        "instructions": parse_instructions(article),
        "comments": parse_comments(article),
        "muscles": parse_muscles(article),
        "additional_sections": parse_additional_sections(article),
        "media": parse_media(article, html),
    }


def discover_exercises(sitemap: str) -> list[str]:
    try:
        root = ET.fromstring(sitemap)
    except ET.ParseError as error:
        raise ScraperError(f"Could not parse ExRx sitemap: {error}") from error

    urls = set()
    for element in root.iter():
        if element.tag.rsplit("}", 1)[-1] == "loc" and element.text:
            url = canonical_url(element.text)
            if exercise_type(url):
                urls.add(url)
    if not urls:
        raise ScraperError("The sitemap did not contain any supported exercise URLs")
    return sorted(urls)


def document_links(html: str, base_url: str) -> Iterable[str]:
    parser = DocumentParser()
    parser.feed(html)
    for anchor in parser.root.find_all("a"):
        href = anchor.attributes.get("href")
        if not href:
            continue
        try:
            yield canonical_url(urllib.parse.urljoin(base_url, href))
        except ScraperError:
            continue


def discover_public_exercises(
    client: Client,
    robots: urllib.robotparser.RobotFileParser,
) -> list[str]:
    urls = set(discover_exercises(client.get(SITEMAP_URL)))
    list_urls = {
        url
        for url in document_links(client.get(DIRECTORY_URL), DIRECTORY_URL)
        if urllib.parse.urlsplit(url).path.startswith("/Lists/ExList/")
        or urllib.parse.urlsplit(url).path in DIRECTORY_LIST_PATHS
    }
    for list_url in sorted(list_urls):
        if not robots.can_fetch(client.user_agent, list_url):
            raise ScraperError(f"Robots rules disallow {list_url}")
        for url in document_links(client.get(list_url), list_url):
            if exercise_type(url):
                urls.add(url)
    return sorted(urls)


class Client:
    def __init__(
        self,
        user_agent: str,
        delay: float,
        timeout: float,
        retries: int,
    ) -> None:
        self.user_agent = user_agent
        self.delay = delay
        self.timeout = timeout
        self.retries = retries
        self.last_request_at: float | None = None

    def _throttle(self) -> None:
        if self.last_request_at is not None:
            remaining = self.delay - (time.monotonic() - self.last_request_at)
            if remaining > 0:
                time.sleep(remaining)

    @staticmethod
    def _retry_delay(error: urllib.error.HTTPError, attempt: int) -> float:
        value = error.headers.get("Retry-After")
        if value:
            try:
                return max(0.0, float(value))
            except ValueError:
                try:
                    retry_at = parsedate_to_datetime(value)
                    if retry_at.tzinfo is None:
                        retry_at = retry_at.replace(tzinfo=timezone.utc)
                    return max(0.0, retry_at.timestamp() - time.time())
                except (TypeError, ValueError):
                    pass
        return min(60.0, 2.0**attempt)

    def get(self, url: str) -> str:
        last_error: BaseException | None = None
        for attempt in range(self.retries + 1):
            self._throttle()
            request = urllib.request.Request(
                url,
                headers={
                    "User-Agent": self.user_agent,
                    "Accept": "text/html, application/xml, text/xml;q=0.9, */*;q=0.1",
                },
            )
            try:
                self.last_request_at = time.monotonic()
                with urllib.request.urlopen(request, timeout=self.timeout) as response:
                    body = response.read()
                    charset = response.headers.get_content_charset() or "utf-8"
                    return body.decode(charset, errors="replace")
            except urllib.error.HTTPError as error:
                last_error = error
                if error.code not in RETRYABLE_STATUSES or attempt == self.retries:
                    break
                time.sleep(self._retry_delay(error, attempt))
            except (urllib.error.URLError, TimeoutError) as error:
                last_error = error
                if attempt == self.retries:
                    break
                time.sleep(min(60.0, 2.0**attempt))
        raise ScraperError(f"GET {url} failed: {last_error}")


def load_robots(client: Client) -> urllib.robotparser.RobotFileParser:
    robots = urllib.robotparser.RobotFileParser(ROBOTS_URL)
    robots.parse(client.get(ROBOTS_URL).splitlines())
    crawl_delay = robots.crawl_delay(client.user_agent)
    if crawl_delay is None:
        crawl_delay = robots.crawl_delay("*")
    if crawl_delay is not None:
        client.delay = max(client.delay, float(crawl_delay))
    return robots


def load_completed(path: Path) -> set[str]:
    completed = set()
    if not path.exists():
        return completed
    with path.open(encoding="utf-8") as source:
        for line_number, line in enumerate(source, start=1):
            if not line.strip():
                continue
            try:
                record = json.loads(line)
                completed.add(record["url"])
            except (json.JSONDecodeError, KeyError, TypeError) as error:
                raise ScraperError(
                    f"Invalid JSONL at {path}:{line_number}; repair or move the file before resuming"
                ) from error
    return completed


def write_json_line(path: Path, record: dict[str, object]) -> None:
    with path.open("a", encoding="utf-8") as output:
        output.write(json.dumps(record, ensure_ascii=False) + "\n")
        output.flush()


def error_record(url: str, error: BaseException) -> dict[str, object]:
    return {
        "url": url,
        "error": str(error),
        "recorded_at": datetime.now(timezone.utc).isoformat(),
    }


def positive_int(value: str) -> int:
    number = int(value)
    if number < 1:
        raise argparse.ArgumentTypeError("must be at least 1")
    return number


def nonnegative_int(value: str) -> int:
    number = int(value)
    if number < 0:
        raise argparse.ArgumentTypeError("must be zero or greater")
    return number


def parse_args(argv: Iterable[str] | None = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, default=DEFAULT_OUTPUT, help="JSONL destination")
    parser.add_argument("--limit", type=positive_int, help="maximum new pages to scrape this run")
    parser.add_argument("--delay", type=float, default=1.0, help="seconds between requests (default: 1)")
    parser.add_argument("--timeout", type=float, default=30.0, help="request timeout in seconds")
    parser.add_argument("--retries", type=nonnegative_int, default=3, help="retries after the initial request")
    parser.add_argument("--user-agent", default=DEFAULT_USER_AGENT, help="identifying HTTP User-Agent")
    parser.add_argument("--list-only", action="store_true", help="print discovered URLs and exit")
    parser.add_argument("--url", action="append", default=[], help="scrape this exercise URL; repeatable")
    args = parser.parse_args(argv)
    if args.delay < 0.5:
        parser.error("--delay must be at least 0.5 seconds")
    if args.timeout <= 0:
        parser.error("--timeout must be greater than zero")
    if not args.user_agent.strip():
        parser.error("--user-agent must not be empty")
    return args


def run(args: argparse.Namespace) -> int:
    client = Client(args.user_agent.strip(), args.delay, args.timeout, args.retries)
    robots = load_robots(client)

    if args.url:
        urls = sorted({canonical_url(value) for value in args.url})
        unsupported = [url for url in urls if exercise_type(url) is None]
        if unsupported:
            raise ScraperError(f"Unsupported exercise URL: {unsupported[0]}")
    else:
        urls = discover_public_exercises(client, robots)

    if args.list_only:
        print("\n".join(urls))
        print(f"Discovered {len(urls)} exercise URLs", file=sys.stderr)
        return 0

    completed = load_completed(args.output)
    pending = [url for url in urls if url not in completed]
    if args.limit is not None:
        pending = pending[: args.limit]

    args.output.parent.mkdir(parents=True, exist_ok=True)
    errors_path = args.output.with_name(f"{args.output.stem}.errors.jsonl")
    print(
        f"Discovered {len(urls)} URLs; {len(completed & set(urls))} already saved; "
        f"scraping {len(pending)}",
        file=sys.stderr,
    )

    failures = 0
    for index, url in enumerate(pending, start=1):
        try:
            if not robots.can_fetch(client.user_agent, url):
                raise ScraperError(f"Robots rules disallow {url}")
            record = parse_exercise(client.get(url), url)
            write_json_line(args.output, record)
            print(f"[{index}/{len(pending)}] {record['name']}", file=sys.stderr)
        except (ScraperError, OSError) as error:
            failures += 1
            write_json_line(errors_path, error_record(url, error))
            print(f"[{index}/{len(pending)}] ERROR {url}: {error}", file=sys.stderr)

    print(
        f"Saved {len(pending) - failures} new exercises; {failures} failed; "
        f"output: {args.output}",
        file=sys.stderr,
    )
    return 1 if failures else 0


def main() -> int:
    args = parse_args()
    try:
        return run(args)
    except KeyboardInterrupt:
        print("\nInterrupted; completed JSONL records are safe to resume.", file=sys.stderr)
        return 130
    except (ScraperError, OSError) as error:
        print(f"ERROR: {error}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    sys.exit(main())
