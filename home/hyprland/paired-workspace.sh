set -euo pipefail

case "$#:${1:-}" in
  1:sync) action=sync ;;
  2:switch|2:move) action=$1; desktop=$2 ;;
  *) printf 'Usage: paired-workspace switch|move <1-9> or paired-workspace sync\n' >&2; exit 2 ;;
esac

# Keyboard, bar, and Kanshi can all invoke this around a dock transition.
exec 9>"$XDG_RUNTIME_DIR/paired-workspace-$HYPRLAND_INSTANCE_SIGNATURE.lock"
flock 9

monitors=$(hyprctl -j monitors)
read -r focused active count lg < <(jq -r --arg lg "$PAIRED_WORKSPACE_LG" '
  map(select(.mirrorOf == "none")) as $outputs
  | ($outputs[] | select(.focused)) as $focused
  | [$focused.name, $focused.activeWorkspace.id, ($outputs | length),
     (if any($outputs[]; .name == "eDP-1") then first($outputs[] | select(.description == $lg) | .name) // "-" else "-" end)]
  | @tsv' <<< "$monitors") || exit 0

if [[ $action == sync ]]; then
  desktop=$active
  if (( desktop >= 101 && desktop <= 109 )); then
    desktop=$((desktop - 100))
  fi
  [[ $desktop =~ ^[1-9]$ ]] || desktop=1
fi
[[ $desktop =~ ^[1-9]$ ]] || exit 2

if [[ $count != 2 || $lg == - ]]; then
  # Keep ordinary workspace behavior outside this dock setup.
  case "$action" in
    switch) hyprctl dispatch workspace "$desktop" ;;
    move) hyprctl dispatch movetoworkspace "$desktop" ;;
  esac
  exit 0
fi

if [[ $action == move ]]; then
  address=$(hyprctl -j activewindow | jq -r '.address // empty')
  [[ $address =~ ^0x[[:xdigit:]]+$ ]] || exit 0
fi

# Switch the other output first so the initiating output keeps focus.
if [[ $focused == "$lg" ]]; then
  targets=("eDP-1 $desktop" "$lg $((100 + desktop))")
  destination=$((100 + desktop))
else
  targets=("$lg $((100 + desktop))" "eDP-1 $desktop")
  destination=$desktop
fi

batch=""
for target in "${targets[@]}"; do
  read -r output workspace <<< "$target"
  current=$(jq -r --arg output "$output" '.[] | select(.name == $output) | .activeWorkspace.id' <<< "$monitors")
  if [[ $current != "$workspace" ]]; then
    batch+="dispatch focusmonitor $output; dispatch focusworkspaceoncurrentmonitor $workspace; "
  fi
done
if [[ -n $batch ]]; then
  batch+="dispatch focusmonitor $focused; "
fi
if [[ $action == move ]]; then
  batch+="dispatch movetoworkspacesilent $destination,address:$address; dispatch focuswindow address:$address; "
fi
if [[ -n $batch ]]; then
  hyprctl --batch "${batch%; }"
fi
