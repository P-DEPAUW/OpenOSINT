"""Public software topics only. Never fetch URLs supplied by search results."""
import json
import sqlite3
from datetime import datetime, timezone
from urllib.parse import urlencode
from urllib.request import Request, urlopen

from openosint.paths import home_dir


def read_json(url):
    with urlopen(Request(url, headers={"User-Agent": "OpenOSINT-SourceFinder"}), timeout=15) as response:
        return json.load(response)


def discover(topic):
    topic = topic.strip().lower()
    if topic not in TOPICS:
        raise ValueError("Kies een openbaar onderwerp uit de lijst.")
    now = datetime.now(timezone.utc)
    rows, errors = [], []
    try:
        query = urlencode(dict(q=topic + " archived:false", sort="stars", per_page=5))
        data = read_json("https://api.github.com/search/repositories?" + query)
        for repo in data["items"]:
            name = repo["full_name"]
            pushed = datetime.fromisoformat(repo["pushed_at"].replace("Z", "+00:00"))
            rows.append(dict(source="GitHub", name=name, url=repo["html_url"],
                             license=(repo.get("license") or {}).get("spdx_id"),
                             stars=repo["stargazers_count"], issues_and_prs=repo["open_issues_count"],
                             pushed=repo["pushed_at"], days_since_push=(now-pushed).days,
                             verified="repository metadata", price=None, runtime_verified=False))
    except (OSError, KeyError, TypeError, ValueError) as exc:
        errors.append("GitHub: " + type(exc).__name__)
    try:
        catalog = read_json("https://api.apis.guru/v2/list.json")
        for key, item in catalog.items():
            version = item["versions"][item["preferred"]]
            info = version["info"]
            if ("geocod" if topic == "geocoding" else topic) not in (key + " " + info.get("title","") + " " + str(info.get("x-apisguru-categories",[]))).lower():
                continue
            status = "catalog metadata"
            spec_url = version["swaggerUrl"]
            if spec_url.startswith("https://api.apis.guru/v2/specs/"):
                try:
                    spec = read_json(spec_url)
                    if (spec.get("openapi") or spec.get("swagger")) and spec.get("paths"):
                        status = "specification with operations"
                except (OSError, ValueError, AttributeError) as exc:
                    errors.append("Specification: " + type(exc).__name__)
            rows.append(dict(source="APIs.guru", name=key, url=version["swaggerUrl"],
                             license=(info.get("license") or {}).get("name"), updated=version.get("updated"),
                             verified=status, price=None, runtime_verified=False))
            if sum(r["source"] == "APIs.guru" for r in rows) >= 5:
                break
    except (OSError, KeyError, TypeError, ValueError) as exc:
        errors.append("APIs.guru: " + type(exc).__name__)
    folder = home_dir()
    folder.mkdir(mode=0o700, parents=True, exist_ok=True)
    db = sqlite3.connect(folder / "sources.sqlite3")
    try:
        with db:
            db.execute("CREATE TABLE IF NOT EXISTS sources(topic TEXT, url TEXT, checked TEXT, facts TEXT, PRIMARY KEY(topic,url))")
            for row in rows:
                db.execute("INSERT OR REPLACE INTO sources VALUES(?,?,?,?)",
                           (topic, row["url"], now.isoformat(), json.dumps(row)))
            history = [dict(checked=t, facts=json.loads(f)) for t,f in db.execute(
                "SELECT checked,facts FROM sources WHERE topic=? ORDER BY checked DESC,url LIMIT 20",(topic,))]
    finally:
        db.close()
    return dict(current=rows, errors=errors, history=history,
                note="Onbekende prijs of licentie is geen toestemming. Metadata bewijst geen werking.")


TOPICS = ["geocoding", "maps", "traffic", "weather", "transport", "satellite", "open data", "news", "images", "media", "archives", "environment"]
