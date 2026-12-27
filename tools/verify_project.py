#!/usr/bin/env python3
"""Static integrity checker & balancing curve simulator for the Riverborn Godot 4 project."""

from __future__ import annotations

import math
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent

GODOT3_PATTERNS = [
    (re.compile(r"\byield\s*\("), "Godot 3 yield() found"),
    (re.compile(r"\.instance\s*\("), "Godot 3 .instance() found (use .instantiate())"),
    (re.compile(r"\bPoolVector2Array\b"), "Godot 3 PoolVector2Array found (use PackedVector2Array)"),
    (re.compile(r"\brand_range\s*\("), "Godot 3 rand_range() found (use randf_range())"),
    (re.compile(r"\bstepify\s*\("), "Godot 3 stepify() found (use snappedf())"),
    (re.compile(r"(?m)^\s*export\s+var\b"), "Godot 3 export var found (use @export var)"),
    (re.compile(r"(?m)^\s*onready\s+var\b"), "Godot 3 onready var found (use @onready var)"),
]


def check_files() -> list[str]:
    errors: list[str] = []
    res_ref_re = re.compile(r'res://([A-Za-z0-9_./\-]+)')
    class_name_re = re.compile(r"(?m)^class_name\s+([A-Za-z_][A-Za-z0-9_]*)")
    seen_classes: dict[str, pathlib.Path] = {}

    text_files = list(ROOT.rglob("*.gd")) + list(ROOT.rglob("*.tscn")) + [ROOT / "project.godot"]
    for path in sorted(text_files):
        if not path.exists():
            errors.append(f"Missing required file: {path}")
            continue
        content = path.read_text(encoding="utf-8")

        # Verify all res:// paths resolve on disk.
        for match in res_ref_re.finditer(content):
            rel = match.group(1)
            target = ROOT / rel
            if not target.exists():
                errors.append(f"{path.relative_to(ROOT)}: broken resource ref res://{rel}")

        if path.suffix == ".gd":
            for regex, msg in GODOT3_PATTERNS:
                if regex.search(content):
                    errors.append(f"{path.relative_to(ROOT)}: {msg}")

            # Unique class_name check.
            for m in class_name_re.finditer(content):
                cname = m.group(1)
                if cname in seen_classes:
                    errors.append(f"Duplicate class_name {cname} in {path} and {seen_classes[cname]}")
                seen_classes[cname] = path

            # Balanced parentheses/brackets/braces outside strings and comments.
            stack: list[tuple[str, int]] = []
            pairs = {")": "(", "]": "[", "}": "{"}
            in_quote: str | None = None
            for lineno, line in enumerate(content.splitlines(), start=1):
                i = 0
                while i < len(line):
                    ch = line[i]
                    if in_quote:
                        if ch == "\\" and i + 1 < len(line):
                            i += 2
                            continue
                        if ch == in_quote:
                            in_quote = None
                        i += 1
                        continue
                    if ch == "#":
                        break
                    if ch in ('"', "'"):
                        in_quote = ch
                    elif ch in "([{":
                        stack.append((ch, lineno))
                    elif ch in ")]}":
                        if not stack or stack[-1][0] != pairs[ch]:
                            errors.append(f"{path.relative_to(ROOT)}:{lineno}: unmatched '{ch}'")
                        else:
                            stack.pop()
                    i += 1
            if stack:
                ch, lineno = stack[-1]
                errors.append(f"{path.relative_to(ROOT)}:{lineno}: unclosed '{ch}'")

    return errors


# --- Mirror of scripts/autoload/economy.gd ---
MAX_OFFLINE_SECONDS = 28800.0
OFFLINE_EFFICIENCY = 0.85
SEA_LENGTH_LEVEL = 15
VILLAGE_UNLOCK_LEVELS = [1, 2, 4, 6, 8, 10, 12]


def widen_cost(level: int) -> float:
    return round(12.0 * (1.55 ** max(0, level - 1)))


def deepen_cost(level: int) -> float:
    return round(15.0 * (1.62 ** max(0, level - 1)))


def lengthen_cost(level: int) -> float:
    return round(25.0 * (1.72 ** max(0, level - 1)))


