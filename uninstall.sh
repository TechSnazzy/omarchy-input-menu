#!/usr/bin/env bash
#
# Remove omarchy-input-menu: menu rows, the bar widget, the PATH symlink, and
# the managed block in input.lua. Your saved tweak values in
# ~/.config/omarchy/input-tweaks.env are left in place unless you pass --purge.

set -euo pipefail

CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
EXT_FILE="$CONFIG_HOME/omarchy/extensions/omarchy-menu.jsonc"
STATE_FILE="$CONFIG_HOME/omarchy/input-tweaks.env"
INPUT_LUA="$CONFIG_HOME/hypr/input.lua"
PLUGIN_ID="sean.input-tweaks"
PLUGIN_DIR="$CONFIG_HOME/omarchy/plugins/$PLUGIN_ID"
MARK_BEGIN="-- >>> omarchy-input-menu (managed) >>>"
MARK_END="-- <<< omarchy-input-menu (managed) <<<"

echo "==> Removing the bar widget"
omarchy plugin disable "$PLUGIN_ID" >/dev/null 2>&1 \
  || omarchy-shell shell setPluginEnabled "$PLUGIN_ID" false >/dev/null 2>&1 || true
rm -rf "$PLUGIN_DIR"
omarchy-shell shell rescanPlugins >/dev/null 2>&1 || true

echo "==> Removing menu rows"
if [[ -f "$EXT_FILE" ]]; then
  tmp="$(mktemp)"
  awk '
    /omarchy-input-menu \(managed by install\.sh\) >>>/ { skip=1 }
    skip && /omarchy-input-menu \(managed by install\.sh\) <<</ { skip=0; next }
    !skip { print }
  ' "$EXT_FILE" >"$tmp"
  mv "$tmp" "$EXT_FILE"
fi

echo "==> Removing input.lua managed block"
if [[ -f "$INPUT_LUA" ]]; then
  tmp="$(mktemp)"
  awk -v b="$MARK_BEGIN" -v e="$MARK_END" '
    $0 == b { skip=1; next }
    skip && $0 == e { skip=0; blank=1; next }
    skip { next }
    blank && $0 == "" { blank=0; next }
    { blank=0; print }
  ' "$INPUT_LUA" >"$tmp"
  mv "$tmp" "$INPUT_LUA"
fi

echo "==> Removing PATH symlink"
rm -f "$HOME/.local/bin/omarchy-input-tweak"

if [[ "${1:-}" == "--purge" ]]; then
  echo "==> Purging saved values ($STATE_FILE)"
  rm -f "$STATE_FILE"
fi

hyprctl reload >/dev/null 2>&1 || true
echo "Done."
