# Edge Mist for Omarchy

An Omarchy shell plugin that shows swipe feedback on the focused display or
around the active window. Swiping farther expands the effect and swiping
faster brightens it. It ignores clicks, takes no focus and fades on release.
The wave icon opens a live preview. Right-click the icon to pause or resume.

![Odyssey with Mist, Stargate with Cloud, Rally with Dither and Studio 79 with Terrain](preview.gif)

Mix any of **eight palettes** with **four styles**. This preview uses the
plugin shader with simulated swipe intensities.

## Install

**Experimental.** Tested on ARM64 with Omarchy Edge 4.6, Hyprland 0.57.2
and Quickshell 0.3.2. Use the built-in Omarchy bar and a multi-touch trackpad.

```sh
omarchy plugin add https://github.com/nicholasnadel/omarchy-edge-mist.git --enable
```

1. Click the **wave icon** on the bar. You can preview all four styles immediately.
2. Choose **Build listener** for swipe feedback. The helper compiles and tests
   the [native listener](listener.cpp) locally before loading it into Hyprland.
   Review it first, since a faulty native plugin can crash the compositor.
   No root access or input group membership is needed. A matching build loads
   automatically on later logins.
3. Optionally choose **Natural swipes → Set up → Install** to change workspace
   direction. See [Edges and direction](#edges-and-direction) first if you
   use custom gestures.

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

<img src="preview.png" width="960" alt="Edge Mist settings with eight swatches and a comparison of the four retro palettes">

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

**Guided** shows the action as you swipe. Three fingers switch workspaces,
open the AI console (up) or show the menu (down). Four fingers outline the
focused window. Swipe sideways to take that window to another workspace,
or down to toggle fullscreen. The border grows brighter where the window
has farther to expand. Leaving fullscreen draws inward.

**Subtle** hides labels. **Minimal** uses lines without the selected effect.
**Edges** keeps the original screen-edge effect. If window geometry is
unavailable, feedback stays on the display edge. Labels assume standard
Omarchy gestures or the optional natural bindings. Workspace numbers are
estimates for a single display with standard numbered workspaces. Hyprland
decides whether a gesture completes.

**Effects for** enables or mutes feedback for each finger count.

The service receives only three- and four-finger swipe events via a local
runtime socket. The effect and preview use the same shader. Their animation
clocks stop when idle and respect reduced motion. Preferences live in
`~/.config/omarchy/edge-mist.json` outside the plugin folder.

## Edges and direction

**Screen edges** filters gestures by their display edge before drawing any window outline. **Same** follows
finger motion. **Opposite** lights the other side. By default a left swipe
lights the right edge, a right swipe lights the left, and vertical effects
follow your fingers. Four fingers up has no stock action and stays dark.
These controls only change the visual feedback.

**Natural swipes** changes which horizontal swipe advances to the next workspace.
On means left advances. Off restores Omarchy's right-to-advance direction.
Three fingers switch workspaces and four fingers take the active window along.
Vertical gestures and two-finger scrolling stay as configured. Pausing the
overlay leaves swipe direction in effect. Reset restores all plugin defaults,
including natural direction if the bindings are installed.

Optional setup runs `python -B bindings.py`. It expects stock gestures, checks
for conflicting gesture declarations in `~/.config/hypr/input.lua`, saves a
copy under `~/.local/state/omarchy/backups/`, adds a marked block and reloads
Hyprland. Setup and removal write a complete file beside the resolved
`input.lua` and replace it atomically. If validation fails, the helper restores
the original contents the same way unless it detects an intervening edit.
If you have custom gestures, review [natural.lua](natural.lua) and reconcile
conflicts before enabling the bindings.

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

To uninstall, remove optional bindings first if installed, then disable and
remove the plugin in your desktop session.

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
`/usr/lib/qt6/bin/qsb --qt6 -o ui-0.3.0/mist.frag.qsb mist.frag`.

Run `node tests.js`, `lua check-directions.lua` and `python -B test_bindings.py`
from this folder. Run `omarchy agent look plugin "$PWD"` to render the bar
widget. With the plugin active and default edge settings, `python -B probe.py`
shows each edge in turn and reports focus and layer geometry. It sends test
packets directly to the visual service without triggering desktop actions.

## License

[MIT](LICENSE)