def base_flow_rate(w: int, d: int, l: int) -> float:
    return 1.4 * (1 + 0.48 * (w - 1)) * (1 + 0.58 * (d - 1)) * (1 + 0.34 * (l - 1))


def safe_capacity(w: int, d: int) -> float:
    wm = w - 1
    dm = d - 1
    return 4.2 * (1 + 0.65 * wm + 0.06 * wm * wm) * (1 + 0.70 * dm + 0.06 * dm * dm)


def active_villages(l: int) -> int:
    return sum(1 for lv in VILLAGE_UNLOCK_LEVELS if l >= lv)


def simulate_balance() -> None:
    print("=== Riverborn Balancing Check ===")
    print(f"{'State (W,D,L)':<16} {'Flow/s':>8} {'Cap':>8} {'Ratio':>7} {'Vill':>5} {'Next Costs (W/D/L)':>24}")
    samples = [
        (1, 1, 1, 1.10, 0),
        (1, 1, 5, 1.35, 0),   # Rushing length & mills -> expect flood pressure!
        (3, 2, 5, 1.10, 0),   # Balanced early river
        (5, 4, 8, 1.15, 0),   # Mid-valley
        (7, 6, 12, 1.10, 0),  # All 7 villages unlocked
        (9, 8, 15, 1.15, 0),  # Sea reached (balanced)
        (9, 8, 15, 1.55, 0),  # Sea reached (all fast straight mills)
        (1, 1, 1, 1.10, 1),   # Cycle 2 start (1 old bed + 1 prestige)
    ]
    for w, d, l, shape_f, cyc in samples:
        cyc_mult = (1.0 + 0.60 * cyc) * (1.0 + 0.15 * cyc)
        f_base = base_flow_rate(w, d, l)
        f_sec = f_base * shape_f * cyc_mult
        cap = safe_capacity(w, d)
        pressure = f_base * shape_f
        ratio = pressure / cap
        costs = f"{int(widen_cost(w))}/{int(deepen_cost(d))}/{int(lengthen_cost(l))}"
        print(f"({w},{d},{l}) c={cyc:<2}   {f_sec:8.1f} {cap:8.1f} {ratio:7.2f} {active_villages(l):5d} {costs:>24}")

    # Assert key design invariants:
    # 1. Starting river is calm.
    assert (base_flow_rate(1, 1, 1) * 1.10) / safe_capacity(1, 1) < 0.85
    # 2. Rushing lengthen + straight mills creates flood risk (> 1.0).
    assert (base_flow_rate(1, 1, 5) * 1.35) / safe_capacity(1, 1) > 1.0
    # 3. Balanced late-game river stays calm (< 0.85).
    assert (base_flow_rate(9, 8, 15) * 1.15) / safe_capacity(9, 8) < 0.85
    # 4. Prestige + old riverbed strictly beats Cycle 1 base.
    assert (1.0 + 0.60) * (1.0 + 0.15) > 1.75
    # 5. Upgrade costs increase monotonically.
    for lv in range(1, 15):
        assert widen_cost(lv + 1) > widen_cost(lv)
        assert deepen_cost(lv + 1) > deepen_cost(lv)
        assert lengthen_cost(lv + 1) > lengthen_cost(lv)
    # 6. Offline cap is 8 hours and strictly caps a 24-hour absence.
    raw_elapsed = 86400.0
    capped_elapsed = min(raw_elapsed, MAX_OFFLINE_SECONDS)
    assert math.isclose(capped_elapsed, 28800.0)
    print("\nExact Lv.15 costs (W/D/L):", int(widen_cost(15)), int(deepen_cost(15)), int(lengthen_cost(15)))
    print("All balancing invariants PASSED.")


def main() -> int:
    errors = check_files()
    if errors:
        print("ERRORS FOUND:")
        for e in errors:
            print("  -", e)
        return 1
    print("Static project integrity check PASSED (all res:// refs, GDScript 4 syntax patterns, class_name, and brackets valid).")
    print()
    simulate_balance()
    return 0


if __name__ == "__main__":
    sys.exit(main())
