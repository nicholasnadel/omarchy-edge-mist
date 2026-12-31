# Edge Mist for Omarchy

> **Window scroll trial** — This branch adds an opt-in four-finger glide
> with destination labels. The standard install below tracks `main`.
> See the [trial guide](carry/README.md) to test this branch in a disposable
> session. The trial loads native code that can crash Hyprland.

Edge Mist shows what your next swipe will do. Three fingers light up the
screen edge. Four fingers outline the window you’re moving or expanding.
Swipe farther to extend the effect or faster to brighten it. The overlay
ignores clicks, takes no focus and fades when you lift your fingers.

![Four fingers move a window, toggle fullscreen or float a tile. Three fingers switch workspaces.](preview.gif)

The animation shows **Guided** mode on workspace 2 with natural swipes
and the optional four-finger up gesture enabled. It uses the plugin’s real effects with simulated swipes and sample
windows. Mix any of **eight palettes** with **four styles**.

## Install

**Experimental.** Tested on ARM64 with Omarchy Edge 4.6, Hyprland 0.57.2
and Quickshell 0.3.2. Use the built-in Omarchy bar and a multi-touch trackpad.

```sh
omarchy plugin add https://github.com/nicholasnadel/omarchy-edge-mist.git --enable
```

1. Click the **wave icon** on the bar. Preview the styles or choose a feedback mode.
   Right-click the icon to pause or resume the overlay.
2. Choose **Build listener** for swipe feedback. The helper compiles and tests
   the [native listener](listener.cpp) locally before loading it into Hyprland.
   Review it first, since a faulty native plugin can crash the compositor.
   No root access or input group membership is needed. A matching build loads
   automatically on later logins.
