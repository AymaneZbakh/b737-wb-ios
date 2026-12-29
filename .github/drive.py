"""Opens numbers with real clicks on the simulated iPad, without any test tool attached."""
import re, subprocess, sys, time
sim, out = sys.argv[1:3]
app = "com.zbakh.b737wb"
def run(*what): return subprocess.run(what, capture_output=True, text=True)
folder = run("xcrun", "simctl", "get_app_container", sim, app, "data").stdout.strip()
marks = open(out + "/marks.txt", "a")
def note(words): line = f"MARK {time.time():.3f} {words}"; print(line, flush=True); marks.write(line + "\n"); marks.flush()
def lines():
    try: return open(folder + "/Documents/probe.txt", encoding="utf-8").read().split("\n")
    except OSError: return []
def wait(pattern, start, limit):
    end = time.time() + limit
    while time.time() < end:
        for line in lines()[start:]:
            found = re.search(pattern, line)
            if found: return found
        time.sleep(0.4)
def click(x, y): run("./click", str(x), str(y))
def launch(*args):
    start = len(lines())
    run("xcrun", "simctl", "launch", "--terminate-running-process", sim, app, "-demo", "ok", "-appearance", "light", *args)
    found = wait(r"fields (.*)", start, 90)
    time.sleep(3)
    return [tuple(map(int, p.split(","))) for p in found[1].split(";") if p] if found else []

# First without any touch at all.
launch("-auto", "1"); note("app by code: wait"); time.sleep(14)
launch("-scene", "uikit", "-auto", "1"); note("plain uikit by code: wait"); time.sleep(14)

# Where on the Mac's screen is the iPad? Click twice and read what the app felt.
launch("-scene", "uikit"); felt = []
for x, y in [(0.43, 0.55), (0.59, 0.75)]:
    for attempt in range(3):
        start = len(lines()); at = run("./click", str(x), str(y)).stdout.split(); found = wait(r"touch (-?\d+),(-?\d+)", start, 12)
        if found: felt.append((float(at[0]), float(at[1]), int(found[1]), int(found[2]))); break
        time.sleep(2)
note(f"felt {felt}")
if len(felt) < 2: note("clicks do not arrive"); sys.exit()
(x1, y1, a1, b1), (x2, y2, a2, b2) = felt
sx, sy = (x2 - x1) / (a2 - a1), (y2 - y1) / (b2 - b1)
def tap(name, spot):
    note(name); click(x1 + (spot[0] - a1) * sx, y1 + (spot[1] - b1) * sy); time.sleep(5)

ways = [("old", ["-old", "1"]), ("FIXED", []), ("plain uikit", ["-scene", "uikit"]), ("old no row tap", ["-old", "1", "-off", "1"]),
        ("old no selecting", ["-old", "1", "-off", "2"]), ("old no redraw", ["-old", "1", "-off", "4"])]
for name, args in ways:
    plain = "-scene" in args; fields = launch(*args)
    if len(fields) < (1 if plain else 4): note(f"{name}: fields {fields}"); continue
    first = fields[0 if plain else 2]; blank = (first[0], first[1] + 300) if plain else (30, fields[0][1] - 45)
    tap(name + ": tap number", first)
    if not plain:
        tap(name + ": tap next number while open", fields[3])
        tap(name + ": tap next number once more", fields[3])
    tap(name + ": tap blank", blank)
    tap(name + ": tap number again", first)
    tap(name + ": tap same number while open", first)
for name, args in [("old", ["-old", "1"]), ("FIXED", [])]:
    fields = launch(*args)
    if len(fields) > 3: tap(name + ": tap title", (fields[2][0] - 190, fields[2][1]))
