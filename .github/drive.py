"""Opens numbers with real clicks on the simulated iPad, without any test tool attached."""
import re, subprocess, sys, time
sim, out = sys.argv[1:3]
app = "com.zbakh.b737wb"
def run(*what): return subprocess.run(what, capture_output=True, text=True)
folder = run("xcrun", "simctl", "get_app_container", sim, app, "data").stdout.strip()
marks = open(out + "/marks.txt", "a")
def note(words): line = f"MARK {time.time():.3f} {words}"; print(line, flush=True); marks.write(line + "\n"); marks.flush()
def lines():
    try: return open(folder + "/Documents/probe.txt", encoding="utf-8").read().splitlines()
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


def aim():
    """Which place on the Mac's screen is which place on the iPad? Click three times and read what the app felt."""
    launch("-scene", "uikit"); felt = []
    for x, y in [(0.43, 0.45), (0.59, 0.45), (0.5, 0.65)]:
        for attempt in range(3):
            start = len(lines()); at = run("./click", str(x), str(y)).stdout.split(); found = wait(r"touch (-?\d+),(-?\d+)", start, 12)
            if found: felt.append((float(at[0]), float(at[1]), int(found[1]), int(found[2]))); break
            time.sleep(2)
    note(f"felt {felt}")
    if len(felt) < 3: note("clicks do not arrive"); return None
    (x0, y0, a0, b0), (x1, y1, a1, b1), (x2, y2, a2, b2) = felt
    det = (a1 - a0) * (b2 - b0) - (a2 - a0) * (b1 - b0)
    if not det: note("the three clicks are on one line"); return None
    def place(a, b):
        u = ((a - a0) * (b2 - b0) - (a2 - a0) * (b - b0)) / det; v = ((a1 - a0) * (b - b0) - (a - a0) * (b1 - b0)) / det
        return x0 + u * (x1 - x0) + v * (x2 - x0), y0 + u * (y1 - y0) + v * (y2 - y0)
    return place

def scenario(side, place, ways):
    def tap(name, spot): note(f"{side} {name}"); click(*place(*spot)); time.sleep(4)
    for name, args in ways:
        fields = launch(*args)
        if len(fields) < 4: note(f"{side} {name}: fields {fields}"); continue
        first, second, blank = fields[2], fields[3], (30, fields[0][1] - 45)
        start = len(lines())
        tap(name + ": tap number", first)
        pad = next((m for line in reversed(lines()[start:]) for m in [re.search(r"\((-?\d+),(-?\d+),267x261\)", line)] if m), None)
        if pad: tap(name + ": press 5 on the pad", (int(pad[1]) + 133, int(pad[2]) + 100))
        else: note(f"{side} {name}: no small pad to press")
        tap(name + ": tap next number while open", second)
        tap(name + ": tap next number once more", second)
        tap(name + ": tap blank", blank)
        tap(name + ": tap first number again", first)
        tap(name + ": tap blank again", blank)
        tap(name + ": tap same number again", first)
        tap(name + ": tap same number while open", first)
        tap(name + ": tap same number once more", first)
        # As quickly as a person: one tap closes the pad, the next opens another number.
        for turn, spot in enumerate([second, first, second]):
            note(f"{side} {name}: quick {turn + 1}"); click(*place(*spot)); time.sleep(0.45); click(*place(*spot)); time.sleep(3)

new, same = ("new field", ["-way", "3"]), ("same field", ["-way", "1"])
place = aim()
if place: scenario("upright", place, [new, same])
run("./click", "turn"); time.sleep(6)
place = aim()
if place: scenario("sideways", place, [new, same])
