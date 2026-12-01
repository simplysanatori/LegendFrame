#!/bin/bash
# Linux version of "Fix HD texture pack.bat": adds the missing mipmaps to the
# AI-Enhanced HD texture pack for Tomb Raider: Legend
# (https://www.nexusmods.com/tombraiderlegend/mods/97), so distant textures
# stop shimmering.
#
#   ./fix-hd-texture-pack.sh [options] <unpacked pack folder>
#
#   --max N      cap textures at N pixels (default: asked; 2048 recommended)
#   --full       keep the full size (4K where the pack has it)
#   --game DIR   the game folder to move the result into (default: found in
#                the Steam libraries, app 7000)
#   --move       move the result into <game>/mods without asking
#   --no-move    leave the result in "<pack> - mipmapped"
#   --yes        answer yes to the other questions (start, low disk space)
#
# The pack's own files are never changed: the converted copies go into a new
# folder beside it. Run it again with the same folder after an interruption;
# finished files are skipped. drm_mipgen is built with build-linux.sh if it
# is not next to this script. For the Steam Frame, see docs/HD-TEXTURES.md.
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
TOOL="$HERE/drm_mipgen"
REF="$HERE/origtex.txt"
APPID=7000
MAX="" CAP_SET=0 GAME="" MOVE="" YES=0 SRC=""

die() { echo "ERROR: $*" >&2; exit 1; }
ask() {   # ask "question" -> 0 for yes
  [ "$YES" = 1 ] && return 0
  [ -t 0 ] || die "$1 (no terminal to ask; pass --yes)"
  local a; read -r -p "$1 [y/N] " a; [[ "$a" =~ ^[Yy] ]]
}

while [ $# -gt 0 ]; do
  case "$1" in
    --max) [ $# -ge 2 ] || die "--max needs a size"; MAX="$2"; CAP_SET=1; shift ;;
    --full) MAX=""; CAP_SET=1 ;;
    --game) [ $# -ge 2 ] || die "--game needs a folder"; GAME="$2"; shift ;;
    --move) MOVE=1 ;;
    --no-move) MOVE=0 ;;
    --yes|-y) YES=1 ;;
    -h|--help) sed -n '2,20p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    -*) die "unknown option $1 (see --help)" ;;
    *) SRC="$1" ;;
  esac
  shift
done

[ -f "$REF" ] || die "origtex.txt is missing; keep this script next to it."
if [ ! -x "$TOOL" ]; then
  echo "drm_mipgen is not built yet; building it (needs g++)..."
  "$HERE/build-linux.sh" || die "building drm_mipgen failed"
fi

# --- 1. the pack's folder ---------------------------------------------------
if [ -z "$SRC" ]; then
  [ -t 0 ] || die "give the texture pack's folder"
  read -r -p "Folder with the texture pack's .drm files: " SRC
fi
SRC="${SRC%/}"
[ -d "$SRC" ] || die "not a folder: $SRC (unpack the downloaded archive first)"
SRC="$(cd "$SRC" && pwd)"
COUNT="$(find "$SRC" -type f -iname '*.drm' | wc -l)"
[ "$COUNT" -gt 0 ] || die "no .drm files in $SRC or its subfolders"
DEST="$SRC - mipmapped"
SIZE_B="$(find "$SRC" -type f -iname '*.drm' -printf '%s\n' | awk '{s+=$1} END {printf "%.0f", s}')"
FREE_B="$(df -B1 --output=avail "$(dirname "$SRC")" | tail -n1 | tr -d ' ')"
gb() { awk -v b="$1" 'BEGIN {printf "%.1f", b / 1073741824}'; }
echo "Found $COUNT .drm files, $(gb "$SIZE_B") GB, in:"
echo "  $SRC"

# --- 2. size cap ------------------------------------------------------------
if [ "$CAP_SET" = 0 ]; then
  [ -t 0 ] || die "choose --max 2048 or --full"
  echo
  echo "Texture size:"
  echo "  1 = cap at 2048 pixels  (recommended for VR: the game is 32-bit and"
  echo "      can run out of memory with full 4K textures)"
  echo "  2 = keep full size      (4K where the pack has it)"
  read -r -p "Choose 1 or 2: " c
  case "$c" in 1) MAX=2048 ;; 2) MAX="" ;; *) die "no choice made" ;; esac
