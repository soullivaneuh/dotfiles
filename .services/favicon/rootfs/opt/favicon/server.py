"""Resolve the favicon of a *.localhost host of the stack.

GET /favicon?host=<name>.localhost answers with the image of the host: the icon its
home page declares (<link rel="icon"> or "apple-touch-icon"), else /favicon.ico.
404 when there is none.

The pages are fetched from the router container (Traefik, port 80) with the Host
header of the requested host, since *.localhost resolves to the container itself
in here. Nothing else is ever contacted: the host has to match *.localhost, a
redirect or an icon on another host is ignored.
"""

import html.parser
import http.client
import http.server
import re
import threading
import time
import urllib.parse

UPSTREAM = ("router", 80)
HOST = re.compile(r"^(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+localhost$")
TIMEOUT = 3
MAX_PAGE = 256 * 1024
MAX_ICON = 512 * 1024
MAX_REDIRECTS = 3
MAX_CANDIDATES = 6
TTL_FOUND = 600
TTL_MISSING = 30
MAX_ENTRIES = 256
WANTED = 32  # px: the icon is displayed at 20px, a bit bigger stays sharp

MAGIC = (
    (b"\x89PNG\r\n\x1a\n", "image/png"),
    (b"\x00\x00\x01\x00", "image/x-icon"),
    (b"GIF8", "image/gif"),
    (b"\xff\xd8\xff", "image/jpeg"),
)

cache = {}
lock = threading.Lock()


def sniff(body):
    """The type of an image from its first bytes, None when it is not one."""
    for magic, kind in MAGIC:
        if body.startswith(magic):
            return kind
    if body[:4] == b"RIFF" and body[8:12] == b"WEBP":
        return "image/webp"
    head = body[:512].lstrip().lower()
    if head.startswith((b"<svg", b"<?xml")) and b"<svg" in body[:2048].lower():
        return "image/svg+xml"
    return None


def fetch(host, path, limit):
    """(body, final path) of a GET of path on host through the router, following the
    redirects on that host; None when there is no body to use."""
    for _ in range(MAX_REDIRECTS + 1):
        conn = http.client.HTTPConnection(*UPSTREAM, timeout=TIMEOUT)
        try:
            conn.request("GET", path, headers={"Host": host, "User-Agent": "favicon", "Accept": "*/*"})
            res = conn.getresponse()
            if res.status in (301, 302, 303, 307, 308):
                target = urllib.parse.urlsplit(urllib.parse.urljoin("http://%s%s" % (host, path), res.getheader("Location", "")))
                if target.scheme != "http" or target.netloc.lower() != host:
                    return None
                path = target.path + ("?" + target.query if target.query else "")
                continue
            if res.status != 200:
                return None
            body = res.read(limit + 1)
            return None if len(body) > limit else (body, path)
        except (OSError, http.client.HTTPException):
            return None
        finally:
            conn.close()
    return None


class Links(html.parser.HTMLParser):
    """The icons a page declares: (rank, href), best first once sorted."""

    def __init__(self):
        super().__init__()
        self.found = []

    def handle_starttag(self, tag, attrs):
        if tag != "link":
            return
        attrs = dict(attrs)
        rel = (attrs.get("rel") or "").lower().split()
        href = (attrs.get("href") or "").strip()
        if not href or not any(r in ("icon", "apple-touch-icon", "apple-touch-icon-precomposed") for r in rel):
            return
        apple = "icon" not in rel
        sizes = [int(w) for w, _ in re.findall(r"(\d+)x(\d+)", attrs.get("sizes") or "")]
        vector = (attrs.get("type") or "").lower() == "image/svg+xml" or urllib.parse.urlsplit(href).path.lower().endswith(".svg")
        distance = 0 if vector else abs(max(sizes) - WANTED) if sizes else 16
        self.found.append(((apple, distance), href))


def candidates(host):
    page = fetch(host, "/", MAX_PAGE)
    paths = []
    if page:
        body, final = page
        parser = Links()
        try:
            parser.feed(body.decode("utf-8", "replace"))
        except Exception:  # a broken page is not a reason to fail
            pass
        # The links are relative to the page the redirects led to (/ -> /dashboard/).
        base = "http://%s%s" % (host, final)
        for _, href in sorted(parser.found, key=lambda f: f[0]):
            url = urllib.parse.urlsplit(urllib.parse.urljoin(base, href))
            if url.scheme == "http" and url.netloc.lower() == host:
                paths.append(url.path + ("?" + url.query if url.query else ""))
    paths.append("/favicon.ico")
    return list(dict.fromkeys(paths))[:MAX_CANDIDATES]


def resolve(host):
    """(content type, bytes) of the icon of host, None when it has none."""
    now = time.monotonic()
    with lock:
        entry = cache.get(host)
        if entry and entry[0] > now:
            return entry[1]
    result = None
    for path in candidates(host):
        fetched = fetch(host, path, MAX_ICON)
        body = fetched[0] if fetched else None
        kind = sniff(body) if body else None
        if kind:
            result = (kind, body)
            break
    with lock:
        if len(cache) >= MAX_ENTRIES:
            cache.pop(next(iter(cache)))
        cache[host] = (now + (TTL_FOUND if result else TTL_MISSING), result)
    return result


class Handler(http.server.BaseHTTPRequestHandler):
    server_version = "favicon"

    def reply(self, status, body=b"", headers=()):
        self.send_response(status)
        self.send_header("Content-Length", str(len(body)))
        self.send_header("X-Content-Type-Options", "nosniff")
        for name, value in headers:
            self.send_header(name, value)
        self.end_headers()
        if self.command != "HEAD":
            self.wfile.write(body)

    def do_GET(self):
        url = urllib.parse.urlsplit(self.path)
        host = (urllib.parse.parse_qs(url.query).get("host") or [""])[0].lower()
        if url.path != "/favicon" or not HOST.match(host):
            return self.reply(400)
        icon = resolve(host)
        if not icon:
            return self.reply(404)
        # The icon comes from another service but is served by the home page's
        # origin: nothing in it may run if somebody opens it as a document.
        self.reply(200, icon[1], (
            ("Content-Type", icon[0]),
            ("Content-Security-Policy", "default-src 'none'; style-src 'unsafe-inline'; sandbox"),
        ))

    do_HEAD = do_GET

    def log_message(self, format, *args):
        pass


if __name__ == "__main__":
    http.server.ThreadingHTTPServer(("", 8000), Handler).serve_forever()
