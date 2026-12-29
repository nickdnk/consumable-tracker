#!/usr/bin/env python3
"""Check the addon's hardcoded item -> buff mappings against client data (wago.tools DB2).

For every game version it dumps mappedItemBuffs (tools/dump_buffs.lua, run in the
consumable-tracker-test image) and checks that the item's Use spell is, or triggers, the mapped
buff and that the buff applies an aura. Items the client doesn't have are counted, not checked, and
pairs in CONFIRMED skip the link check.

Usage: tools/verify_buffs.py [--names] [variant...]   variants: era tbc wotlk forever (default all)
--names also lists mapped items and spells whose constant differs from the client's name.
Tables are cached like in tools/verify_enchants.py. Exit code 1 when any buff mismatches.
"""

import csv
import re
import subprocess
import sys

from verify_enchants import PRODUCTS, ROOT, build_of, client, table

VARIANTS = ["era", "tbc", "wotlk", "forever"]
SMALL_WORDS = {"OF", "THE"}
# (item, buff) pairs confirmed in game; the client data has no link from the food to its buff.
CONFIRMED = {
    (20516, 24870),  # Bobbing Apple
    (21254, 24870),  # Winter Veil Cookie
}

csv.field_size_limit(10**9)


def dump(variant):
    out = subprocess.run(
        ["docker", "run", "--rm", "-v", ROOT + ":/work", "-w", "/work", "--entrypoint", "lua5.1",
         "consumable-tracker-test", "tools/dump_buffs.lua", variant],
        check=True, capture_output=True, text=True).stdout
    rows = [line.split("\t") for line in out.splitlines()]
    return [(row[0], row[1], [int(n) for n in row[2:]]) for row in rows]


def reachable(spells, triggers):
    """The given spells plus everything they trigger, directly or through other spells."""
    seen, queue = set(spells), list(spells)
    while queue:
        for spell in triggers.get(queue.pop(), ()):
            if spell not in seen:
                seen.add(spell)
                queue.append(spell)
    return seen


def words(name):
    name = re.sub(r"[^A-Z0-9 ]", "", name.upper().replace("_", " ").replace("-", " "))
    return {w for w in name.split() if w not in SMALL_WORDS}


def verify(variant, check_names):
    build = build_of(PRODUCTS[variant])
    spells_of_item = client(build)[0]
    triggers, auras = {}, set()
    for effect in table(build, "SpellEffect"):
        spell = int(effect["SpellID"])
        if int(effect["EffectTriggerSpell"] or 0):
            triggers.setdefault(spell, set()).add(int(effect["EffectTriggerSpell"]))
        if int(effect["EffectAura"] or 0):
            auras.add(spell)
    names = {
        "item": {int(r["ID"]): r["Display_lang"] for r in table(build, "ItemSparse")},
        "spell": {int(r["ID"]): r["Name_lang"] for r in table(build, "SpellName")},
    }

    print("== %s (%s %s)" % (variant, PRODUCTS[variant], build))
    ok = missing = bad = 0
    differing = []
    for kind, name, ids in dump(variant):
        if kind != "buff":
            actual = names[kind].get(ids[0])
            if actual and not words(re.sub(r"_(\d+|FOREVER|SOD)$", "", name)) <= words(actual):
                differing.append("%s %s %s: %s" % (kind, ids[0], name, actual))
            continue
        item, buff = ids
        if item not in names["item"]:
            missing += 1
            continue
        found = reachable(spells_of_item.get(item, ()), triggers)
        if (buff in found or (item, buff) in CONFIRMED) and buff in auras:
            ok += 1
            continue
        bad += 1
        spells = ", ".join("%s %s" % (s, names["spell"].get(s)) for s in sorted(found))
        print("  FAIL item %-40s buff %s, client: %s" % ("%s %s" % (item, name), buff, spells or "none"))
    print("  %d ok, %d mismatch(es), %d not in this client" % (ok, bad, missing))
    if check_names:
        for line in differing:
            print("  name %s" % line)
    return bad


def main(argv):
    check_names = "--names" in argv
    variants = [a for a in argv if a != "--names"] or VARIANTS
    return 1 if sum([verify(v, check_names) for v in variants]) else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
