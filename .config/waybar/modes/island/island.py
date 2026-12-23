#!/usr/bin/env python3
# Dynamic-island content for waybar (custom module, return-type json).
#   compact:   workspace dots + time
#   expands for a few seconds on: workspace switch (workspace + window title),
#                                 track change (artist - title)
#   click (SIGUSR1): toggle the stats view (temps, mem, disk, date)
#   OLED: every few minutes the pill moves a few pixels (CSS classes shift-0..3)
import html, json, os, select, signal, subprocess, sys, time

RUN = os.environ.get("XDG_RUNTIME_DIR", "/tmp")
open(os.path.join(RUN, "waybar-island.pid"), "w").write(str(os.getpid()))
STATS = os.path.expanduser("~/.config/waybar/scripts/systemstats")
WS_SECONDS, MUSIC_SECONDS, SHIFT_EVERY = 3.0, 4.0, 180
SHOW_WHEN_IDLE = False   # False: island is hidden until a workspace switch (OLED)
MUSIC_POPUPS = False     # True: also pop up on track change

def palette():
    try:
        c = json.load(open(os.path.expanduser("~/.cache/wal/colors.json")))["colors"]
        return c["color4"], c["color8"]
    except Exception:
        return "#a8bc8a", "#525d47"

def esc(s, n):
    s = s or ""
    return html.escape(s if len(s) <= n else s[: n - 1] + "…")

workspaces, windows, focused_win = {}, {}, None
expanded_until, expanded_text, expanded_kind = 0.0, "", ""
stats_mode = False
last_out = None

def dots():
    a, d = palette()
    ws = sorted(workspaces.values(), key=lambda w: (w.get("output") or "", w["idx"]))
    out = []
    for w in ws:
        if w["is_active"]:
            out.append(f"<span color='{a}'>●</span>")
        elif w.get("active_window_id") is not None:
            out.append(f"<span color='{d}'>●</span>")
    return " ".join(out) or f"<span color='{a}'>●</span>"

def clock():
    return time.strftime("%-I:%M%P")

def render():
    global last_out
    now = time.monotonic()
    shift = f"shift-{int(time.time() // SHIFT_EVERY) % 4}"
    if stats_mode:
        try:
            st = subprocess.run([STATS], capture_output=True, text=True, timeout=3).stdout.strip()
        except Exception:
            st = ""
        disk = subprocess.run(["df", "-h", "--output=pcent", "/"], capture_output=True, text=True).stdout.split()[-1]
        text = f"{st}   󰣇 {disk}   {time.strftime('%a %b %-d')}  {clock()}"
        cls = ["expanded", "stats"]
    elif now < expanded_until:
        text, cls = expanded_text, ["expanded", expanded_kind]
    else:
        text, cls = (f"{dots()}   {clock()}" if SHOW_WHEN_IDLE else ""), ["compact"]   # empty text hides the module
    out = json.dumps({"text": text, "class": cls + [shift], "tooltip": time.strftime("%A, %B %-d")})
    if out != last_out:
        print(out, flush=True)
        last_out = out

def expand(kind, text, secs):
    global expanded_until, expanded_text, expanded_kind
    expanded_kind, expanded_text, expanded_until = kind, text, time.monotonic() + secs

def toggle_stats(*_):
    global stats_mode
    stats_mode = not stats_mode

signal.signal(signal.SIGUSR1, toggle_stats)

niri = subprocess.Popen(["niri", "msg", "-j", "event-stream"], stdout=subprocess.PIPE, text=True)
music = subprocess.Popen(["playerctl", "-F", "metadata", "--format", "{{status}}\t{{artist}}\t{{title}}"],
                         stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True)
streams = [niri.stdout, music.stdout]
initial = True
last_track = None
music_ready_at = time.monotonic() + 2    # don't pop the island for the track already playing at start

def ws_label():
    w = next((w for w in workspaces.values() if w["is_focused"]), None)
    title = windows.get(w.get("active_window_id")) if w else None
    a, _ = palette()
    num = f"<span color='{a}'>{w['idx'] if w else '?'}</span>"
    body = f"{num}   {esc(title, 60)}" if title else num
    return f"{dots()}    {body}    {clock()}"

render()
while True:
    timeout = 1.0
    if expanded_until > time.monotonic():
        timeout = min(timeout, expanded_until - time.monotonic())
    try:
        ready, _, _ = select.select(streams, [], [], max(0.05, timeout))
    except InterruptedError:
        ready = []
    for s in ready:
        line = s.readline()
        if not line:
            streams.remove(s)
            continue
        if s is niri.stdout:
            try:
                ev = json.loads(line)
            except ValueError:
                continue
            if "WorkspacesChanged" in ev:
                workspaces = {w["id"]: w for w in ev["WorkspacesChanged"]["workspaces"]}
            elif "WorkspaceActivated" in ev:
                wid, foc = ev["WorkspaceActivated"]["id"], ev["WorkspaceActivated"]["focused"]
                out = workspaces.get(wid, {}).get("output")
                for w in workspaces.values():
                    if w.get("output") == out:
                        w["is_active"] = w["id"] == wid
                    if foc:
                        w["is_focused"] = w["id"] == wid
                if not initial:
                    expand("workspace", ws_label(), WS_SECONDS)
            elif "WorkspaceActiveWindowChanged" in ev:
                e = ev["WorkspaceActiveWindowChanged"]
                if e["workspace_id"] in workspaces:
                    workspaces[e["workspace_id"]]["active_window_id"] = e["active_window_id"]
            elif "WindowsChanged" in ev:
                windows = {w["id"]: w["title"] for w in ev["WindowsChanged"]["windows"]}
                initial = False
            elif "WindowOpenedOrChanged" in ev:
                w = ev["WindowOpenedOrChanged"]["window"]
                windows[w["id"]] = w["title"]
                if expanded_kind == "workspace" and expanded_until > time.monotonic():
                    expanded_text = ws_label()
            elif "WindowClosed" in ev:
                windows.pop(ev["WindowClosed"]["id"], None)
        else:
            status, _, rest = line.rstrip("\n").partition("\t")
            artist, _, title = rest.partition("\t")
            track = (artist, title)
            if MUSIC_POPUPS and status == "Playing" and title and track != last_track and time.monotonic() > music_ready_at:
                a, _ = palette()
                who = f"{esc(artist, 24)} – " if artist else ""
                expand("music", f"<span color='{a}'>♪</span>  {who}{esc(title, 36)}", MUSIC_SECONDS)
            if title:
                last_track = track
    render()
