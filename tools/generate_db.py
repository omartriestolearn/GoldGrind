#!/usr/bin/env python3
"""Validate tools/mobs_source.json and compile Data/Mobs.lua."""
import argparse
import json
import math
import re
import sys
from pathlib import Path

SCRIPT_DIR = Path(__file__).resolve().parent
ADDON_ROOT = SCRIPT_DIR.parent
VALID_MAP_IDS = {
    int(value)
    for value in re.findall(r"^\s*\[(\d+)\]\s*=", (ADDON_ROOT / "Data/Zones.lua").read_text(encoding="utf-8"), re.M)
}


def is_integer(value):
    return type(value) is int


def is_number(value):
    return type(value) is int or (type(value) is float and math.isfinite(value))


def has_text(value):
    return isinstance(value, str) and bool(value.strip()) and all(ord(char) >= 32 for char in value)


def validate_mobs(data):
    if not isinstance(data, dict) or not isinstance(data.get("mobs"), list) or not data["mobs"]:
        return ["Root JSON must contain a non-empty 'mobs' array."]

    errors = []
    seen_mobs = set()
    for index, mob in enumerate(data["mobs"]):
        label = f"mobs[{index}]"
        if not isinstance(mob, dict):
            errors.append(f"{label}: expected an object.")
            continue

        if not has_text(mob.get("name")):
            errors.append(f"{label}: name must be a non-empty string without control characters.")
        if "subzone" in mob and not has_text(mob["subzone"]):
            errors.append(f"{label}: subzone must be a non-empty string without control characters.")

        npc = mob.get("id")
        if not is_integer(npc) or npc <= 0:
            errors.append(f"{label}: id must be a positive integer.")
        elif npc in seen_mobs:
            errors.append(f"{label}: duplicate mob id {npc}.")
        else:
            seen_mobs.add(npc)

        low, high = mob.get("minLevel"), mob.get("maxLevel")
        if not (is_integer(low) and is_integer(high) and 1 <= low <= high <= 63):
            errors.append(f"{label}: expected an integer level range between 1 and 63.")

        map_id = mob.get("mapID")
        if not is_integer(map_id) or map_id not in VALID_MAP_IDS:
            errors.append(f"{label}: unknown uiMapID {map_id!r}.")
        points = mob.get("spawns")
        if not isinstance(points, list) or not points:
            errors.append(f"{label}: expected at least one spawn coordinate.")
        else:
            for point in points:
                if not (isinstance(point, list) and len(point) == 2
                        and all(is_number(n) and 0 <= n <= 100 for n in point)):
                    errors.append(f"{label}: invalid spawn coordinate {point!r}.")

        raw_copper = mob.get("rawCopper", 0)
        if not is_integer(raw_copper) or raw_copper < 0:
            errors.append(f"{label}: rawCopper must be a non-negative integer.")

        drops = mob.get("drops", [])
        if not isinstance(drops, list):
            errors.append(f"{label}: drops must be an array.")
            continue

        seen_items = set()
        has_loot = False
        for i, drop in enumerate(drops):
            path = f"{label}.drops[{i}]"
            if not isinstance(drop, dict):
                errors.append(f"{path}: expected an object.")
                continue

            rate = drop.get("rate")
            if not is_number(rate) or not 0 <= rate <= 1:
                errors.append(f"{path}: rate must be a number between 0 and 1.")
            elif rate == 0:
                continue
            else:
                has_loot = True

            item = drop.get("id")
            if not is_integer(item) or item <= 0:
                errors.append(f"{path}: id must be a positive integer.")
            elif item in seen_items:
                errors.append(f"{path}: duplicate item id {item}.")
            else:
                seen_items.add(item)

            if not has_text(drop.get("name")):
                errors.append(f"{path}: name must be a non-empty string without control characters.")
            vendor = drop.get("vendor", 0)
            if not is_integer(vendor) or vendor < 0:
                errors.append(f"{path}: vendor must be a non-negative integer.")
            quantity = drop.get("quantity", 1)
            if not is_number(quantity) or quantity < 1:
                errors.append(f"{path}: quantity must be at least 1.")
            if "bop" in drop and not isinstance(drop["bop"], bool):
                errors.append(f"{path}: bop must be a boolean.")

        if not has_loot and raw_copper == 0:
            errors.append(f"{label}: expected a positive drop rate or raw copper.")

    return errors


def lua_text(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def compile_lua(data):
    mobs = sorted(data["mobs"], key=lambda m: (m["minLevel"], m["maxLevel"], m["name"], m["id"]))
    lines = [
        "-- GoldGrind: Compiled Mob & Loot Database",
        "-- Edit tools/mobs_source.json and run tools/generate_db.py to update.",
        "local _, GG = ...",
        "",
        "GG.Mobs = {",
    ]

    for mob in mobs:
        lines.extend((
            "    {",
            f'        id = {mob["id"]},',
            f'        name = {lua_text(mob["name"])},',
            f'        minLevel = {mob["minLevel"]},',
            f'        maxLevel = {mob["maxLevel"]},',
            f'        mapID = {mob["mapID"]},',
        ))
        if "subzone" in mob:
            lines.append(f'        subzone = {lua_text(mob["subzone"])},')
        spawns = ", ".join(f"{{ {x}, {y} }}" for x, y in mob["spawns"])
        lines.extend((
            f"        spawns = {{ {spawns} }},",
            f'        rawCopper = {mob.get("rawCopper", 0)},',
            "        drops = {",
        ))

        for drop in mob.get("drops", []):
            if drop["rate"] == 0:
                continue
            quantity = f', quantity = {drop["quantity"]}' if drop.get("quantity", 1) != 1 else ""
            bind = ", bop = true" if drop.get("bop") else ""
            lines.append(
                f'            {{ id = {drop["id"]}, name = {lua_text(drop["name"])}, '
                f'rate = {drop["rate"]}, vendor = {drop.get("vendor", 0)}{quantity}{bind} }},'
            )

        lines.extend(("        },", "    },"))

    return "\n".join((*lines, "}", ""))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--input", type=Path, default=SCRIPT_DIR / "mobs_source.json")
    parser.add_argument("--output", type=Path, default=ADDON_ROOT / "Data/Mobs.lua")
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--validate", action="store_true", help="Validate the JSON without generating Lua.")
    mode.add_argument("--check", action="store_true", help="Check that the generated Lua matches the JSON.")
    args = parser.parse_args()

    try:
        data = json.loads(args.input.read_text(encoding="utf-8"))
        errors = validate_mobs(data)
        if errors:
            print("\n".join(errors), file=sys.stderr)
            return 1

        print(f'Validated {len(data["mobs"])} farms.')
        if args.validate:
            return 0

        lua = compile_lua(data)
        if args.check:
            if not args.output.is_file() or args.output.read_text(encoding="utf-8") != lua:
                print(f"{args.output} is out of date. Run the generator to update it.", file=sys.stderr)
                return 1
            print("Generated Lua matches the source.")
        else:
            args.output.parent.mkdir(parents=True, exist_ok=True)
            args.output.write_text(lua, encoding="utf-8", newline="\n")
            print(f"Generated {args.output}.")
    except (OSError, ValueError) as err:
        print(err, file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
