#!/usr/bin/env bash
# Render all Steam store & library capsule assets for Buzzness Tycoon from the
# HTML/CSS templates in steam/art/templates/ using headless Firefox + ImageMagick.
#
# Usage: bash steam/art/render.sh   (or: just capsules)
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$ROOT"

OUT="steam/art/out"
WORK="$(mktemp -d)"
PROF="$WORK/ff-profile"
SERVER_PID=""

cleanup() {
  if [ -n "$SERVER_PID" ]; then
    kill "$SERVER_PID" 2>/dev/null || true
    wait "$SERVER_PID" 2>/dev/null || true
  fi
  rm -rf "$WORK"
}
trap cleanup EXIT

mkdir -p "$OUT" "$PROF"

# Force 1:1 CSS-to-device pixels so --window-size=W,H outputs exact WxH PNGs.
cat > "$PROF/user.js" <<'EOF'
user_pref("layout.css.devPixelsPerPx", "1.0");
user_pref("security.fileuri.strict_origin_policy", false);
user_pref("gfx.font_rendering.opentype_svg.enabled", true);
EOF

# Tiny ephemeral HTTP server over 127.0.0.1 so relative sprite paths & canvas
# pixel ops never hit file:// cross-origin tainting.
NODE_BIN="$(command -v node || command -v bun)"
PORT_FILE="$WORK/port"
"$NODE_BIN" -e '
const http = require("http");
const fs = require("fs");
const path = require("path");
const root = process.argv[1];
const portFile = process.argv[2];
const mime = {
  ".html": "text/html; charset=utf-8",
  ".css":  "text/css; charset=utf-8",
  ".js":   "application/javascript; charset=utf-8",
  ".png":  "image/png",
  ".jpg":  "image/jpeg",
  ".ttf":  "font/ttf",
  ".svg":  "image/svg+xml",
};
const server = http.createServer((req, res) => {
  const urlPath = decodeURIComponent(req.url.split("?")[0]);
  const full = path.resolve(root, "." + urlPath);
  if (!full.startsWith(root) || !fs.existsSync(full) || fs.statSync(full).isDirectory()) {
    res.writeHead(404); res.end("not found"); return;
  }
  const ext = path.extname(full).toLowerCase();
  res.writeHead(200, { "Content-Type": mime[ext] || "application/octet-stream" });
  fs.createReadStream(full).pipe(res);
});
server.listen(0, "127.0.0.1", () => {
  fs.writeFileSync(portFile, String(server.address().port));
});
' "$ROOT" "$PORT_FILE" &
SERVER_PID=$!

for _ in $(seq 1 50); do
  [ -s "$PORT_FILE" ] && break
  sleep 0.05
done
PORT="$(cat "$PORT_FILE")"
BASE_URL="http://127.0.0.1:$PORT/steam/art/templates"

shot() {
  local tpl=$1 w=$2 h=$3 dest=$4 query=${5:-}
  local url="$BASE_URL/$tpl.html$query"
  firefox --headless --no-remote --profile "$PROF" \
    --screenshot "$dest" --window-size="$w,$h" "$url" >/dev/null 2>&1
  # Verify exact pixel geometry
  local got
  got="$(magick identify -format "%wx%h" "$dest")"
  if [ "$got" != "${w}x${h}" ]; then
    echo "ERROR: $tpl rendered at $got, expected ${w}x${h}" >&2
    exit 1
  fi
}

render_jpg() {
  local name=$1 w=$2 h=$3 quality=${4:-92}
  echo "  -> $name.jpg (${w}x${h})"
  shot "$name" "$w" "$h" "$WORK/$name.png"
  # 4:4:4 chroma keeps crisp pixel-art edges free of color bleed
  magick "$WORK/$name.png" -strip -sampling-factor 4:4:4 -quality "$quality" "$OUT/$name.jpg"
}

render_png() {
  local name=$1 w=$2 h=$3
  echo "  -> $name.png (${w}x${h})"
  shot "$name" "$w" "$h" "$WORK/$name.png"
  magick "$WORK/$name.png" -strip "$OUT/$name.png"
}

# Lossless dual-matte alpha extraction:
# Firefox headless composites onto an opaque page background. Rendering once on
# pure black (B = A*C) and once on pure white (W = A*C + 1 - A) recovers exact
# alpha A = 1 - (W - B) and unpremultiplied foreground C = B / A.
render_alpha_png() {
  local name=$1 w=$2 h=$3
  echo "  -> $name.png (${w}x${h}, transparent)"
  shot "$name" "$w" "$h" "$WORK/${name}_black.png" "?bg=black"
  shot "$name" "$w" "$h" "$WORK/${name}_white.png" "?bg=white"
  magick "$WORK/${name}_white.png" "$WORK/${name}_black.png" \
    -compose MinusSrc -composite -negate -colorspace Gray "$WORK/${name}_alpha.png"
  magick "$WORK/${name}_black.png" "$WORK/${name}_alpha.png" \
    -compose DivideSrc -composite \
    "$WORK/${name}_alpha.png" -alpha off -compose CopyOpacity -composite \
    -strip "PNG32:$OUT/$name.png"
}

echo "Rendering Buzzness Tycoon 0.5.0 Steam capsule assets..."
render_jpg header_capsule   920  430 92
render_jpg small_capsule    462  174 93
render_jpg main_capsule    1232  706 92
render_jpg vertical_capsule 748  896 92
render_jpg library_capsule  600  900 92
render_jpg library_header   920  430 92
render_jpg library_hero    3840 1240 90
render_alpha_png library_logo 1280 720
render_jpg page_background 1438  810 90
render_png community_icon   184  184
render_alpha_png client_icon 32   32