3. Optionally choose **Natural swipes → Set up → Install** to change workspace
   direction. See [Edges and direction](#edges-and-direction) first if you
   use custom gestures.
4. To lift a window out of its tile, choose **Four fingers up → Enable → Confirm**.
   This is optional and independent of Natural swipes.

### Dependencies

Building requires matching Hyprland headers, g++, pkg-config, hyprutils,
hyprgraphics, jq, Bash and coreutils. The optional bindings helper uses
Python 3 and Omarchy's Lua gestures. The compiled Qt shader is included.

```sh
pacman -Q hyprland hyprutils hyprgraphics gcc pkgconf jq bash coreutils python
```

Hyprland's C++ API can change. After upgrading, sign in to the updated
compositor and rebuild if prompted. To see compiler errors in a terminal,
run `bash ~/.config/omarchy/plugins/io.github.nicholasnadel.edge-mist/bridge build`.
This also loads the listener on success.

## Settings

<img src="preview.png" width="960" alt="Edge Mist settings and four-finger up previews for Float window and Tile window">

| Style | What moves |
| --- | --- |
| Mist | Ribbons of translucent smoke |
| Cloud | A rolling sheet of glowing points |
| Dither | A pixel wave with a 4×4 ordered halftone |
| Terrain | A wireframe landscape with a bright ridge |

**Theme** follows Omarchy's palette, using different colors for three and four
fingers. **Accent** uses just the theme accent. **Amber** has a fixed phosphor
look. **Iridescent** shifts from mint through violet to rose as you swipe.
Four fingers reverse the color sweep.

The second row offers four retro palettes. Use the swatches to compare
colors, then pick any style and preview it with either finger count.

| Palette | Appearance |
| --- | --- |
| Odyssey | A luminous core inside a scarlet halo with icy blue edges |
| Stargate | Cyan, violet and magenta rays with white highlights |
| Rally | Diagonal racing stripes in yellow, orange, red and cream |
| Studio 79 | Four broad bands of poppy red, lemon, pink and electric blue |

### Gesture feedback

Open the wave icon and choose **Gesture feedback**. **Guided** shows the
action as soon as the swipe direction is clear. A short flick leaves a
brief hint, even at low effect intensity. Pick **Edges** to keep the original effect.

| Mode | What you see |
| --- | --- |
| Guided | Screen or window effects with action labels |
| Subtle | The same effects without labels |
| Minimal | A simple line or window outline |
| Edges | The selected style at the screen edge for both finger counts |

| Swipe | Omarchy action |
| --- | --- |
| Three sideways | Switch workspaces |
| Three up or down | Toggle the AI console or open the Omarchy menu |
| Four sideways | Move the focused window to another workspace |
| Four up (opt-in) | Float the focused tile or return a floating window to the layout |
| Four down | Enter or leave fullscreen |

When entering fullscreen, the border brightens most on the sides that
have farther to expand. Leaving fullscreen draws the outline inward.
If window geometry is unavailable, a generic hint appears on the display edge.

Labels assume standard Omarchy gestures or the optional Edge Mist bindings.
Workspace numbers are estimates for a single display with numbered
workspaces. Hyprland decides whether a gesture completes.

**Effects for** enables or mutes feedback for each finger count.

The listener sends three- and four-finger swipe events over a local runtime
socket. The overlay reads the focused window bounds and workspace from
Hyprland. Its animation clock stops when idle and respects reduced motion.
Preferences live in
`~/.config/omarchy/edge-mist.json` outside the plugin folder.

### Window scroll trial

Choose **Gesture feedback → Window scroll · Trial** in the wave menu to
glide a tiled window over the moving workspace boundary. Keep **Guided**
for destination labels. The trial needs Natural swipes, four-finger feedback,
animations and Hyprland 0.57.2 with matching Lua and compositor headers.
The first switch builds and loads a native plugin that can crash the session.
Save work first. Switching it off or reloading Hyprland restores normal swipes.
See [the trial guide](carry/README.md) for placement and limitations.

## Edges and direction

**Screen edges** filters gestures by their display edge before drawing a
window outline. **Same** follows finger motion. **Opposite** lights the other
side. By default a left swipe
lights the right edge, a right swipe lights the left, and vertical effects
follow your fingers. Four fingers up stays dark until enabled.
These controls only change the visual feedback.

**Four fingers up** is off by default. Enable it in the wave menu to toggle
floating and tiling, just like Super + T. Select **Disable → Confirm** in the
same row to remove only this binding. Down keeps its stock fullscreen action.

**Natural swipes** changes which horizontal swipe advances to the next workspace.
On means left advances. Off restores Omarchy's right-to-advance direction.
Three fingers switch workspaces and four fingers take the active window along.
Pausing effects leaves installed bindings active. Reset restores visual
defaults and natural direction without adding or removing bindings.

The two options require separate confirmation. The helper runs
`python -B bindings.py` for horizontal swipes and adds `--float-up` for the
up gesture. It expects stock gestures, checks
for conflicting gesture declarations in `~/.config/hypr/input.lua`, saves a
copy under `~/.local/state/omarchy/backups/`, adds a marked block and reloads
Hyprland. Setup and removal write a complete file beside the resolved
`input.lua` and replace it atomically. If validation fails, the helper restores
the original contents the same way unless it detects an intervening edit.
If you have custom gestures, review [natural.lua](natural.lua) and
[float-up.lua](float-up.lua) and reconcile conflicts before enabling them.

## Commands and offline installation

Git installations include a command in the plugin folder.

```sh
plugin="$HOME/.config/omarchy/plugins/io.github.nicholasnadel.edge-mist"
"$plugin/edge-mist" status
"$plugin/edge-mist" settings
```

Use `settings` to toggle the popup, `stop` to pause visuals and `start` to resume.
For offline installation, extract a [release archive](https://github.com/nicholasnadel/omarchy-edge-mist/releases)
and run `bash install.sh --check`, then `bash install.sh` in the extracted
folder. `--check` validates a temporary copy. The installer copies the plugin
to `~/.config/omarchy/plugins/io.github.nicholasnadel.edge-mist/`, installs
`~/.local/bin/edge-mist`, asks the shell to rescan plugins and enables the
widget on the right. It leaves `input.lua` alone. Rerun the installer to
update offline copies.

## Update and removal

For a Git installation run `omarchy plugin update io.github.nicholasnadel.edge-mist`.

To remove only the up gesture from the command line, run
`python -B "$plugin/bindings.py" --float-up --remove` with the path set above.
To uninstall, remove both optional bindings first if installed, then disable
and remove the plugin in your desktop session.

```sh
python -B ~/.config/omarchy/plugins/io.github.nicholasnadel.edge-mist/bindings.py --remove
omarchy plugin disable io.github.nicholasnadel.edge-mist
omarchy plugin remove io.github.nicholasnadel.edge-mist
```

Log out to unload the native listener. Preferences, backups, the local build
under `~/.local/lib/edge-mist/` and any offline CLI copy remain available for
reinstallation.

## Development

This directory is the plugin root. Keep the manifest and UI directory version
in sync for upgrades so long-running shells can load fresh QML. Rebuild the
portable shader after editing the GLSL with
`/usr/lib/qt6/bin/qsb --qt6 -o ui-0.4.0/mist.frag.qsb mist.frag`.

Run `node tests.js`, `lua check-directions.lua` and `python -B test_bindings.py`
from this folder. Run `omarchy agent look plugin "$PWD"` to render the bar
widget. With the plugin active and default edge settings, `python -B probe.py`
exercises the screen and window cues and reports focus and layer geometry.
It sends test
packets directly to the visual service without triggering desktop actions.

## License

[MIT](LICENSE)