fi
# Room needed: as the .bat reckons it (a 2048 cap rarely needs more than
# the pack's size; full size with added mip chains up to 1.4x).
if [ -n "$MAX" ]; then NEED_B="$SIZE_B"; CAPNAME="${MAX} cap"; else NEED_B=$((SIZE_B * 14 / 10)); CAPNAME="full size"; fi
echo
echo "The result goes into:"
echo "  $DEST"
echo "It needs about $(gb "$NEED_B") GB; $(gb "$FREE_B") GB is free there."
if [ "$FREE_B" -lt "$NEED_B" ]; then
  echo "WARNING: that may not be enough space."
  ask "Try anyway?" || exit 1
fi
echo "This can take from several minutes to over an hour."
ask "Start now?" || exit 1

# --- 3. convert -------------------------------------------------------------
ARGS=(--out "$DEST" --ref "$REF")
[ -n "$MAX" ] && ARGS+=(--max "$MAX")
set +e
"$TOOL" "${ARGS[@]}" "$SRC"
ERR=$?
set -e
[ "$ERR" = 0 ] || echo "Some files could not be converted (see above). The rest are in $DEST"
echo "Done ($CAPNAME)."

# --- 4. into the game -------------------------------------------------------
if [ -z "$MOVE" ]; then
  if [ -t 0 ] && [ "$YES" = 0 ]; then
    read -r -p "Move them into the game's mods folder now? [y/N] " a
    [[ "$a" =~ ^[Yy] ]] && MOVE=1 || MOVE=0
  else
    MOVE=0
  fi
fi
if [ "$MOVE" != 1 ]; then
  echo "Move every .drm file from"
  echo "  $DEST"
  echo "into the \"mods\" folder inside the game folder (make it if missing)."
  echo "For the Steam Frame, see docs/HD-TEXTURES.md."
  exit "$ERR"
fi

if [ -z "$GAME" ]; then
  for steam in "$HOME/.local/share/Steam" "$HOME/.steam/steam"; do
    vdf="$steam/steamapps/libraryfolders.vdf"
    [ -f "$vdf" ] || continue
    while IFS= read -r lib; do
      mf="$lib/steamapps/appmanifest_$APPID.acf"
      [ -f "$mf" ] || continue
      dir="$(sed -n 's/^[[:space:]]*"installdir"[[:space:]]*"\(.*\)".*/\1/p' "$mf" | head -n1)"
      if [ -n "$dir" ] && [ -f "$lib/steamapps/common/$dir/trl.exe" ]; then GAME="$lib/steamapps/common/$dir"; break 2; fi
    done < <(sed -n 's/^[[:space:]]*"path"[[:space:]]*"\(.*\)".*/\1/p' "$vdf")
  done
fi
[ -n "$GAME" ] && [ -f "$GAME/trl.exe" ] || die "trl.exe not found (pass --game <folder>). The files are in $DEST"
if ! ls "$GAME"/*.asi >/dev/null 2>&1 && ! ls "$GAME"/scripts/*.asi >/dev/null 2>&1; then
  echo "NOTE: no .asi file in the game folder. Install TR7-Menu-Hook too, or the game"
  echo "ignores the mods folder (docs/HD-TEXTURES.md)."
fi
mkdir -p "$GAME/mods"
EXISTING="$(find "$GAME/mods" -maxdepth 1 -type f -iname '*.drm' | wc -l)"
if [ "$EXISTING" -gt 0 ]; then
  echo "The mods folder already has $EXISTING .drm files; files with the same names are replaced."
  ask "Go ahead?" || { echo "The files are in $DEST"; exit 1; }
fi
find "$DEST" -maxdepth 1 -type f -iname '*.drm' -exec mv -f -t "$GAME/mods" {} +
rmdir "$DEST" 2>/dev/null || true
echo "Done: the textures are in $GAME/mods"
exit "$ERR"