# Build contact_sheet.jpg showing all outputs at readable thumbnail sizes + hero/logo preview
echo "Building steam/art/contact_sheet.jpg..."
FONT="$ROOT/sprites/baloo2.ttf"

# Composite library_logo over library_hero (for visual verification inside the contact sheet)
magick "$OUT/library_hero.jpg" -resize 1280x413 \
  \( "$OUT/library_logo.png" -resize 520x293 \) -gravity southwest -geometry +24+14 -composite \
  "$WORK/hero_with_logo.png"

# Helper to frame each asset with its label on Catppuccin Mocha mantle
# Ensures a minimum width of 260px so narrow icon labels never clip.
tile() {
  local src=$1 label=$2 box=$3 dest=$4
  magick "$src" -background '#242236' -alpha remove -alpha off -resize "$box" \
    -bordercolor '#45475a' -border 2 "$WORK/_framed.png"
  local fw fh padw
  fw="$(magick identify -format "%w" "$WORK/_framed.png")"
  fh="$(magick identify -format "%h" "$WORK/_framed.png")"
  padw=$fw
  if [ "$padw" -lt 260 ]; then padw=260; fi
  magick "$WORK/_framed.png" -background '#181825' -gravity center -extent "${padw}x${fh}" \
    -fill '#f9e2af' -font "$FONT" -pointsize 18 \
    -gravity south -splice 0x32 -annotate +0+7 "$label" \
    "$dest"
}

# For transparent PNGs, show them over a subtle checkerboard so alpha is visible
magick -size 1280x720 pattern:checkerboard -fill '#28263b' -colorize 70 \
  "$OUT/library_logo.png" -composite "$WORK/logo_check.png"
magick -size 32x32 pattern:checkerboard -fill '#28263b' -colorize 70 \
  "$OUT/client_icon.png" -composite -filter point -resize 128x128 "$WORK/client_check.png"

# Also show small_capsule at real Steam thumbnail scales (231x87 & 184x69)
magick "$OUT/small_capsule.jpg" -resize 231x87 "$WORK/small_231.png"
magick "$OUT/small_capsule.jpg" -resize 184x69 "$WORK/small_184.png"

tile "$OUT/header_capsule.jpg"   "header_capsule (920x430)"       "460x215" "$WORK/t_header.png"
tile "$OUT/library_header.jpg"   "library_header (920x430)"       "460x215" "$WORK/t_lib_header.png"
tile "$OUT/main_capsule.jpg"     "main_capsule (1232x706)"        "460x264" "$WORK/t_main.png"
tile "$OUT/small_capsule.jpg"    "small_capsule (462x174)"        "462x174" "$WORK/t_small.png"
tile "$WORK/small_231.png"       "small @ 231x87"                 "231x87"  "$WORK/t_s231.png"
tile "$WORK/small_184.png"       "small @ 184x69"                 "184x69"  "$WORK/t_s184.png"
tile "$OUT/vertical_capsule.jpg" "vertical_capsule (748x896)"     "260x312" "$WORK/t_vert.png"
tile "$OUT/library_capsule.jpg"  "library_capsule (600x900)"      "210x315" "$WORK/t_lib_cap.png"
tile "$OUT/page_background.jpg"  "page_background (1438x810)"     "460x259" "$WORK/t_page_bg.png"
tile "$WORK/logo_check.png"      "library_logo (1280x720 alpha)"  "440x248" "$WORK/t_logo.png"
tile "$OUT/community_icon.png"   "community_icon (184x184)"       "184x184" "$WORK/t_comm.png"
tile "$WORK/client_check.png"    "client_icon (32x32 @ 4x)"       "128x128" "$WORK/t_client.png"
tile "$OUT/library_hero.jpg"     "library_hero (3840x1240)"       "940x304" "$WORK/t_hero.png"
tile "$WORK/hero_with_logo.png"  "hero + logo preview"            "940x304" "$WORK/t_hero_prev.png"

magick -background '#181825' \
  \( "$WORK/t_header.png" "$WORK/t_lib_header.png" "$WORK/t_main.png" -background '#181825' -gravity north +smush 18 \) \
  \( "$WORK/t_small.png" "$WORK/t_s231.png" "$WORK/t_s184.png" "$WORK/t_comm.png" "$WORK/t_client.png" -background '#181825' -gravity center +smush 18 \) \
  \( "$WORK/t_vert.png" "$WORK/t_lib_cap.png" "$WORK/t_page_bg.png" "$WORK/t_logo.png" -background '#181825' -gravity north +smush 18 \) \
  \( "$WORK/t_hero.png" "$WORK/t_hero_prev.png" -background '#181825' -gravity center +smush 18 \) \
  -gravity center -smush 22 -bordercolor '#181825' -border 24 \
  -strip -quality 90 steam/art/contact_sheet.jpg

# Report sizes and enforce Steam's 5 MB limit
echo ""
echo "Generated outputs:"
for f in "$OUT"/*; do
  size=$(stat -c%s "$f")
  dims=$(magick identify -format "%wx%h" "$f")
  printf "  %-28s %10s  %8d B\n" "$(basename "$f")" "$dims" "$size"
  if [ "$size" -ge 5242880 ]; then
    echo "ERROR: $f exceeds 5 MB Steam limit!" >&2
    exit 1
  fi
done
echo "Contact sheet: steam/art/contact_sheet.jpg ($(magick identify -format "%wx%h" steam/art/contact_sheet.jpg))"
