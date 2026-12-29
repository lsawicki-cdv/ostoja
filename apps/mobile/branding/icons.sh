#!/usr/bin/env bash
# Makes every picture of the app and the web from mark.svg (run it with `just icons`).
set -euo pipefail

command -v rsvg-convert >/dev/null || {
    echo "icons.sh needs rsvg-convert (librsvg; on Debian and Ubuntu: librsvg2-bin)." >&2
    exit 1
}
cd "$(dirname "$0")/.."

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

res=android/app/src/main/res
green='#1F4D3A'
# The mark's shapes, without the <svg> element around them.
shapes=$(sed -n '/<svg /,/<\/svg>/{/<svg /d;/<\/svg>/d;p}' branding/mark.svg)
reversed=${shapes//$green/#FFFFFF}

# mark <file> <width> <height> <shapes>
mark() {
    printf '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 288 308">%s</svg>' "$4" >"$tmp/icon.svg"
    rsvg-convert -w "$2" -h "$3" -o "$1" "$tmp/icon.svg"
}

# icon <file> <side> <mark's width, % of the side> <corner radius, % of the side, or "none" for no square>
# The reversed mark, centred by its bounding box.
icon() {
    awk -v mark="$3" -v corner="$4" -v green="$green" -v shapes="$reversed" 'BEGIN {
        side = 28800 / mark; x = 144 - side / 2; y = 154 - side / 2
        printf "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"%f %f %f %f\">", x, y, side, side
        if (corner != "none")
            printf "<rect x=\"%f\" y=\"%f\" width=\"%f\" height=\"%f\" rx=\"%f\" fill=\"%s\"/>",
                x, y, side, side, side * corner / 100, green
        printf "%s</svg>", shapes
    }' >"$tmp/icon.svg"
    rsvg-convert -w "$2" -h "$2" -o "$1" "$tmp/icon.svg"
}

for scale in 1 2 3 4; do
    dir=assets/branding
    [ "$scale" = 1 ] || dir=$dir/$scale.0x
    mkdir -p "$dir"
    mark "$dir/mark.png" $((72 * scale)) $((77 * scale)) "$shapes"
    mark "$dir/mark_reversed.png" $((72 * scale)) $((77 * scale)) "$reversed"
done

# Density and pixels per 2 dp. The foreground is 108 dp, of which Android shows 72: 30 % of 108 is 45 % of 72.
for density in mdpi:2 hdpi:3 xhdpi:4 xxhdpi:6 xxxhdpi:8; do
    dir=$res/mipmap-${density%:*}
    icon "$dir/ic_launcher_foreground.png" $((54 * ${density#*:})) 30 none
    icon "$dir/ic_launcher.png" $((24 * ${density#*:})) 45 22
done

for side in 192 512; do
    icon "web/icons/Icon-$side.png" "$side" 45 22
    # Full square: the platform cuts it. 52 % keeps the mark inside the safe circle of 80 %.
    icon "web/icons/Icon-maskable-$side.png" "$side" 52 0
done
icon web/favicon.png 64 62 21
