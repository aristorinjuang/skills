#!/usr/bin/env bash
# to-webp.sh — convert images to WebP renditions beside the originals.
#
# Usage:
#   scripts/to-webp.sh <image>... [--widths 480,768,1200]
#                      [--quality 80] [--dry-run] [--force]
#
# For each input image writes <name>-<width>.webp next to the original
# (the original is never modified or overwritten). Existing outputs are
# skipped unless --force. Prints a <picture> snippet per image to paste
# into the markup (fill in the image's real width/height when your
# converter cannot report them).
#
# Converter resolution: cwebp (libwebp), then ImageMagick (magick).
# When neither exists the script prints pinned install hints and exits 1
# — it installs nothing itself.
#
# Exit codes: 0 = converted (or listed), 1 = missing converter / input /
# skipped output, 2 = usage error.
set -u

usage() { awk 'NR==1{next} /^set -u/{exit} {sub(/^# ?/,""); print}' "$0"; }

WIDTHS="480,768,1200" QUALITY=80 LIST=0 FORCE=0
IMAGES=""
while [ $# -gt 0 ]; do
  case "$1" in
    --widths)    WIDTHS="${2:-}"; shift 2 ;;
    --widths=*)  WIDTHS="${1#--widths=}"; shift ;;
    --quality)   QUALITY="${2:-}"; shift 2 ;;
    --quality=*) QUALITY="${1#--quality=}"; shift ;;
    --dry-run|--list) LIST=1; shift ;;
    --force)     FORCE=1; shift ;;
    -h|--help)   usage; exit 0 ;;
    -*) printf 'to-webp.sh: unknown option: %s\n\n' "$1" >&2; usage >&2; exit 2 ;;
    *) IMAGES="$IMAGES$1
"; shift ;;
  esac
done
[ -n "$IMAGES" ] || { usage >&2; exit 2; }
WIDTHS="$(printf '%s' "$WIDTHS" | tr -d '[:space:]')"
QUALITY="$(printf '%s' "$QUALITY" | tr -d '[:space:]')"
case "$QUALITY" in
  *[!0-9]*|'') printf 'to-webp.sh: --quality must be an integer 1-100\n' >&2; exit 2 ;;
esac
if [ "$QUALITY" -lt 1 ] || [ "$QUALITY" -gt 100 ]; then
  printf 'to-webp.sh: --quality must be an integer 1-100\n' >&2; exit 2
fi
# Widths: comma list of positive integers, de-duplicated, order kept.
CLEAN_WIDTHS=""
OLD_IFS="$IFS"; IFS=','
for w in $WIDTHS; do
  IFS="$OLD_IFS"
  case "$w" in
    *[!0-9]*|'') printf 'to-webp.sh: --widths must be positive integers, got "%s"\n' "$w" >&2; exit 2 ;;
  esac
  [ "$w" -gt 0 ] || { printf 'to-webp.sh: --widths must be positive integers, got "%s"\n' "$w" >&2; exit 2; }
  case ",$CLEAN_WIDTHS," in
    *",$w,"*) ;;
    *) CLEAN_WIDTHS="${CLEAN_WIDTHS:+$CLEAN_WIDTHS,}$w" ;;
  esac
  IFS=','
done
IFS="$OLD_IFS"
[ -n "$CLEAN_WIDTHS" ] || { printf 'to-webp.sh: --widths needs at least one width\n' >&2; exit 2; }

CONVERTER=""
if command -v cwebp >/dev/null 2>&1; then CONVERTER=cwebp
elif command -v magick >/dev/null 2>&1; then CONVERTER=magick
fi
if [ -z "$CONVERTER" ]; then
  if [ "$LIST" = 1 ]; then
    CONVERTER=cwebp
    printf 'to-webp.sh: note: no converter installed; dry-run shows the cwebp commands.\n' >&2
  else
    printf 'to-webp.sh: no image converter found (looked for cwebp, then magick).\n' >&2
    printf 'Install one yourself, e.g. libwebp via your OS package manager (brew install webp / apt install webp), or ImageMagick from https://imagemagick.org/script/download.php\n' >&2
    exit 1
  fi
fi

