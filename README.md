# omarchy-input-menu

**A GUI for mouse & touchpad settings on [Omarchy](https://omarchy.org).**

I made this plugin for Omarchy. It's my first one, it's completely vibe coded,
and it's basically just a graphical representation of the config file.

Omarchy has no settings panel for pointer devices: natural scroll, pointer
acceleration, scroll speed, tap-to-click and the rest live in a Lua file
(`~/.config/hypr/input.lua`) that you edit by hand and reload. This project
adds two ways to change them by clicking, and keeps the file in sync for you:

| | |
|---|---|
| **Bar widget** | A mouse icon in the bar with a click-out popup of toggles and Slow/Medium/Fast chips, styled like the stock Bluetooth / Wi-Fi / audio panels. |
| **Super-menu submenu** | The same controls under **Mouse & Touchpad** in the Omarchy menu: keyboard-driven, no pointer needed. |
| **`omarchy-input-tweak`** | The CLI both of the above call. Usable on its own in scripts and keybindings. |

Every change **applies instantly** (`hyprctl keyword`) **and persists** across
reboots, written into a clearly-marked block in `input.lua` that leaves the
rest of your config alone.

<p align="center">
  <img src="docs/popup.png" alt="The Mouse & Touchpad bar-widget popup" width="380">
</p>

---

## Contents

- [Install](#install)
- [Uninstall](#uninstall)
- [The CLI](#the-cli)
- [Settings reference](#settings-reference)
- [How persistence works](#how-persistence-works)
- [Repository layout](#repository-layout)
- [Development notes](#development-notes)
- [Troubleshooting](#troubleshooting)
- [Requirements](#requirements)
- [License](#license)

---

## Install

```sh
git clone https://github.com/<you>/omarchy-input-menu.git ~/Development/omarchy-input-menu
cd ~/Development/omarchy-input-menu
./install.sh                 # bar widget + Super-menu submenu + CLI
```

Options:

```sh
./install.sh --no-widget     # skip the bar widget; menu + CLI only
```

`install.sh` is **idempotent**; re-run it any time (e.g. after `git pull`).
It:

1. symlinks `bin/omarchy-input-tweak` into `~/.local/bin`;
2. injects the menu rows into `~/.config/omarchy/extensions/omarchy-menu.jsonc`,
   between `>>> omarchy-input-menu` marker comments (re-run replaces just that
   block, nothing else in the file is touched);
3. copies `plugin/` to `~/.config/omarchy/plugins/sean.input-tweaks/`, enables
   it (`omarchy plugin enable sean.input-tweaks`), and (only if the QML
   actually changed) restarts `omarchy-shell` so the new widget code loads;
4. regenerates the managed block in `~/.config/hypr/input.lua` from saved state
   and runs `hyprctl reload`.

The Omarchy menu hot-reloads on file change, so the submenu appears with no
restart. Move the bar icon with:

```sh
omarchy bar move sean.input-tweaks --section left     # or center / right
```

## Uninstall

```sh
./uninstall.sh               # remove the widget, menu rows, symlink, input.lua block
./uninstall.sh --purge       # also delete saved values (~/.config/omarchy/input-tweaks.env)
```

`uninstall.sh` disables and deletes the plugin, strips the menu rows and the
`input.lua` block by their markers, removes the `~/.local/bin` symlink, and
runs `hyprctl reload`. Without `--purge` your saved preferences are kept, so a
later re-install restores them.

## The CLI

Both front ends are thin wrappers over `omarchy-input-tweak`:

```sh
omarchy-input-tweak list                        # every key: current + persisted value
omarchy-input-tweak get    mouse.scroll-factor  # print the current live value
omarchy-input-tweak is     mouse.accel-profile flat   # exit 0 if current == flat
omarchy-input-tweak set    mouse.accel-profile flat
omarchy-input-tweak toggle touchpad.tap-to-click
omarchy-input-tweak cycle  mouse.accel-profile  # step through an enum's values
omarchy-input-tweak reset  touchpad.scroll-factor     # drop one key
omarchy-input-tweak reset  --all                # drop everything, back to Omarchy defaults
omarchy-input-tweak json                        # current state + touchpad_present, as JSON
omarchy-input-tweak regen                       # rebuild the input.lua block from saved state
```

`set` / `toggle` / `cycle` / `reset` each: apply live via `hyprctl keyword`,
update the saved state, regenerate the `input.lua` block, and `hyprctl reload`.

Handy in a keybinding, e.g. in `~/.config/hypr/bindings.lua`:

```lua
o.bind("SUPER + M", "Toggle mouse natural scroll",
  "exec, omarchy-input-tweak toggle mouse.natural-scroll")
```

## Settings reference

| Key | Type | Hyprland option | Notes |
|---|---|---|---|
| `mouse.natural-scroll` | bool | `input:natural_scroll` | wheel scrolls "content follows fingers" |
| `mouse.accel-profile` | enum | `input:accel_profile` | `adaptive` (default) or `flat` (no acceleration) |
| `mouse.scroll-factor` | float | `input:scroll_factor` | wheel multiplier; widget presets 0.5 / 0.8 / 1.2 |
| `mouse.sensitivity` | float | `input:sensitivity` | -1.0 to 1.0, `0` = default; widget presets -0.5 / 0 / 0.4 |
| `touchpad.natural-scroll` | bool | `input:touchpad:natural_scroll` | independent of the mouse setting |
| `touchpad.tap-to-click` | bool | `input:touchpad:tap-to-click` | |
| `touchpad.clickfinger` | bool | `input:touchpad:clickfinger_behavior` | two-finger tap = right click (off = corner click) |
| `touchpad.disable-while-typing` | bool | `input:touchpad:disable_while_typing` | |
| `touchpad.scroll-factor` | float | `input:touchpad:scroll_factor` | widget presets 0.4 / 0.6 / 1.0 |

The widget hides the whole touchpad section when no touchpad is detected
(`omarchy-hw-touchpad`, falling back to a name match on `hyprctl devices`).

Full option docs: <https://wiki.hypr.land/Configuring/Variables/#input>

## How persistence works

Saved preferences live in `~/.config/omarchy/input-tweaks.env` as plain
`key=value` lines. From that file, `omarchy-input-tweak` regenerates **one
block** in `input.lua`, fenced by markers:

```lua
-- >>> omarchy-input-menu (managed) >>>
-- Generated by omarchy-input-tweak. Edit via the "Mouse & Touchpad" menu
-- or `omarchy-input-tweak set <key> <value>`. Manual edits here are overwritten.
hl.config({
  input = {
    accel_profile = "flat",
    touchpad = {
      tap_to_click = false,
    },
  },
})
-- <<< omarchy-input-menu (managed) <<<
```

Rules that make this safe to drop into an existing config:

- **Only keys you have actually changed appear in the block.** A fresh install
  writes nothing until you touch a setting.
- **The block is written last in the file**, and Hyprland keywords are
  last-wins per key. So anything you set by hand *above* the markers still
  applies to every key you never change through this tool.
- Everything outside the markers is preserved byte-for-byte. `reset --all`
  removes the block entirely and leaves the file exactly as it was.

## Repository layout

```
bin/omarchy-input-tweak    the engine: apply live + persist. No UI, no deps beyond jq/hyprctl.
menu/rows.jsonc            the Super-menu submenu (dotted-id rows for omarchy-menu.jsonc)
plugin/                    the bar widget, an Omarchy shell plugin (id: sean.input-tweaks)
  manifest.json            plugin manifest (kind: bar-widget)
  Panel.qml                QML: a bar icon + popup, built on Omarchy's qs.Ui kit
docs/popup.png             screenshot used above
install.sh / uninstall.sh  idempotent wiring into ~/.config
LICENSE                    MIT
```

## Development notes

**The widget holds no logic.** `plugin/Panel.qml` is a `bar-widget` built from
Omarchy's `qs.Ui` components (`Panel`, `KeyboardPanel`, `Toggle`,
`ButtonGroup`, `PanelSlider`). Every control runs `omarchy-input-tweak ...` via a
Quickshell `Process`; current state comes from parsing `omarchy-input-tweak
json` on open and after each change. If you want to add a setting, add it to
the CLI's key tables first, then add a row in the QML and (optionally)
`menu/rows.jsonc`.

**Reloading during development.** The Omarchy shell hot-reloads *plugin
registration* on file change, but an already-enabled bar widget keeps its
compiled QML until the shell process restarts. After editing `plugin/Panel.qml`:

```sh
cp plugin/Panel.qml ~/.config/omarchy/plugins/sean.input-tweaks/ && omarchy-restart-shell
```

(`install.sh` does this for you, and only when the file changed.)

**Validate the manifest** against Omarchy's schema:

```sh
omarchy plugin validate ~/.config/omarchy/plugins/sean.input-tweaks
```

**Watch for errors** while testing:

```sh
journalctl --user -f -u '*' | grep -Ei 'sean.input|Panel.qml|qml:'
```

## Troubleshooting

**No mouse icon in the bar.** Check the plugin is enabled and the shell picked
it up:

```sh
omarchy plugin list | grep input-tweaks         # should say "enabled"
omarchy-restart-shell
```

If it is enabled but not visible, it may have landed in a section that is
full or off-screen: `omarchy bar move sean.input-tweaks --section right`.

**Popup opens but the toggles do nothing.** The widget calls
`omarchy-input-tweak` by name, so it must be on the shell's `PATH`
(`~/.local/bin`, which Omarchy includes). Confirm:

```sh
which omarchy-input-tweak
omarchy-input-tweak list                         # does the CLI itself work?
```

**A setting won't stick after reboot.** Something else is setting it *after*
our block. Check for it above the markers in `input.lua`, or in
`~/.config/hypr/` generally:

```sh
grep -rn 'natural_scroll\|accel_profile\|scroll_factor' ~/.config/hypr/
```

**Widget shows stale options after an update.** You edited the QML but didn't
restart the shell: `omarchy-restart-shell`.

**Start over.** `./uninstall.sh --purge` then `./install.sh`.

## Requirements

- Omarchy 4.x: Hyprland with the `hl` Lua config layer, and `omarchy-shell`
  (Quickshell) for the bar widget
- `jq`, `hyprctl` (both ship with Omarchy)
- `notify-send` is used for a small confirmation toast when present; optional

## License

MIT, see [LICENSE](LICENSE).
