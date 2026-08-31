#!/usr/bin/env bash
#
# Install omarchy-input-menu:
#   1. link bin/omarchy-input-tweak onto PATH (~/.local/bin)
#   2. inject the Mouse & Touchpad rows into the Omarchy menu extension file
#   3. install + enable the "Mouse & Touchpad" bar widget (Omarchy shell plugin)
#   4. rebuild the managed block in ~/.config/hypr/input.lua from saved state
#
# Idempotent — safe to run repeatedly. Run uninstall.sh to undo.
#
# Flags:
#   --no-widget   skip the bar widget, install only the menu entry + CLI

set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
BIN_DIR="$HOME/.local/bin"
EXT_FILE="$CONFIG_HOME/omarchy/extensions/omarchy-menu.jsonc"
PLUGIN_ID="sean.input-tweaks"
PLUGIN_DIR="$CONFIG_HOME/omarchy/plugins/$PLUGIN_ID"
GUARD="omarchy-input-menu (managed by install.sh)"
WITH_WIDGET=1
[[ "${1:-}" == "--no-widget" ]] && WITH_WIDGET=0

echo "==> Linking omarchy-input-tweak into $BIN_DIR"
mkdir -p "$BIN_DIR"
chmod +x "$REPO/bin/omarchy-input-tweak"
ln -sfn "$REPO/bin/omarchy-input-tweak" "$BIN_DIR/omarchy-input-tweak"

echo "==> Wiring the Omarchy menu"
mkdir -p "$(dirname "$EXT_FILE")"
[[ -f "$EXT_FILE" ]] || printf '{\n}\n' >"$EXT_FILE"

if grep -qF "$GUARD" "$EXT_FILE"; then
  echo "    rows already present — refreshing them"
  tmp="$(mktemp)"
  awk '
    /omarchy-input-menu \(managed by install\.sh\) >>>/ { skip=1 }
    skip && /omarchy-input-menu \(managed by install\.sh\) <<</ { skip=0; next }
    !skip { print }
  ' "$EXT_FILE" >"$tmp"
  mv "$tmp" "$EXT_FILE"
fi

# Insert our rows right after the first "{" line of the JSONC object.
tmp="$(mktemp)"
awk -v rows="$(cat "$REPO/menu/rows.jsonc")" '
  !done && /\{/ { print; print rows; done=1; next }
  { print }
' "$EXT_FILE" >"$tmp"
mv "$tmp" "$EXT_FILE"
echo "    updated $EXT_FILE"

if [[ "$WITH_WIDGET" == 1 ]]; then
  echo "==> Installing the Mouse & Touchpad bar widget"
  mkdir -p "$PLUGIN_DIR"
  # Track whether the QML actually changed — a full shell restart is the only
  # reliable way to reload an enabled bar widget's QML, so only pay for it
  # when something is different.
  qml_changed=1
  [[ -f "$PLUGIN_DIR/Panel.qml" ]] \
    && cmp -s "$REPO/plugin/Panel.qml" "$PLUGIN_DIR/Panel.qml" \
    && cmp -s "$REPO/plugin/manifest.json" "$PLUGIN_DIR/manifest.json" \
    && qml_changed=0
  cp "$REPO/plugin/manifest.json" "$REPO/plugin/Panel.qml" "$PLUGIN_DIR/"

  if command -v omarchy-shell >/dev/null 2>&1 && omarchy-shell shell ping >/dev/null 2>&1; then
    omarchy-shell shell rescanPlugins >/dev/null 2>&1 || true
    omarchy plugin enable "$PLUGIN_ID" >/dev/null 2>&1 \
      || omarchy-shell shell enablePlugin "$PLUGIN_ID" '{}' >/dev/null 2>&1 || true
    if [[ "$qml_changed" == 1 ]] && command -v omarchy-restart-shell >/dev/null 2>&1; then
      echo "    widget QML changed — restarting omarchy-shell"
      omarchy-restart-shell >/dev/null 2>&1 || true
    fi
    echo "    enabled $PLUGIN_ID (mouse icon in the bar's right section)"
  else
    echo "    shell not running — files copied; enable later with:"
    echo "      omarchy plugin enable $PLUGIN_ID"
  fi
fi

echo "==> Rebuilding input.lua managed block"
"$REPO/bin/omarchy-input-tweak" regen
hyprctl reload >/dev/null 2>&1 || true

cat <<'DONE'

Done.
  * Bar: a mouse icon in the top-right — click it for the popup.
  * Menu: Super, then type "mouse" — same controls, keyboard-friendly.
Changes apply immediately and survive reboot.
DONE