image_size() {
  # Best-effort "WIDTH HEIGHT" for the snippet; prints %s placeholders otherwise.
  if command -v identify >/dev/null 2>&1; then
    identify -format '%w %h' "$1" 2>/dev/null && return 0
  fi
  if [ "$CONVERTER" = magick ]; then
    magick identify -format '%w %h' "$1" 2>/dev/null && return 0
  fi
  printf 'WIDTH HEIGHT'
}

convert_one() {
  # $1 input, $2 width, $3 output
  if [ "$LIST" = 1 ]; then
    if [ "$CONVERTER" = cwebp ]; then
      printf 'would run: cwebp -q %s -resize %s 0 %s -o %s\n' "$QUALITY" "$2" "$1" "$3"
    else
      printf 'would run: magick %s -resize %sx\> -quality %s %s\n' "$1" "$2" "$QUALITY" "$3"
    fi
    return 0
  fi
  if [ "$CONVERTER" = cwebp ]; then
    cwebp -q "$QUALITY" -resize "$2" 0 "$1" -o "$3" 2>/dev/null
  else
    magick "$1" -resize "${2}x>" -quality "$QUALITY" "$3" 2>/dev/null
  fi
}

rc=0
while IFS= read -r img; do
  [ -n "$img" ] || continue
  case "$img" in
    -*) img="./$img" ;;
  esac
  if [ ! -f "$img" ]; then
    printf 'to-webp.sh: not a file: %s\n' "$img" >&2
    rc=1; continue
  fi
  base="$(basename -- "$img")"
  stem="${base%.*}"
  dir="$(dirname -- "$img")"
  ext="$(printf '%s' "$base" | sed -n 's/.*\.\([A-Za-z0-9]*\)$/\1/p' | tr '[:upper:]' '[:lower:]')"
  case "$ext" in
    jpg|jpeg|png|gif|webp|avif|tif|tiff|bmp) ;;
    *) printf 'to-webp.sh: unsupported image type, skipped: %s\n' "$img" >&2; rc=1; continue ;;
  esac
  if [ "$ext" = webp ]; then
    printf 'to-webp.sh: already WebP, skipped: %s\n' "$img" >&2
    rc=1; continue
  fi
  if [ "$ext" = gif ]; then
    printf 'to-webp.sh: note: animated GIF — conversion keeps the first frame only; use gif2webp/img2webp for animated WebP: %s\n' "$img" >&2
  fi
  src_w="$(image_size "$img" | awk '{print $1}')"
  case "$src_w" in *[!0-9]*|'') src_w="" ;; esac
  srcset=""
  OLD_IFS="$IFS"; IFS=','
  for w in $CLEAN_WIDTHS; do
    IFS="$OLD_IFS"
    out="$dir/$stem-$w.webp"
    if [ -n "$src_w" ] && [ "$w" -ge "$src_w" ]; then
      printf 'to-webp.sh: width %s not smaller than source %spx, skipped rendition: %s\n' "$w" "$src_w" "$img" >&2
      continue
    fi
    if [ -e "$out" ] && [ "$FORCE" != 1 ]; then
      printf 'to-webp.sh: output exists, skipped (use --force to regenerate): %s\n' "$out" >&2
      rc=1; continue
    fi
    if ! convert_one "$img" "$w" "$out"; then
      printf 'to-webp.sh: conversion failed: %s -> %s\n' "$img" "$out" >&2
      rc=1; continue
    fi
    [ "$LIST" != 1 ] && printf 'wrote %s (%s bytes)\n' "$out" "$(wc -c < "$out" | tr -d ' ')"
    srcset="${srcset:+$srcset, }$stem-$w.webp ${w}w"
    IFS=','
  done
  IFS="$OLD_IFS"
  [ -n "$srcset" ] || continue
  size="$(image_size "$img")"
  dim_w="$(printf '%s' "$size" | awk '{print $1}')"
  dim_h="$(printf '%s' "$size" | awk '{print $2}')"
  printf '\n<picture>\n'
  printf '  <source srcset="%s" sizes="(max-width: 768px) 100vw, %spx" type="image/webp">\n' "$srcset" "$dim_w"
  printf '  <img src="%s" width="%s" height="%s" alt="" loading="lazy">\n' "$base" "$dim_w" "$dim_h"
  printf '</picture>\n'
done < <(printf '%s\n' "$IMAGES")

[ "$rc" = 0 ] || exit 1
exit 0
