# Window scroll trial

Test in a disposable Omarchy session with a separate home and no existing
Edge Mist installation. The installer enables the plugin for that user.

```sh
git clone --branch prototype/window-carry --single-branch https://github.com/nicholasnadel/omarchy-edge-mist.git
cd omarchy-edge-mist
bash install.sh --check
bash install.sh
```

Use the wave menu under **Gesture feedback → Window scroll · Trial**.
Enable the listener, Natural swipes and four-finger feedback first. Choose
Guided for labels. The current build targets Hyprland 0.57.2 with matching
headers and Lua, numbered workspaces and a single monitor. A faulty native
plugin can end the desktop session. Save work before enabling it.

The first activation compiles and tests a companion plugin locally. Later
toggles reuse the build for this compositor instance and source revision.
Switch the trial off to return to the usual bindings. Reloading Hyprland,
disabling Natural swipes, pausing Edge Mist or disabling four-finger feedback
also ends the trial. The switch starts off at login.

Four fingers left moves to the next workspace. Right moves to the previous
one. The focused tile lifts and glides over the workspace boundary as the
other tiles slide underneath. Each swipe moves one workspace.
Travel is capped at 220 input units. Release at 42% or more to commit.
Reverse below that point to return. The release animation takes 210 ms
for a move and 150 ms for a return. A cancellation, focus loss, unplug or
two seconds without an update clears the preview.

On a populated Dwindle workspace the trial moves the incoming tile to the
outer split, on the left for a lower workspace and right for a higher one.
This can rearrange existing tiles. Empty workspaces use the whole available
area. Other layouts choose the final tile. Floating or fullscreen windows
and unsupported transitions use a move on release without the live preview.

During four-finger horizontal swipes, Guided shows just the destination
label over the moving window. Other modes leave the overlay hidden. Three
fingers and vertical swipes keep the selected effects. The moving rim
uses a fixed gradient. Mixed-scale outputs and other renderer
plugins need further testing. No screenshots or input configuration edits
are needed. The session helper replaces only horizontal four-finger gestures
in memory and unloads its own plugin on exit.

Run `lua test.lua`, compile and run `test_scroll.cpp` with C++23, then use
`bash build` for a local developer build. Test in a disposable compositor.
