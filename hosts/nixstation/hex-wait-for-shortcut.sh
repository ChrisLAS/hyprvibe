# Match the exact target of F8 in hyprland.lua, not the -F8 alias.
for ((attempt = 0; attempt < 15; attempt++)); do
  if shortcuts=$(timeout 1s hyprctl globalshortcuts) &&
    grep -Eq '^anomaly\.hex:dictation[[:space:]]+->' <<<"$shortcuts"; then
    exit 0
  fi
  sleep 1
done

echo "Hex: Hyprland did not register anomaly.hex:dictation for F8" >&2
exit 1
