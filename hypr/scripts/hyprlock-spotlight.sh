#!/bin/bash

set -eu
library="$HOME/.local/share/wallpapers/spotlight"
state="$HOME/.local/share/hyprlock"
mkdir -p "$state"
tmp=$(mktemp "$state/.wallpaper.XXXXXXXX")
trap 'rm -f "$tmp"' EXIT

# Spotlight prunes old downloads. Publish a complete JPEG independently of it.
publish() {
    magick -regard-warnings "${1}[0]" -auto-orient -resize '3840x2160>' \
        -colorspace sRGB -strip -quality 94 "jpg:$tmp" || return 1
    mv -fT "$tmp" "$state/background.jpg"
}

while IFS= read -r -d '' image; do
    publish "$image" && exit 0
done < <(find "$library" -type f -iregex '.*\.\(jpe?g\|png\|webp\|avif\)' -print0 2>/dev/null | shuf -z)

# Keep the last working image when the library is empty or unavailable.
if ! magick -regard-warnings "$state/background.jpg" null: 2>/dev/null; then
    publish "$HOME/wallpapers/dan-otis-OYFHT4X5isg-unsplash.jpg"
fi
