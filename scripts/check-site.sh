#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Validate site/ HTML balance, internal links & fragment anchors, JavaScript
# syntax (node --check), zero em-dashes (U+2014), and zero private leaks.
#
# Usage:
#   ./scripts/check-site.sh [--root <repo_dir>]

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --root)
      if [[ $# -lt 2 || -z "${2:-}" ]]; then
        echo "Error: --root requires a directory path" >&2
        exit 2
      fi
      ROOT_DIR="$2"
      shift 2
      ;;
    -h|--help)
      sed -n '2,8p' "$0"
      exit 0
      ;;
    *)
      echo "Unknown option: $1" >&2
      exit 2
      ;;
  esac
done

SITE_DIR="${ROOT_DIR}/site"
if [[ ! -d "${SITE_DIR}" || ! -f "${SITE_DIR}/index.html" ]]; then
  echo "FAIL: missing site/index.html under ${ROOT_DIR}" >&2
  exit 1
fi

for tool in python3 node; do
  if ! command -v "${tool}" >/dev/null 2>&1; then
    echo "FAIL: required tool '${tool}' not found on PATH" >&2
    exit 1
  fi
done

TMP_JS_DIR="$(mktemp -d /tmp/openmzd-docs-check.XXXXXX)"
trap 'rm -rf "${TMP_JS_DIR}"' EXIT

python3 -B - "${ROOT_DIR}" "${SITE_DIR}" "${TMP_JS_DIR}" <<'PYEOF'
import os
import re
import sys
from html.parser import HTMLParser
from urllib.parse import urlsplit

root_dir = os.path.realpath(sys.argv[1])
site_dir = os.path.realpath(sys.argv[2])
tmp_js_dir = sys.argv[3]

VOID_TAGS = {
    "area", "base", "br", "col", "embed", "hr", "img", "input", "link",
    "meta", "param", "source", "track", "wbr",
    # SVG primitives that may appear self-closed or void
    "path", "rect", "line", "polygon", "polyline", "circle", "ellipse", "use", "stop",
}

TEXT_EXTENSIONS = {
    ".html", ".htm", ".css", ".js", ".mjs", ".svg", ".md", ".yml", ".yaml",
    ".sh", ".txt", ".json",
}

SKIP_DIRS = {".git", "node_modules"}

EM_DASH = "\u2014"
LEAK_PATTERNS = [
    ("home." + "arpa domain", re.compile(r"home\." + r"arpa", re.IGNORECASE)),
    ("private 10." + "94 subnet", re.compile(r"\b10\." + r"94\.\d{1,3}\.\d{1,3}\b")),
    ("Apple device UDID", re.compile(r"\b[0-9A-Fa-f]{8}-[0-9A-Fa-f]{16}\b")),
    ("local macOS user path", re.compile(r"/" + r"Users/[A-Za-z0-9._-]+")),
]


class SiteHtmlChecker(HTMLParser):
    def __init__(self, rel_path: str):
        super().__init__(convert_charrefs=False)
        self.rel_path = rel_path
        self.stack = []
        self.ids = set()
        self.local_refs = []   # (attr, value, line)
        self.hash_refs = []    # (attr, anchor, line)
        self.http_refs = []    # (attr, value, line)
        self.scripts = []      # (line, text)
        self._in_script = False
        self._script_line = 0
        self._script_chunks = []
        self.errors = []

    def _record_attrs(self, attrs, line):
        attr_map = dict(attrs)
        elem_id = attr_map.get("id")
        if elem_id:
            if elem_id in self.ids:
                self.errors.append(f"{self.rel_path}:{line}: duplicate id=\"{elem_id}\"")
            self.ids.add(elem_id)

        for attr_name in ("href", "src"):
            val = attr_map.get(attr_name)
            if not val:
                continue
            val = val.strip()
            if val.startswith("http://"):
                self.http_refs.append((attr_name, val, line))
            elif val.startswith(("https://", "mailto:", "tel:", "data:", "javascript:")):
                continue
            elif val.startswith("#"):
                if len(val) > 1:
                    self.hash_refs.append((attr_name, val[1:], line))
            else:
                self.local_refs.append((attr_name, val, line))

    def handle_starttag(self, tag: str, attrs):
        line, _ = self.getpos()
        attr_map = dict(attrs)
        if tag not in VOID_TAGS:
            self.stack.append((tag, line))
        if tag == "script" and not attr_map.get("src"):
            self._in_script = True
            self._script_line = line
            self._script_chunks = []
        self._record_attrs(attrs, line)

    def handle_startendtag(self, tag: str, attrs):
        line, _ = self.getpos()
        self._record_attrs(attrs, line)

    def handle_data(self, data: str):
        if self._in_script:
            self._script_chunks.append(data)

    def handle_endtag(self, tag: str):
        line, _ = self.getpos()
        if tag == "script" and self._in_script:
            self.scripts.append((self._script_line, "".join(self._script_chunks)))
            self._in_script = False
            self._script_chunks = []
        if tag in VOID_TAGS:
            return
        if not self.stack:
            self.errors.append(f"{self.rel_path}:{line}: unexpected closing </{tag}>")
            return
        top, open_line = self.stack.pop()
        if top != tag:
            self.errors.append(
                f"{self.rel_path}:{line}: mismatched </{tag}> (expected </{top}> opened at line {open_line})"
            )


