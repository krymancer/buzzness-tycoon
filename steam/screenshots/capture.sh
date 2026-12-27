#!/usr/bin/env bash
# Run from any directory; all writes stay inside this checkout.
set -euo pipefail
shot_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
repo_root=$(cd -- "$shot_dir/../.." && pwd)
selection=${1:-all}
case "$selection" in all|01|02|03|04|05|06|07|08) ;; *) echo 'Usage: capture.sh [all|01|02|03|04|05|06|07|08]' >&2; exit 2 ;; esac
if [[ ! -x "$repo_root/zig-out/bin/buzzness-tycoon" ]]; then
    echo 'Build first: mise exec zig@0.16.0 -- zig build -Doptimize=ReleaseFast -j4' >&2
    exit 1
fi
# Avoid inheriting another development scene or touching the real save.
while IFS= read -r variable; do unset "$variable"; done < <(compgen -v BT_ || true)
run_dir=$(mktemp -d "$shot_dir/.capture.XXXXXX")
trap 'rm -rf -- "$run_dir"' EXIT
capture() {
    local name=$1 save=$2
    shift 2
    [[ "$selection" == all || "$name" == "$selection"-* ]] || return 0
    cp -- "$shot_dir/saves/$save" "$run_dir/save.txt"
    (
        cd -- "$run_dir"
        env DISPLAY=:0 BT_WINDOWED=1 BT_W=1920 BT_H=1080 \
            BT_HIDE_DEBUG=1 BT_AUTOPLAY=1 BT_TOUR=off BT_LANG=en \
            BT_SEED=521 BT_UI_SCALE=1.5 BT_CALENDAR=320 \
            BT_SHOOT=120 BT_UNCAPPED=1 BT_POINTER=-100,-100 \
            BT_STYLE=moonlight BT_SAVE_PATH="$run_dir/save.txt" \
            "$@" "$repo_root/zig-out/bin/buzzness-tycoon" > capture.log 2>&1
    ) || { cat "$run_dir/capture.log" >&2; return 1; }
    cp -- "$run_dir/bt_shot.png" "$shot_dir/$name.png"
    echo "$name.png"
}
capture 01-meadow-summer summer-meadow.txt BT_PHASE=0.5 BT_SHOOT=360 BT_ZOOM=1.25 BT_CAM=9.5,9.5
capture 02-daily-buzz summer-meadow.txt BT_PAPER=today BT_CALENDAR=380 BT_UI_SCALE=1.35 BT_SHOOT=360 BT_ZOOM=1.25 BT_CAM=9.5,9.5
capture 03-paint-a-pattern painting-pattern.txt BT_PHASE=0.5 BT_BRUSH=rose BT_POINTER=640,409 BT_ZOOM=1.75 BT_CAM=8,12 BT_SHOOT=45
capture 04-handbook-pattern summer-meadow.txt BT_PHASE=0.5 BT_BOOK=hyacinth
capture 05-winter-guest summer-meadow.txt BT_PHASE=0.765 BT_GUEST=fox BT_CALENDAR=960 BT_SEED=523 BT_ZOOM=2.1 BT_CAM=guest
capture 06-bee-tv summer-meadow.txt BT_PHASE=0.5 BT_BEE_TV=1 BT_ZOOM=1.25 BT_CAM=9.5,9.5
capture 07-choose-your-queen queen-court.txt BT_PHASE=0.5 BT_QUEENS=1
capture 08-research-honeycomb summer-meadow.txt BT_PHASE=0.5 BT_OPEN_TREE=1 BT_STYLE=honeycomb
if [[ "$selection" == all ]]; then
    magick montage -background '#171724' -fill '#f9e2af' \
        -font DejaVu-Sans -pointsize 18 -label '%t' \
        "$shot_dir"/0[1-8]-*.png -thumbnail 480x270 \
        -tile 4x2 -geometry +8+8 -quality 92 "$shot_dir/contact_sheet.jpg"
fi
