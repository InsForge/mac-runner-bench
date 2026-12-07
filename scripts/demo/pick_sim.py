#!/usr/bin/env python3
"""Print the UDID of an available simulator: pick_sim.py <device name> [runtime substring]."""
import json, subprocess, sys
want = sys.argv[1]
rt_want = (sys.argv[2] if len(sys.argv) > 2 else "").replace(".", "-")
devs = json.loads(subprocess.check_output(["xcrun", "simctl", "list", "devices", "available", "-j"]))["devices"]
hits = [(rt, d) for rt, ds in devs.items() for d in ds if d["name"] == want and rt_want in rt]
if not hits:
    sys.exit(f"no simulator named {want!r} on a runtime matching {rt_want!r}")
hits.sort(key=lambda h: h[0], reverse=True)
print(hits[0][1]["udid"])
