#!/usr/bin/env python3
"""Query the Warcraft DB JSON API (forever.warcraftdb.com by default).

Usage:
  tools/wdb.py search <text>            # items, spells, enchantments by name (max 10 hits)
  tools/wdb.py item <id> [<id>...]      # name, level, class + Use/Equip spell ids from tooltip
  tools/wdb.py spell <id> [<id>...]     # tooltip text, stats, effects, ranks
  tools/wdb.py enchant <id> [<id>...]   # enchantment name
  tools/wdb.py tab <node> <id> <tab>    # raw rows of a node tab (e.g. spell 758 ranks)
  tools/wdb.py raw <path>               # GET /api/<path>, print JSON
  tools/wdb.py db2 <table> <col>=<val> [<product>]
                                        # wago.tools DB2 rows, latest build of product (default wowf
                                        # = Forever), e.g. db2 SpellEffect SpellID=758

Options:
  --host <host>   other Warcraft DB site, e.g. classic.warcraftdb.com
"""

import csv
import io
import json
import re
import sys
import urllib.parse
import urllib.request

HOST = "forever.warcraftdb.com"


def get(path):
    url = "https://%s/api/%s" % (HOST, path.lstrip("/"))
    req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0", "Accept": "application/json"})
    with urllib.request.urlopen(req, timeout=20) as res:
        return json.load(res)


def strip_tags(html):
    return re.sub(r"\s+", " ", re.sub(r"<[^>]+>", " ", html or "")).strip()


def tooltip(kind, id_):
    try:
        return get("v1/tooltip/%s/%s" % (kind, id_))
    except Exception:  # unknown ids return an HTML page, not JSON
        return {}


def cmd_search(args):
    for r in get("v1/search?q=" + urllib.parse.quote(" ".join(args))):
        print("%-12s %-9s %s" % (r["type"], r["id"], r["name"]))


def cmd_item(args):
    for id_ in args:
        node = get("data/node/item/%s" % id_)["data"]
        tt = tooltip("item", id_)
        spells = re.findall(r'data-tooltip="spell:(\d+)"', tt.get("html", ""))
        print("item %s: %s" % (id_, node.get("name")))
        print("  class=%s/%s ilvl=%s req=%s source=%s enchantment=%s" % (
            node.get("item_class"), node.get("item_subclass"), node.get("item_level"),
            node.get("required_level"), node.get("source"), node.get("enchantment_id")))
        print("  spells=%s" % ",".join(spells))
        print("  tooltip: %s" % strip_tags(tt.get("html")))


def cmd_spell(args):
    for id_ in args:
        d = get("data/node/spell/%s" % id_)
        extra = d.get("extra") or {}
        print("spell %s: %s" % (id_, d["data"].get("name")))
        print("  stats: %s" % "; ".join("%s=%s" % (s["label"], s["value"]) for s in extra.get("spell_stats") or []))
        for e in extra.get("spell_effects") or []:
            print("  effect %s: %s aura=%s value=%s links=%s" % (
                e.get("index"), e.get("name"), e.get("aura"), e.get("value"), e.get("links")))
        tabs = {t["slug"]: t["count"] for t in d.get("tabs") or []}
        if tabs.get("ranks"):
            ranks = get("data/node/spell/%s/tab/ranks" % id_)["rows"]
            print("  ranks: %s" % ", ".join("%s (%s)" % (r["ID"], r.get("subtext")) for r in ranks))
        print("  tabs: %s" % tabs)
        print("  tooltip: %s" % strip_tags(tooltip("spell", id_).get("html")))


def cmd_enchant(args):
    for id_ in args:
        print("enchant %s: %s" % (id_, get("data/node/enchantment/%s" % id_)["data"]))


def cmd_tab(args):
    node, id_, tab = args
    print(json.dumps(get("data/node/%s/%s/tab/%s" % (node, id_, tab))["rows"], indent=1))


def cmd_raw(args):
    print(json.dumps(get(args[0]), indent=1))


def wago(path):
    req = urllib.request.Request("https://wago.tools/" + path, headers={"User-Agent": "Mozilla/5.0"})
    with urllib.request.urlopen(req, timeout=30) as res:
        return res.read().decode("utf-8")


def cmd_db2(args):
    table, filt = args[0], args[1]
    product = args[2] if len(args) > 2 else "wowf"
    col, val = filt.split("=", 1)
    build = json.loads(wago("api/builds"))[product][0]["version"]
    query = urllib.parse.urlencode({"build": build, "filter[%s]" % col: "exact:" + val})
    rows = list(csv.DictReader(io.StringIO(wago("db2/%s/csv?%s" % (table, query)))))
    print("%s build %s: %d row(s)" % (product, build, len(rows)))
    for row in rows:
        print("  " + ", ".join("%s=%s" % (k, v) for k, v in row.items() if v not in ("0", "", "0.0")))


def main(argv):
    global HOST
    if "--host" in argv:
        i = argv.index("--host")
        HOST = argv[i + 1]
        del argv[i:i + 2]
    if len(argv) < 2 or argv[0] not in COMMANDS:
        print(__doc__)
        return 1
    COMMANDS[argv[0]](argv[1:])
    return 0


COMMANDS = {
    "search": cmd_search,
    "item": cmd_item,
    "spell": cmd_spell,
    "enchant": cmd_enchant,
    "tab": cmd_tab,
    "raw": cmd_raw,
    "db2": cmd_db2,
}

if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
