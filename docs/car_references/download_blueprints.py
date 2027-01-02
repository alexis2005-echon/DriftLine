"""Download every blueprint sheet in index.html once, to blueprints/<id>_<n>.<ext>.

    python docs/car_references/download_blueprints.py          download what is missing
    python docs/car_references/download_blueprints.py --list   only show the plan

Safe to run again: sheets already on disk are skipped. Needs only plain Python 3.
"""
import os
import re
import sys
import time
import urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "blueprints")
FIRST_NEW, LAST_NEW = 201, 250   # new cars carry no id in index.html; they are in id order
MAGIC = (b"\xff\xd8\xff", b"\x89PNG", b"GIF8", b"RIFF")


def plan():
    with open(os.path.join(HERE, "index.html"), encoding="utf8") as f:
        html = f.read()
    new_id, jobs, none = FIRST_NEW, [], []
    for art in re.findall(r"<article.*?</article>", html, re.S):
        title = re.search(r"<h3>(.*?)</h3>", art)[1]
        m = re.search(r"In game:.*?#(\d+)", art)
        if m:
            cid = "%02d" % int(m[1])
        else:
            cid, new_id = str(new_id), new_id + 1
        urls = [u for u in re.findall(r'<img[^>]*?\ssrc="([^"]+)"', art) if u.startswith("http")]
        if not urls:
            none.append("%s %s" % (cid, title))
        for n, u in enumerate(urls, 1):
            ext = os.path.splitext(u.split("?")[0])[1].lower() or ".jpg"
            jobs.append((u, "%s_%d%s" % (cid, n, ext), title))
    if new_id != LAST_NEW + 1:
        sys.exit("index.html changed: new cars end at %d, expected %d" % (new_id - 1, LAST_NEW))
    return jobs, none


def main():
    jobs, none = plan()
    if "--list" in sys.argv:
        for u, name, title in jobs:
            print(name, "|", title, "|", u)
        print(len(jobs), "sheets. No sheet:", "; ".join(none))
        return
    os.makedirs(OUT, exist_ok=True)
    got, had, bad = 0, 0, []
    for u, name, title in jobs:
        path = os.path.join(OUT, name)
        if os.path.exists(path):
            had += 1
            continue
        try:
            req = urllib.request.Request(u, headers={"User-Agent": "Mozilla/5.0 (compatible; blueprint-fetch)"})
            with urllib.request.urlopen(req, timeout=30) as r:
                data = r.read()
            if not data.startswith(MAGIC):
                raise ValueError("not an image")
            with open(path, "wb") as f:
                f.write(data)
            got += 1
            print("ok  ", name, title)
        except Exception as e:
            bad.append("%s  %s  %s" % (name, u, e))
            print("FAIL", name, title, e)
        time.sleep(0.4)
    print("\n%d downloaded, %d already there, %d failed" % (got, had, len(bad)))
    for b in bad:
        print("  ", b)


main()