html_files = []
for dirpath, dirnames, filenames in os.walk(site_dir):
    dirnames[:] = sorted(d for d in dirnames if d not in SKIP_DIRS)
    for fn in sorted(filenames):
        if fn.endswith(".html"):
            html_files.append(os.path.join(dirpath, fn))

if not html_files:
    print("FAIL: no .html files found in site/", file=sys.stderr)
    sys.exit(1)

all_errors = []
parsed_pages = {}
script_idx = 0
local_ref_count = 0
anchor_ref_count = 0

for full_path in sorted(html_files):
    rel = os.path.relpath(full_path, site_dir)
    with open(full_path, "r", encoding="utf-8") as fh:
        text = fh.read()
    checker = SiteHtmlChecker(rel)
    checker.feed(text)
    checker.close()

    for tag, open_line in checker.stack:
        checker.errors.append(f"{rel}:{open_line}: unclosed <{tag}>")

    for attr, val, line in checker.http_refs:
        checker.errors.append(f"{rel}:{line}: insecure http:// URL in {attr}=\"{val}\"")

    for s_line, body in checker.scripts:
        script_idx += 1
        out_js = os.path.join(tmp_js_dir, f"inline_{script_idx}_line{s_line}.js")
        with open(out_js, "w", encoding="utf-8") as f:
            f.write(body)

    parsed_pages[full_path] = checker

for full_path, checker in sorted(parsed_pages.items()):
    rel = checker.rel_path
    base_dir = os.path.dirname(full_path)

    for attr, val, line in checker.local_refs:
        local_ref_count += 1
        parsed = urlsplit(val)
        target_rel = parsed.path
        fragment = parsed.fragment

        if target_rel.endswith(".md"):
            checker.errors.append(
                f"{rel}:{line}: stale relative Markdown link {attr}=\"{val}\""
            )
            continue

        if target_rel.startswith("/"):
            checker.errors.append(
                f"{rel}:{line}: root-absolute link {attr}=\"{val}\" breaks GitHub Pages subpath hosting; use relative path"
            )
            continue

        joined = os.path.join(base_dir, target_rel) if target_rel else full_path
        target_abs = os.path.realpath(joined)
        if os.path.isdir(target_abs):
            target_abs = os.path.realpath(os.path.join(target_abs, "index.html"))

        if not (target_abs == site_dir or target_abs.startswith(site_dir + os.sep)):
            checker.errors.append(
                f"{rel}:{line}: {attr}=\"{val}\" escapes site/ root"
            )
        elif not os.path.isfile(target_abs):
            checker.errors.append(
                f"{rel}:{line}: missing local asset/page referenced by {attr}=\"{val}\""
            )
        elif fragment:
            anchor_ref_count += 1
            target_page = parsed_pages.get(target_abs)
            if target_page is None or fragment not in target_page.ids:
                checker.errors.append(
                    f"{rel}:{line}: broken cross-page anchor {attr}=\"{val}\" (no id=\"{fragment}\" in target)"
                )

    for attr, anchor, line in checker.hash_refs:
        anchor_ref_count += 1
        if anchor not in checker.ids:
            checker.errors.append(
                f"{rel}:{line}: broken in-page anchor {attr}=\"#{anchor}\" (no matching id=\"{anchor}\")"
            )

    all_errors.extend(checker.errors)

# Repo-wide text hygiene checks: zero em-dashes and zero private leaks
scanned_files = 0
for dirpath, dirnames, filenames in os.walk(root_dir):
    dirnames[:] = sorted(d for d in dirnames if d not in SKIP_DIRS)
    for fn in sorted(filenames):
        ext = os.path.splitext(fn)[1].lower()
        if ext not in TEXT_EXTENSIONS:
            continue
        full_path = os.path.join(dirpath, fn)
        rel = os.path.relpath(full_path, root_dir)
        scanned_files += 1
        with open(full_path, "r", encoding="utf-8") as fh:
            for lineno, line_text in enumerate(fh, start=1):
                if EM_DASH in line_text:
                    all_errors.append(f"{rel}:{lineno}: contains forbidden em-dash (U+2014)")
                for label, pattern in LEAK_PATTERNS:
                    if pattern.search(line_text):
                        all_errors.append(f"{rel}:{lineno}: potential private leak ({label})")

if all_errors:
    for err in all_errors:
        print(f"FAIL: {err}", file=sys.stderr)
    sys.exit(1)

print(
    f"PASS: HTML balance, {local_ref_count} internal link(s), {anchor_ref_count} anchor(s), "
    f"and {script_idx} inline <script> block(s) across {len(html_files)} HTML file(s)"
)
print(
    f"PASS: zero em-dashes (U+2014) and zero private leaks across {scanned_files} repository text file(s)"
)
PYEOF

JS_CHECKED=0
while IFS= read -r jsf; do
  [[ -z "${jsf}" ]] && continue
  node --check "${jsf}"
  JS_CHECKED=$((JS_CHECKED + 1))
done < <(find "${TMP_JS_DIR}" -type f -name '*.js' | sort)

while IFS= read -r jsf; do
  [[ -z "${jsf}" ]] && continue
  node --check "${jsf}"
  JS_CHECKED=$((JS_CHECKED + 1))
done < <(find "${SITE_DIR}" -type f \( -name '*.js' -o -name '*.mjs' \) | sort)

echo "PASS: node --check validated ${JS_CHECKED} JavaScript block(s)/file(s)"
