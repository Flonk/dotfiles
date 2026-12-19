#!/usr/bin/env bash
set -euo pipefail

OUT="${GRUB_OUTPUT_DIR:-.}"
mkdir -p "$OUT"

BG_COLOR="${GRUB_BG_COLOR:-#1a1a1a}"
ACCENT="${GRUB_BORDER_COLOR:-#ff9529}"
BAR_BG="#000000"
WHITE="#ffffff"
MUTED="#7d7d7d"
DIM="$($( command -v magick || echo convert ) xc:"$ACCENT" -fx "u*0.45" -depth 8 -format "#%[hex:p{0,0}]" info:)"

W="${GRUB_WIDTH:-1920}"
H="${GRUB_HEIGHT:-1080}"
ITEMS="${GRUB_MENU_ITEMS:-4}"

FONT_FAMILY="${GRUB_FONT_FAMILY:-DejaVu Sans Mono}"
FONT_REGULAR="${GRUB_FONT_REGULAR:-}"
FONT_BOLD="${GRUB_FONT_BOLD:-}"
ASCII_ART_FILE="${GRUB_ASCII_ART:-}"

IM="magick"
if ! command -v magick &>/dev/null; then
    IM="convert"
fi

echo "=== Generating T3_DESKTOP GRUB theme ==="

echo "[1/5] Background..."
if [[ -n "${GRUB_BACKGROUND:-}" ]]; then
    $IM "$GRUB_BACKGROUND" -resize "${W}x${H}!" -depth 8 "PNG32:${OUT}/background.png"
    $IM "${OUT}/background.png" -crop "$(( W - 48 ))x$(( H - 84 ))+24+60" +repage -depth 8 "PNG32:${OUT}/terminal.png"
else
    $IM -size "${W}x${H}" xc:"$BG_COLOR" -depth 8 "PNG32:${OUT}/background.png"
fi

echo "[3/5] Menu box..."
$IM -size 24x24 xc:"$DIM" -fill "#000000" -draw "rectangle 1,1 22,22" "PNG32:${OUT}/menubox.png"
for slice in nw:+0+0 n:+8+0 ne:+16+0 w:+0+8 c:+8+8 e:+16+8 sw:+0+16 s:+8+16 se:+16+16; do
    $IM "${OUT}/menubox.png" -crop "8x8${slice#*:}" +repage "PNG32:${OUT}/menu_${slice%%:*}.png"
done
rm "${OUT}/menubox.png"

mkslice() { $IM -size "$2" "xc:$3" "PNG32:${OUT}/$1"; }
for slice in c:8x8 n:8x2 s:8x2 e:2x8 w:2x8 nw:2x2 ne:2x2 sw:2x2 se:2x2; do
    mkslice "terminal_${slice%%:*}.png" "${slice#*:}" none
done

echo "[4/5] Fonts..."
FONT_PATH="$FONT_REGULAR"
FONT_BOLD_PATH="$FONT_BOLD"
FONT_SLUG="${FONT_FAMILY// /_}"

MKFONT=""
if command -v grub-mkfont &>/dev/null; then
    MKFONT="grub-mkfont"
elif command -v grub2-mkfont &>/dev/null; then
    MKFONT="grub2-mkfont"
fi

if [[ -n "$MKFONT" && -n "$FONT_PATH" ]]; then
    "$MKFONT" "$FONT_PATH" -s 11 -o "${OUT}/${FONT_SLUG}_Regular_11.pf2" -n "${FONT_FAMILY} Regular 11"
    "$MKFONT" "$FONT_PATH" -s 22 -o "${OUT}/${FONT_SLUG}_Regular_22.pf2" -n "${FONT_FAMILY} Regular 22"
else
    echo "  [!] grub-mkfont or font not found, skipping"
fi

echo "[5/5] theme.txt..."

BOX_H=$(( 36 + ITEMS * 32 + (ITEMS - 1) * 6 ))

cat > "${OUT}/theme.txt" <<THEME
title-text: ""
desktop-image: "background.png"
desktop-color: "${BG_COLOR}"
terminal-font: "${FONT_FAMILY} Regular 11"
terminal-box: "terminal_*.png"
terminal-left: "24"
terminal-top: "60"
terminal-width: "100%-48"
terminal-height: "100%-84"

+ boot_menu {
    left = 30%
    top = 45%
    width = 40%
    height = ${BOX_H}

    menu_pixmap_style = "menu_*.png"

    item_font = "${FONT_FAMILY} Regular 22"
    item_color = "${MUTED}"
    selected_item_font = "${FONT_FAMILY} Regular 22"
    selected_item_color = "${ACCENT}"

    icon_width = 0
    icon_height = 0
    item_icon_space = 0

    item_height = 32
    item_padding = 10
    item_spacing = 6

    scrollbar = false
}

+ progress_bar {
    left = 30%
    top = 45%+$(( BOX_H + 24 ))
    width = 40%
    height = 3

    id = "__timeout__"

    bg_color = "${BAR_BG}"
    fg_color = "${ACCENT}"
    border_color = "${BAR_BG}"
}

+ label {
    left = 30%
    top = 45%+$(( BOX_H + 40 ))
    width = 40%
    height = 20

    id = "__timeout__"
    color = "${MUTED}"
    font = "${FONT_FAMILY} Regular 11"
    align = "center"
}

+ label {
    left = 30%
    top = 100%-30
    width = 40%
    height = 20

    color = "${MUTED}"
    font = "${FONT_FAMILY} Regular 11"
    align = "center"
    text = "ENTER BOOT · E EDIT · C COMMAND LINE"
}
THEME

echo "=== Done ==="
