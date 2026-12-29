"""Prints the newest iPadOS runtime and an 11-inch iPad that runs on it."""
import json, subprocess
def ask(*what): return json.loads(subprocess.check_output(["xcrun", "simctl", "list", *what, "-j"]))
runtimes = [r for r in ask("runtimes")["runtimes"] if r["isAvailable"] and r["name"].startswith("iOS")]
runtimes.sort(key=lambda r: [int(n) for n in r["version"].split(".")])
r = runtimes[-1]
kinds = [d for d in r["supportedDeviceTypes"] if "iPad" in d["name"] and "11-inch" in d["name"]] or [d for d in r["supportedDeviceTypes"] if "iPad" in d["name"]]
print(r["identifier"], kinds[-1]["identifier"], r["version"])
