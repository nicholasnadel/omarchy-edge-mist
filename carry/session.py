"""Own one opt-in scroll session. Closing the widget service ends the trial."""
import hashlib
import json
import os
from pathlib import Path
import select
import shutil
import signal
import socket
import subprocess
import sys
import tempfile
import time

os.environ["PATH"] = "/usr/bin:/bin"
source = Path(__file__).resolve().parent
runtime = Path(os.environ["XDG_RUNTIME_DIR"])
instance = os.environ["HYPRLAND_INSTANCE_SIGNATURE"]


def ctl(*args):
    return subprocess.check_output(["hyprctl", *args], text=True, timeout=5).strip()


def loaded():
    return any(p["name"] == "edge-mist-carry" for p in json.loads(ctl("-j", "plugin", "list")))


def validate():
    pid = next(i["pid"] for i in json.loads(ctl("-j", "instances")) if i["instance"] == instance)
    if not Path(f"/proc/{pid}/exe").samefile("/usr/bin/Hyprland") or ctl("configerrors") or loaded():
        raise RuntimeError("Check the running compositor, configuration and other scroll sessions")
    config = Path.home() / ".config"
    text = (config / "hypr/input.lua").read_text()
    natural = (source.parent / "natural.lua").read_text()
    other = text.replace(natural, "").replace((source.parent / "float-up.lua").read_text(), "")
    if text.count(natural) != 1 or any("hl.gesture" in line for line in other.splitlines()
                                       if not line.lstrip().startswith("--")):
        raise RuntimeError("Enable stock Edge Mist horizontal bindings first")
    prefs = config / "omarchy/edge-mist.json"
    if prefs.exists() and json.loads(prefs.read_text()).get("natural", True) is not True:
        raise RuntimeError("Enable Natural swipes first")


def active():
    return ctl("repl", 'return edge_mist_scroll == true and type(hl.plugin.edge_mist.carry) == "function"') == "true"


def build():
    files = ["build", "carry.cpp", "Scroll.hpp", "test_scroll.cpp", "gesture.lua", "test.lua"]
    # Reuse a tested binary for repeat toggles in this compositor instance.
    digest = hashlib.sha256(instance.encode())
    for name in files:
        digest.update((source / name).read_bytes())
    cache = runtime / ("edge-mist-scroll-" + digest.hexdigest()[:24])
    if not cache.exists():
        with tempfile.TemporaryDirectory(dir=runtime) as tmp:
            for name in files:
                shutil.copyfile(source / name, Path(tmp) / name)
            for command in [["lua", "test.lua"], ["g++", "-std=c++23", "test_scroll.cpp", "-o", "test-scroll"],
                            ["./test-scroll"], ["bash", "build"]]:
                subprocess.run(command, cwd=tmp, stdout=sys.stderr, check=True)
            (Path(tmp) / "test-scroll").unlink()
            Path(tmp).rename(cache)
    return cache


def run():
    validate()
    folder = build()
    validate()
    plugin = str(folder / "carry.so")
    script = """
assert(hl.plugin.edge_mist and hl.plugin.edge_mist.carry and not edge_mist_scroll)
for _,dir in ipairs({"left","right"}) do
    hl.gesture({fingers=4,direction=dir,action="unset"})
end
""" + (folder / "gesture.lua").read_text() + "\nedge_mist_scroll=true"
    with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as events:
        events.connect(str(runtime / "hypr" / instance / ".socket2.sock"))
        if select.select([sys.stdin], [], [], 0)[0]:
            return
        try:
            if ctl("plugin", "load", plugin) != "ok":
                raise RuntimeError("Could not load scroll plugin")
            # Loading a native plugin schedules a config reload. Bind only after it.
            events.settimeout(4)
            pending = b""
            while b"configreloaded>>" not in pending:
                chunk = events.recv(8192)
                if not chunk:
                    return
                pending = pending[-32:] + chunk
            if ctl("configerrors") or ctl("eval", script) != "ok" or not active() or ctl("configerrors"):
                raise RuntimeError("Could not activate scroll gestures")
            pending = b""
            print("ready", flush=True)
            # A stop request, shell exit, config reload or logout ends the session.
            while True:
                ready = select.select([events, sys.stdin], [], [])[0]
                if sys.stdin in ready:
                    return
                chunk = events.recv(8192)
                if not chunk:
                    return
                pending = pending[-32:] + chunk
                if b"configreloaded>>" in pending and not active():
                    return
        finally:
            if loaded():
                ctl("eval", 'if hl.plugin.edge_mist then hl.plugin.edge_mist.carry("cancel") end')
                if ctl("plugin", "unload", plugin) != "ok":
                    raise RuntimeError("Could not unload scroll plugin")
                time.sleep(.4)
                if ctl("repl", "return edge_mist_scroll == true") == "true":
                    ctl("reload")


def terminate(*_):
    raise SystemExit(0)


if __name__ == "__main__":
    signal.signal(signal.SIGTERM, terminate)
    run()
