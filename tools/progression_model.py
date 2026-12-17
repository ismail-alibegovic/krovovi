"""Offline, deterministic pacing scenarios, not observed retention.

One active session/day, three modeled Endless runs (3 minutes each).
Locked content is bought immediately in the specified order; alternate
city-first strategy is shown separately. Achievement coins are excluded.
"""
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[1]
text = (ROOT / "scripts/meta/collection_catalog.gd").read_text()
prices = {k: int(v) for k, v in re.findall(r'"([a-z]+)": \{"cost": (\d+)', text)}
START_UTC_WEEK = 2818
ITEMS = ["orange", "white", "tabby", "siamese", "calico", "istanbul", "paris"]
CITY_FIRST = ["orange", "istanbul", "paris"]
PROFILES = {
    "Beginner": ([(2, 0), (4, 0), (5, 0)], 0, 2, False),
    "Regular": ([(7, 0), (11, 1), (15, 1)], 3, 4, True),
    "Expert": ([(25, 4), (33, 5), (44, 7)], 6, 10, True),
}
def base(run):
    roofs, combos = run
    return 0 if roofs < 3 else roofs + combos * 2 + (3 if roofs >= 5 else 0)

def simulate(profile, compensated, items):
    (runs, daily_wins, streak, route_win) = profile
    coins, spent = 0, 0
    progress, claimed, best = 0, False, 0
    unlocked = {}
    for i in range(160):
        week, weekday = divmod(i, 7)
        if weekday == 0:
            progress, claimed = 0, False
        kind = (START_UTC_WEEK + week) % 5
        roofs = sum(r for r, _ in runs)
        grant = sum(map(base, runs))
        score = max(r + c * 4 for r, c in runs)
        coins += grant
        if compensated:
            if weekday < daily_wins:
                coins += 20
                roofs += 12
            if kind == 0:
                progress += roofs
            elif kind == 1:
                progress = max(progress, streak)
            elif kind == 2 and score > best:
                progress = 1
            elif kind == 3:
                progress += grant
            elif kind == 4 and route_win:
                progress = 10
            if not claimed and progress >= [35, 3, 1, 45, 10][kind]:
                claimed = True
                coins += 45
        best = max(best, score)
        for item in items:
            if item not in unlocked:
                if coins - spent < prices[item]:
                    break
                unlocked[item] = i + 1
                spent += prices[item]
        if len(unlocked) == len(items):
            break
    return [unlocked.get(item, ">160") for item in items]

for label, items in [("All cats first", ITEMS), ("Ginger, then cities", CITY_FIRST)]:
    for reward in [False, True]:
        print(label + ("; with modeled challenges" if reward else "; Endless only"))
        print("Profile | base coins/session | " + " | ".join(items))
        for profile, params in PROFILES.items():
            print(f"{profile} | {sum(map(base, params[0]))} | " + " | ".join(map(str, simulate(params, reward, items))))
