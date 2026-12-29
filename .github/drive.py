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

# Touches go into the simulated iPad directly, in its own coordinates.
def tap(name, spot):
    note(name); done = run("axe", "tap", "-x", str(spot[0]), "-y", str(spot[1]), "--udid", sim)
    if done.returncode: note("tap failed: " + (done.stderr or done.stdout)[-300:].replace("\n", " "))
    time.sleep(5)

launch("-scene", "uikit"); start = len(lines()); tap("test touch", (400, 700))
felt = wait(r"touch (-?\d+),(-?\d+)", start, 10); note(f"felt {felt and felt[0]}")
if not felt: sys.exit()

ways = [("plain uikit", ["-scene", "uikit"]), ("plain swiftui", ["-scene", "swiftui"]), ("app", []), ("app no row tap", ["-off", "1"]),
        ("app no selecting", ["-off", "2"]), ("app no redraw", ["-off", "4"]), ("app all off", ["-off", "7"])]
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
fields = launch()
if len(fields) > 3: tap("app title: tap title", (fields[2][0] - 190, fields[2][1]))
