#!/bin/bash
# SPDX-FileCopyrightText: 2026 Clemens Wasser
# SPDX-License-Identifier: GPL-2.0-or-later
# Render the README demos from a real Plasma desktop (plasmashell, Dolphin) in isolated headless
# KWin sessions, using the effect from build/:
#   docs/genie-demo.webp        looping 60 fps minimize/restore
#   docs/genie-directions.webp  2x2 grid of panels on the bottom, top, left and right edge
#
# usage: tools/render_demo.sh
#
# Each session freezes the animation at a list of progress values (GENIE_DEBUG_PROGRESS) and the
# effect dumps every one (GENIE_DEBUG_DUMP). The sessions use their own HOME and XDG dirs and never
# touch the running desktop. Needs plasma-workspace, dolphin, ImageMagick and ffmpeg (libwebp).
# Work files go to build/demo.
set -u

here=$(cd "$(dirname "$0")/.." && pwd)
work=$here/build/demo
W=2560 H=1600 SCALE=2
qdbus=$(command -v qdbus6 || command -v qdbus-qt6 || command -v qdbus)

# --- one session: render_demo.sh --session OUT%1.png P0,P1,...  (env: PANEL WX WY) ----------------
if [ "${1:-}" = --session ]; then
    out=$(realpath -m "$2"); p=$3
    count=$(tr ',' '\n' <<< "$p" | wc -l)
    last=$(printf "${out//%1/%02d}" $((count - 1)))
    tmp=$(mktemp -d "$work/run.XXXXXX")
    # Wayland and D-Bus sockets need a short path (108 bytes), so the runtime dir is under /run/user.
    rt=$(mktemp -d -p "/run/user/$(id -u)" genie-demo.XXXX)
    mkdir -p "$tmp"/{home/Pictures,config,data,cache,state}

    cleanup() {
        # KWin has file capabilities, so its environ is unreadable: stop it by its recorded PID,
        # or it keeps respawning helpers. Then stop the D-Bus activated helpers that outlive
        # dbus-run-session, found by this session's config dir.
        [ -f "$tmp/kwin.pid" ] && kill -9 "$(cat "$tmp/kwin.pid")" 2>/dev/null
        for round in 1 2 3 4 5; do
            pids=$(for pid in $(pgrep -u "$(id -u)"); do
                { tr '\0' '\n' < "/proc/$pid/environ"; } 2>/dev/null |
                    grep -qx "XDG_CONFIG_HOME=$tmp/config" && echo "$pid"
            done)
            [ -z "$pids" ] && break
            kill -9 $pids 2>/dev/null
            sleep 0.5
        done
        [ -n "${KEEP:-}" ] && rm -rf "$rt" || rm -rf "$tmp" "$rt"
    }
    trap cleanup EXIT

    for name in Next Flow Honeywave Kite Patak ScarletTree MilkyWay Mountain Opal Canopee Cascade Volna; do
        f=$(ls /usr/share/wallpapers/$name/contents/images/*.{png,jpg} 2>/dev/null | head -1)
        [ -n "$f" ] && magick "$f" -resize 800x "$tmp/home/Pictures/$name.jpg"
    done
    # Only Home, Pictures and Trash: hide the device groups, which would list the host's disks.
    cat > "$tmp/data/user-places.xbel" <<XBEL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE xbel>
<xbel xmlns:bookmark="http://www.freedesktop.org/standards/desktop-bookmarks" xmlns:kdepriv="http://www.kde.org/kdepriv" xmlns:mime="http://www.freedesktop.org/standards/shared-mime-info">
 <info>
  <metadata owner="http://www.kde.org">
   <kde_places_version>4</kde_places_version>
   <GroupState-Devices-IsHidden>true</GroupState-Devices-IsHidden>
   <GroupState-RemovableDevices-IsHidden>true</GroupState-RemovableDevices-IsHidden>
   <GroupState-RemoteDevices-IsHidden>true</GroupState-RemoteDevices-IsHidden>
   <GroupState-Remote-IsHidden>true</GroupState-Remote-IsHidden>
  </metadata>
 </info>
 <bookmark href="file://$tmp/home"><title>Home</title><info><metadata owner="http://freedesktop.org"><bookmark:icon name="user-home"/></metadata></info></bookmark>
 <bookmark href="file://$tmp/home/Pictures"><title>Pictures</title><info><metadata owner="http://freedesktop.org"><bookmark:icon name="folder-pictures"/></metadata></info></bookmark>
 <bookmark href="trash:/"><title>Trash</title><info><metadata owner="http://freedesktop.org"><bookmark:icon name="user-trash"/></metadata></info></bookmark>
</xbel>
XBEL
    # A fresh config makes kded start the Welcome Center: mark this Plasma version as seen.
    printf '[General]\nLastSeenVersion=%s\n' "$(plasmashell --version | awk '{ print $2 }')" \
        > "$tmp/config/plasma-welcomerc"
    cat > "$tmp/config/kwinrc" <<CFG
[Wayland]
VirtualKeyboardEnabled=false
InputMethod=

[Plugins]
genieEnabled=true
magiclampEnabled=false
squashEnabled=false
CFG
    cat > "$tmp/place.js" <<JS
function place(w) {
    if (w.resourceClass == "org.kde.dolphin") {
        w.frameGeometry = {x: ${WX:-340}, y: ${WY:-90}, width: 720, height: 470};
    }
}
workspace.windowList().forEach(place);
workspace.windowAdded.connect(place);
JS
    cat > "$tmp/minimize.js" <<JS
workspace.windowList().forEach(function (w) { if (w.resourceClass == "org.kde.dolphin") w.minimized = true; });
JS

    # Upstream Plasma's launcher icon instead of the distribution's, and the requested panel edge.
    panel_js='var panel = panels()[0];
panel.widgets("org.kde.plasma.kickoff").forEach(function (w) {
    w.currentConfigGroup = ["General"]; w.writeConfig("icon", "start-here-kde-symbolic"); });'
    [ -n "${PANEL:-}" ] && panel_js+=" panel.location = \"$PANEL\";"

    rm -f "${out%%%1*}"*
    # No DISPLAY and no X fallback: nothing started in the session may reach the host's desktop.
    env -u DISPLAY -u WAYLAND_DISPLAY QT_QPA_PLATFORM=wayland HOME=$tmp/home XDG_CONFIG_HOME=$tmp/config XDG_DATA_HOME=$tmp/data XDG_CACHE_HOME=$tmp/cache \
    XDG_STATE_HOME=$tmp/state XDG_RUNTIME_DIR=$rt timeout 90 dbus-run-session -- bash -c "
      KWIN_EFFECTS_FORCE_ANIMATIONS=1 QT_PLUGIN_PATH='$here/build/bin':/usr/lib64/qt6/plugins \
        GENIE_DEBUG_PROGRESS='$p' GENIE_DEBUG_DUMP='$out' \
        KWIN_COMPOSE=O2ES kwin_wayland --virtual --width $W --height $H --socket wayland-demo > '$tmp/kwin.log' 2>&1 &
      echo \$! > '$tmp/kwin.pid'
      for i in \$(seq 50); do [ -S '$rt/wayland-demo' ] && break; sleep 0.1; done
      export WAYLAND_DISPLAY=wayland-demo
      # Services D-Bus starts on demand (activity manager, portals) must find the headless display.
      dbus-update-activation-environment WAYLAND_DISPLAY QT_QPA_PLATFORM
      kscreen-doctor output.1.scale.$SCALE
      '$qdbus' org.kde.KWin /Scripting org.kde.kwin.Scripting.loadScript '$tmp/place.js' place
      '$qdbus' org.kde.KWin /Scripting org.kde.kwin.Scripting.start
      plasmashell --no-respawn > '$tmp/plasma.log' 2>&1 &
      shell=\$!
      for i in \$(seq 100); do '$qdbus' org.kde.plasmashell /PlasmaShell >/dev/null 2>&1 && break; sleep 0.1; done
      sleep 3
      plasma-apply-wallpaperimage '$work/wallpaper.png'
      '$qdbus' org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript '$panel_js'
      sleep 2
      dolphin --new-window '$tmp/home/Pictures' > '$tmp/dolphin.log' 2>&1 &
      app=\$!
      sleep 10
      '$qdbus' org.kde.KWin /Scripting org.kde.kwin.Scripting.loadScript '$tmp/minimize.js' minimize
      '$qdbus' org.kde.KWin /Scripting org.kde.kwin.Scripting.start
      # The effect writes OUT.json after the PNG, so the last JSON means every PNG is complete.
      for i in \$(seq 300); do [ -f '$last.json' ] && break; sleep 0.1; done
      # Clients first: they abort (and dump core) if the compositor disappears under them.
      kill \$app \$shell; sleep 1
      kill \$(cat '$tmp/kwin.pid')
    " > "$tmp/session.log" 2>&1 < /dev/null
    [ -f "$last.json" ] && magick identify "$last" > /dev/null 2>&1
    exit
fi

# --- main ----------------------------------------------------------------------------------------
for tool in kwin_wayland plasmashell dolphin kscreen-doctor plasma-apply-wallpaperimage magick ffmpeg; do
    command -v "$tool" > /dev/null || { echo "missing: $tool" >&2; exit 1; }
done
[ -n "$qdbus" ] || { echo "missing: qdbus" >&2; exit 1; }
[ -f "$here/build/bin/kwin/effects/plugins/genie.so" ] || { echo "build the effect first" >&2; exit 1; }

rm -rf "$work"; mkdir -p "$work"/{frames,fixed,seq,dirs}
magick /usr/share/wallpapers/Next/contents/images/5120x2880.png -resize ${W}x${H}^ \
    -gravity center -extent ${W}x${H} "$work/wallpaper.png"

session() {
    for try in 1 2 3; do "$here/tools/render_demo.sh" --session "$@" && return 0; done
    echo "failed: $1" >&2; return 1
}

# Minimize at p = i/30 (500 ms at 60 fps; restore plays the timeline backward), and one frame per
# other panel edge for the grid. The bottom tile reuses the hero's p = 0.5 frame.
session "$work/frames/f%1.png" "$(seq 0 30 | awk '{ printf "%s%g", (NR > 1 ? "," : ""), $1 / 30 }')" &
PANEL=top WY=220 session "$work/dirs/top%1.png" 0.5 &
PANEL=left WX=440 session "$work/dirs/left%1.png" 0.5 &
PANEL=right WX=180 session "$work/dirs/right%1.png" 0.5 &
wait
for f in "$work"/frames/f30.png "$work"/dirs/{top,left,right}00.png; do
    [ -f "$f" ] || { echo "missing $f" >&2; exit 1; }
done

# The panel clock can tick during the session: paste one frame's clock corner onto all of them.
magick "$work/frames/f30.png" -crop 300x120+2260+1440 +repage "$work/clock.png"
for f in "$work"/frames/f*.png; do
    magick "$f" "$work/clock.png" -geometry +2260+1440 -composite -resize 1280x "$work/fixed/$(basename "$f")"
done
n=0
add() { n=$((n + 1)); ln -s "$work/fixed/$1.png" "$work/seq/$(printf %04d $n).png"; }
for i in $(seq 1 60); do add f00; done                       # 1.0 s open
for i in $(seq -w 0 30); do add "f$i"; done                  # 0.5 s minimize
for i in $(seq 1 42); do add f30; done                       # 0.7 s minimized
for i in $(seq -w 29 -1 1); do add "f$i"; done               # 0.5 s restore
ffmpeg -v error -y -framerate 60 -i "$work/seq/%04d.png" -c:v libwebp_anim -lossless 0 -q:v 80 \
    -compression_level 6 -preset picture -loop 0 "$here/docs/genie-demo.webp" || exit 1

magick montage "$work"/frames/f15.png "$work"/dirs/{top,left,right}00.png -resize 636x -tile 2x \
    -geometry +4+4 -background none -quality 85 -define webp:method=6 "$here/docs/genie-directions.webp" || exit 1

ls -l "$here/docs/genie-demo.webp" "$here/docs/genie-directions.webp"
