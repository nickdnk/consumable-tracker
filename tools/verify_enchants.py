#!/usr/bin/env python3
"""Check the addon's hardcoded weapon enchant mappings against client data (wago.tools DB2).

For every game version it dumps mappedEnchantItems / mappedEnchantSpells (tools/dump_enchants.lua,
run in the consumable-tracker-test image) and checks per entry:
  enchant   item -> Use spell (ItemEffect) -> SpellEffect.EffectMiscValue_0 contains the mapped id
  duration  SpellItemEnchantment.Duration (seconds) / 60 where the client has that column (Forever);
            elsewhere the Wowhead tooltip text ("lasts for 30 minutes"), as the client keeps it
            server-side
  charges   SpellItemEnchantment.Charges (0 = none)

Usage: tools/verify_enchants.py [variant...]   variants: era sod tbc wotlk forever (default all)
Tables are cached in $TMPDIR/wago-cache per build. Exit code 1 when anything mismatches.
"""

import csv
import io
import json
import os
import re
import subprocess
import sys
import tempfile
import urllib.error
import urllib.parse
import urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CACHE = os.path.join(tempfile.gettempdir(), "wago-cache")
# SoD runs on the Classic Era client; Wrath = Titan Reforged (3.80), the expansion-2 client on wago.
PRODUCTS = {
    "era": "wow_classic_era",
    "sod": "wow_classic_era",
    "tbc": "wow_anniversary",
    "wotlk": "wow_classic_titan",
    "forever": "wowf",
}
# Wowhead tooltip site per variant (Forever is not on Wowhead).
WOWHEAD = {"era": "classic", "sod": "classic", "tbc": "tbc", "wotlk": "wotlk"}
ENCHANT_EFFECTS = {"54", "360"}  # ENCHANT_ITEM_TEMPORARY, Forever weapon imbue


def fetch(path):
    req = urllib.request.Request("https://wago.tools/" + path, headers={"User-Agent": "Mozilla/5.0"})
    with urllib.request.urlopen(req, timeout=120) as res:
        return res.read().decode("utf-8")


_builds = None


def build_of(product):
    global _builds
    if _builds is None:
        _builds = json.loads(fetch("api/builds"))
    return _builds[product][0]["version"]


def table(build, name):
    os.makedirs(CACHE, exist_ok=True)
    path = os.path.join(CACHE, "%s_%s.csv" % (build, name))
    if not os.path.exists(path):
        text = fetch("db2/%s/csv?%s" % (name, urllib.parse.urlencode({"build": build})))
        if text.startswith("{"):  # {"errors":"Table not found."}
            text = ""
        with open(path, "w") as f:
            f.write(text)
    with open(path) as f:
        return list(csv.DictReader(f))


DURATION_RE = re.compile(r"(?:lasts?|for)\s+(?:for\s+)?(\d+)\s*(hours?|hr|min(?:ute)?s?)\b", re.I)


def tooltip_minutes(site, kind, id_):
    """Duration in minutes from a Wowhead tooltip, or None when it states none."""
    os.makedirs(CACHE, exist_ok=True)
    path = os.path.join(CACHE, "wowhead_%s_%s_%s.json" % (site, kind, id_))
    if not os.path.exists(path):
        req = urllib.request.Request("https://nether.wowhead.com/%s/tooltip/%s/%s" % (site, kind, id_),
                                     headers={"User-Agent": "Mozilla/5.0"})
        try:
            with urllib.request.urlopen(req, timeout=30) as res:
                data = res.read().decode("utf-8")
        except urllib.error.HTTPError as err:
            if err.code != 404:
                raise
            data = "{}"  # not on Wowhead for this version
        with open(path, "w") as f:
            f.write(data)
    with open(path) as f:
        text = re.sub(r"<[^>]+>", " ", json.load(f).get("tooltip", ""))
    m = DURATION_RE.search(text)
    if not m:
        return None
    n = int(m.group(1))
    return n * 60 if m.group(2).lower().startswith("h") else n


def client(build):
    effects = table(build, "ItemEffect")
    spells_of_item = {}
    if effects and "ParentItemID" in effects[0]:
        for e in effects:
            spells_of_item.setdefault(int(e["ParentItemID"]), set()).add(int(e["SpellID"]))
    else:
        spell_of_effect = {int(e["ID"]): int(e["SpellID"]) for e in effects}
        for x in table(build, "ItemXItemEffect"):
            spell = spell_of_effect.get(int(x["ItemEffectID"]))
            if spell:
                spells_of_item.setdefault(int(x["ItemID"]), set()).add(spell)
    enchants_of_spell = {}
    for e in table(build, "SpellEffect"):
        if e["Effect"] in ENCHANT_EFFECTS:
            enchants_of_spell.setdefault(int(e["SpellID"]), set()).add(int(e["EffectMiscValue_0"]))
    enchants = {int(e["ID"]): e for e in table(build, "SpellItemEnchantment")}
    return spells_of_item, enchants_of_spell, enchants


def dump(variant):
    out = subprocess.run(
        ["docker", "run", "--rm", "-v", ROOT + ":/work", "-w", "/work", "--entrypoint", "lua5.1",
         "consumable-tracker-test", "tools/dump_enchants.lua", variant],
        check=True, capture_output=True, text=True).stdout
    rows = []
    for line in out.splitlines():
        kind, name, id_, enchant, duration, charges = line.split("\t")
        rows.append((kind, name, int(id_), int(enchant), duration and int(duration), charges and int(charges)))
    return rows


def verify(variant):
    build = build_of(PRODUCTS[variant])
    spells_of_item, enchants_of_spell, enchants = client(build)
    print("== %s (%s %s)" % (variant, PRODUCTS[variant], build))
    bad = 0
    unchecked = []
    for kind, name, id_, enchant, duration, charges in dump(variant):
        spells = spells_of_item.get(id_, set()) if kind == "item" else {id_}
        found = set().union(*(enchants_of_spell.get(s, set()) for s in spells)) if spells else set()
        problems = []
        if enchant not in found:
            problems.append("enchant %s, client %s" % (enchant, sorted(found) or "none"))
        row = enchants.get(enchant)
        if row is None:
            problems.append("enchant %s missing in client" % enchant)
        else:
            if "Duration" in row:
                client_min = int(row["Duration"]) / 60
                if client_min != duration:
                    problems.append("duration %s min, client %g" % (duration, client_min))
            else:
                tip = tooltip_minutes(WOWHEAD[variant], kind, id_)
                if tip is None:
                    unchecked.append("%s %s %s" % (kind, id_, name))
                elif tip != duration:
                    problems.append("duration %s min, tooltip %s" % (duration, tip))
            client_charges = int(row.get("Charges") or 0)
            if client_charges != (charges or 0):
                problems.append("charges %s, client %s" % (charges or 0, client_charges))
        label = "%s %s %s" % (kind, id_, name)
        if problems:
            bad += 1
            print("  FAIL %-50s %s" % (label, "; ".join(problems)))
    for label in unchecked:
        print("  ?    %-50s duration not in tooltip, unchecked" % label)
    print("  %s" % ("all ok" if not bad else "%d mismatch(es)" % bad))
    return bad


def main(argv):
    variants = argv or list(PRODUCTS)
    return 1 if sum(verify(v) for v in variants) else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
