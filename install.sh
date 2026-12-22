#!/bin/sh
# MovieMax installer for macOS
#
#   curl -fsSL https://raw.githubusercontent.com/EesaraMegasooriya/MovieMax/main/install.sh | sh
#
# Downloads the latest MovieMax release from GitHub (the right file for
# Apple Silicon or Intel), checks it against GitHub's SHA-256 checksum,
# installs it into Applications and opens it.

set -eu

REPO="EesaraMegasooriya/MovieMax"
API="https://api.github.com/repos/${REPO}/releases/latest"
PARTS=8

# ── Look ─────────────────────────────────────────────────────────────────────
# Colours and animation only when writing to a terminal.
if [ -t 1 ] && [ "${TERM:-dumb}" != "dumb" ] && [ -z "${NO_COLOR:-}" ]; then
  FANCY=1
  E="$(printf '\033')"
  R="${E}[0m"
  BOLD="${E}[1m"
  DIM="${E}[2m"
  GREY="${E}[38;5;245m"
  WHITE="${E}[38;5;255m"
  GREEN="${E}[38;5;48m"
  RED="${E}[38;5;203m"
  ACCENT="${E}[38;5;39m"
  # Blue gradient, light to deep
  G1="${E}[38;5;51m" G2="${E}[38;5;45m" G3="${E}[38;5;39m"
  G4="${E}[38;5;33m" G5="${E}[38;5;27m" G6="${E}[38;5;21m"
else
  FANCY=0
  E="" R="" BOLD="" DIM="" GREY="" WHITE="" GREEN="" RED="" ACCENT=""
  G1="" G2="" G3="" G4="" G5="" G6=""
fi

pause() { [ "$FANCY" = 1 ] && sleep "$1" || true; }
cursor_off() { [ "$FANCY" = 1 ] && printf '%s[?25l' "$E" || true; }
cursor_on() { [ "$FANCY" = 1 ] && printf '%s[?25h' "$E" || true; }
clear_line() { [ "$FANCY" = 1 ] && printf '\r%s[2K' "$E" || printf '\n'; }

ok() { printf '  %s✓%s %s\n' "$GREEN" "$R" "$*"; }
info() { printf '  %s•%s %s\n' "$ACCENT" "$R" "$*"; }
fail() {
  clear_line
  printf '\n  %s✗ %s%s\n\n' "$RED" "$*" "$R" >&2
  exit 1
}

# Letter pieces: seg <letter-id> <row 1-6> sets SEG
seg() {
  case "$1$2" in
    01) SEG='███╗   ███╗' ;;
    02) SEG='████╗ ████║' ;;
    03) SEG='██╔████╔██║' ;;
    04) SEG='██║╚██╔╝██║' ;;
    05) SEG='██║ ╚═╝ ██║' ;;
    06) SEG='╚═╝     ╚═╝' ;;
    11) SEG=' ██████╗ ' ;;
    12) SEG='██╔═══██╗' ;;
    13) SEG='██║   ██║' ;;
    14) SEG='██║   ██║' ;;
    15) SEG='╚██████╔╝' ;;
    16) SEG=' ╚═════╝ ' ;;
    21) SEG='██╗   ██╗' ;;
    22) SEG='██║   ██║' ;;
    23) SEG='██║   ██║' ;;
    24) SEG='╚██╗ ██╔╝' ;;
    25) SEG=' ╚████╔╝ ' ;;
    26) SEG='  ╚═══╝  ' ;;
    31) SEG='██╗' ;;
    32) SEG='██║' ;;
    33) SEG='██║' ;;
    34) SEG='██║' ;;
    35) SEG='██║' ;;
    36) SEG='╚═╝' ;;
    41) SEG='███████╗' ;;
    42) SEG='██╔════╝' ;;
    43) SEG='█████╗  ' ;;
    44) SEG='██╔══╝  ' ;;
    45) SEG='███████╗' ;;
    46) SEG='╚══════╝' ;;
    51) SEG=' █████╗ ' ;;
    52) SEG='██╔══██╗' ;;
    53) SEG='███████║' ;;
    54) SEG='██╔══██║' ;;
    55) SEG='██║  ██║' ;;
    56) SEG='╚═╝  ╚═╝' ;;
    61) SEG='██╗  ██╗' ;;
    62) SEG='╚██╗██╔╝' ;;
    63) SEG=' ╚███╔╝ ' ;;
    64) SEG=' ██╔██╗ ' ;;
    65) SEG='██╔╝ ██╗' ;;
    66) SEG='╚═╝  ╚═╝' ;;
  esac
}

# The word, as letter ids (the second M reuses 0) and widths
WORD="0 1 2 3 4 0 5 6"
width_of() {
  case "$1" in
    0) W=11 ;; 1 | 2) W=9 ;; 3) W=3 ;; *) W=8 ;;
  esac
}
HILITE="${E:+${E}[1;38;5;231m}"
EL="${E:+${E}[K}" # clear to end of line

# draw_logo <letters-shown> <highlighted-letter-position or -1>
draw_logo() {
  shown="$1"
  hl="$2"
  for row in 1 2 3 4 5 6; do
    case "$row" in
      1) col="$G1" ;; 2) col="$G2" ;; 3) col="$G3" ;; 4) col="$G4" ;; 5) col="$G5" ;; *) col="$G6" ;;
    esac
    line="  ${BOLD}"
    pos=0
    for id in $WORD; do
      if [ "$pos" -lt "$shown" ]; then
        seg "$id" "$row"
        if [ "$pos" -eq "$hl" ]; then line="${line}${HILITE}${SEG}"; else line="${line}${col}${SEG}"; fi
      else
        width_of "$id"
        line="${line}$(printf '%*s' "$W" '')"
      fi
      pos=$((pos + 1))
    done
    printf '%s%s%s\n' "$line" "$R" "$EL"
  done
}

# Type text one character at a time, with a blinking block cursor
type_out() { # $1 = colour, $2 = text (ASCII)
  printf '%s' "$1"
  printf '%s\n' "$2" | fold -w1 | while IFS= read -r ch; do
    printf '%s%s█%s%s\b' "${ch:- }" "$ACCENT" "$R" "$1"
    sleep 0.035
  done
  printf ' \b%s' "$R"
}

banner() {
  printf '\n'
  if [ "$FANCY" = 1 ]; then
    # Build the word letter by letter; each new letter lands in white
    draw_logo 0 -1
    k=1
    while [ "$k" -le 8 ]; do
      printf '%s[6A' "$E"
      draw_logo "$k" $((k - 1))
      sleep 0.07
      k=$((k + 1))
    done
    # A light sweep across the finished logo
    for h in 0 1 2 3 4 5 6 7 -1; do
      printf '%s[6A' "$E"
      draw_logo 8 "$h"
      sleep 0.045
    done
  else
    draw_logo 8 -1
  fi
  printf '\n  '
  if [ "$FANCY" = 1 ]; then
    type_out "$GREY" "developed by "
    type_out "${BOLD}${ACCENT}" "Eesara"
  else
    printf 'developed by Eesara'
  fi
  printf '\n'
  pause 0.1
  printf '  %sMovies & TV in one app · Sinhala & English subtitles%s\n' "$DIM" "$R"
  # The rule draws itself from left to right
  if [ "$FANCY" = 1 ]; then
    printf '  %s' "$DIM"
    i=0
    while [ "$i" -lt 13 ]; do
      printf '─────'
      sleep 0.012
      i=$((i + 1))
    done
    printf '%s\n\n' "$R"
  else
    printf '  -----------------------------------------------------------------\n\n'
  fi
  pause 0.1
}

# Spinner shown while a background job runs: spin <pid> <message> [style]
SPIN_DOTS="⠋ ⠙ ⠹ ⠸ ⠼ ⠴ ⠦ ⠧ ⠇ ⠏"
SPIN_CIRCLE="◐ ◓ ◑ ◒"
SPIN_BOUNCE="▁ ▂ ▃ ▄ ▅ ▆ ▇ █ ▇ ▆ ▅ ▄ ▃ ▂"
spin() {
  pid="$1"
  msg="$2"
  case "${3:-dots}" in
    circle) frames="$SPIN_CIRCLE" ;; bounce) frames="$SPIN_BOUNCE" ;; *) frames="$SPIN_DOTS" ;;
  esac
  if [ "$FANCY" = 1 ]; then
    n=0
    while kill -0 "$pid" 2>/dev/null; do
      for f in $frames; do
        kill -0 "$pid" 2>/dev/null || break
        # the message gently pulses between two shades
        if [ $((n / 6 % 2)) -eq 0 ]; then mc="$WHITE"; else mc="$GREY"; fi
        printf '\r  %s%s%s %s%s%s' "$ACCENT" "$f" "$R" "$mc" "$msg" "$R"
        n=$((n + 1))
        sleep 0.08
      done
    done
    clear_line
  fi
  wait "$pid"
}

# Progress bar: bar <done-bytes> <total-bytes> <seconds-elapsed> <frame>
# A bright shimmer runs along the filled part while it grows.
BAR_WIDTH=32
SHINE="${E:+${E}[38;5;195m}"
bar() {
  got="$1"
  total="$2"
  secs="$3"
  frame="$4"
  pct=$((got * 100 / total))
  fill=$((got * BAR_WIDTH / total))
  shine=-5
  [ "$fill" -gt 0 ] && [ "$got" -lt "$total" ] && shine=$((frame % (fill + 6)))
  cells=""
  i=0
  while [ "$i" -lt "$BAR_WIDTH" ]; do
    if [ "$i" -lt "$fill" ]; then
      if [ "$i" -eq "$shine" ] || [ "$i" -eq $((shine - 1)) ]; then
        col="$SHINE"
      else
        case $((i * 6 / BAR_WIDTH)) in
          0) col="$G1" ;; 1) col="$G2" ;; 2) col="$G3" ;; 3) col="$G4" ;; 4) col="$G5" ;; *) col="$G6" ;;
        esac
      fi
      cells="${cells}${col}█"
    elif [ "$i" -eq "$fill" ] && [ "$got" -lt "$total" ]; then
      if [ $((frame % 2)) -eq 0 ]; then cells="${cells}${WHITE}▓"; else cells="${cells}${GREY}▒"; fi
    else
      cells="${cells}${DIM}░${R}"
    fi
    i=$((i + 1))
  done
  speed=""
  eta=""
  if [ "$secs" -gt 0 ] && [ "$got" -gt 0 ]; then
    bps=$((got / secs))
    speed="$((bps / 1048576)).$(((bps % 1048576) * 10 / 1048576)) MB/s"
    if [ "$got" -lt "$total" ] && [ "$bps" -gt 0 ]; then
      left=$(((total - got) / bps))
      eta="$((left / 60))m $((left % 60))s left"
    fi
  fi
  set -- $SPIN_DOTS
  shift $((frame % 10))
  printf '\r  %s%s%s %s%s %s%3d%%%s  %s%d/%d MB  %s  %s%s   ' \
    "$ACCENT" "$1" "$R" "$cells" "$R" "$BOLD" "$pct" "$R" \
    "$GREY" $((got / 1048576)) $((total / 1048576)) "$speed" "$eta" "$R"
}

# Finish: twinkling sparkles, then the box draws itself
celebrate() {
  version="$1"
  if [ "$FANCY" != 1 ]; then
    printf '\n  MovieMax %s is ready. Enjoy!\n\n' "$version"
    return
  fi
  printf '\n'
  f=0
  while [ "$f" -lt 14 ]; do
    line="  "
    j=0
    while [ "$j" -lt 23 ]; do
      case $(((j * 7 + f * 3) % 11)) in
        0) line="${line}${G1}✦ " ;; 3) line="${line}${E}[38;5;226m★ " ;;
        5) line="${line}${G3}✧ " ;; 8) line="${line}${E}[38;5;213m⋆ " ;;
        *) line="${line}  " ;;
      esac
      j=$((j + 1))
    done
    printf '\r%s%s' "$line" "$R"
    sleep 0.07
    f=$((f + 1))
  done
  printf '\n'
  # Top border grows, then the message and bottom border appear
  printf '  %s╭' "$ACCENT"
  i=0
  while [ "$i" -lt 9 ]; do
    printf '─────'
    sleep 0.015
    i=$((i + 1))
  done
  printf '╮%s\n' "$R"
  printf '  %s│%s  %s🎬  MovieMax %-8s is ready. Enjoy!%s     %s│%s\n' "$ACCENT" "$R" "$BOLD" "$version" "$R" "$ACCENT" "$R"
  printf '  %s╰─────────────────────────────────────────────╯%s\n\n' "$ACCENT" "$R"
}

# ── Checks ───────────────────────────────────────────────────────────────────
[ "$(uname -s)" = "Darwin" ] || fail "This installer is for macOS. On Windows, use install.ps1."

# Apple Silicon or Intel (hw.optional.arm64 is also 1 inside Rosetta)
if [ "$(sysctl -in hw.optional.arm64 2>/dev/null || true)" = "1" ]; then
  ASSET="MovieMax-arm64.dmg"
  CHIP="Apple Silicon"
else
  ASSET="MovieMax-64bit-Intel.dmg"
  CHIP="Intel"
fi

TMP="$(mktemp -d "${TMPDIR:-/tmp}/moviemax-install.XXXXXX")"
MNT="${TMP}/mnt"
cleanup() {
  rc=$?
  cursor_on
  [ -d "$MNT" ] && hdiutil detach "$MNT" -quiet -force >/dev/null 2>&1 || true
  rm -rf "$TMP"
  exit "$rc"
}
trap cleanup EXIT
trap 'exit 130' INT TERM

cursor_off
banner

# ── Find the latest release ──────────────────────────────────────────────────
curl -fsSL -H "User-Agent: MovieMax-Installer" "$API" -o "${TMP}/release.json" &
spin $! "Looking for the latest version..." ||
  fail "Could not reach GitHub. Check your internet connection."

json() { plutil -extract "$1" raw -o - "${TMP}/release.json" 2>/dev/null; }

VERSION="$(json tag_name)" || fail "Could not read the latest release."
URL=""
SIZE=""
DIGEST=""
i=0
while NAME="$(json "assets.${i}.name")"; do
  if [ "$NAME" = "$ASSET" ]; then
    URL="$(json "assets.${i}.browser_download_url")"
    SIZE="$(json "assets.${i}.size")"
    DIGEST="$(json "assets.${i}.digest" || true)"
    break
  fi
  i=$((i + 1))
done
[ -n "$URL" ] || fail "${ASSET} was not found in release ${VERSION}."

ok "Found ${BOLD}MovieMax ${VERSION}${R} for your ${CHIP} Mac"

# ── Download in parts, several at once ───────────────────────────────────────
# GitHub slows down each single connection, so the file is fetched in
# ${PARTS} pieces in parallel and joined afterwards.
FILE="${TMP}/${ASSET}"
PART_SIZE=$(((SIZE + PARTS - 1) / PARTS))

part_range() { # $1 = part number -> sets START and END
  START=$(($1 * PART_SIZE))
  END=$((START + PART_SIZE - 1))
  if [ "$END" -ge "$SIZE" ]; then END=$((SIZE - 1)); fi
}

fetch_part() { # $1 = part number
  part_range "$1"
  curl -fsSL --retry 5 --retry-delay 1 --connect-timeout 20 \
    -r "${START}-${END}" -o "${TMP}/part.$1" "$URL"
}

part_ok() { # $1 = part number
  part_range "$1"
  [ -f "${TMP}/part.$1" ] && [ "$(stat -f%z "${TMP}/part.$1")" -eq $((END - START + 1)) ]
}

downloaded() {
  total=0
  for f in "${TMP}"/part.*; do
    if [ -f "$f" ]; then total=$((total + $(stat -f%z "$f"))); fi
  done
  echo "$total"
}

PIDS=""
n=0
while [ "$n" -lt "$PARTS" ]; do
  fetch_part "$n" &
  PIDS="${PIDS} $!"
  n=$((n + 1))
done

T0=$(date +%s)
frame=0
while :; do
  running=0
  for pid in $PIDS; do
    if kill -0 "$pid" 2>/dev/null; then running=1; fi
  done
  got=$(downloaded)
  if [ "$FANCY" = 1 ]; then
    bar "$got" "$SIZE" $(($(date +%s) - T0)) "$frame"
  fi
  [ "$running" -eq 0 ] && break
  frame=$((frame + 1))
  sleep 0.2
done
for pid in $PIDS; do wait "$pid" 2>/dev/null || true; done

# Retry any piece that did not arrive complete
n=0
while [ "$n" -lt "$PARTS" ]; do
  tries=0
  until part_ok "$n"; do
    tries=$((tries + 1))
    [ "$tries" -gt 3 ] && fail "Download failed. Please run the installer again."
    rm -f "${TMP}/part.${n}"
    fetch_part "$n" || true
  done
  n=$((n + 1))
done
SECS=$(($(date +%s) - T0))
[ "$FANCY" = 1 ] && bar "$SIZE" "$SIZE" "$SECS" 0
clear_line
ok "Downloaded $((SIZE / 1048576)) MB in ${SECS}s"

n=0
: >"$FILE"
while [ "$n" -lt "$PARTS" ]; do
  cat "${TMP}/part.${n}" >>"$FILE"
  rm -f "${TMP}/part.${n}"
  n=$((n + 1))
done

# ── Check the file is exactly the one GitHub published ───────────────────────
case "$DIGEST" in
  sha256:*)
    ( shasum -a 256 "$FILE" | cut -d' ' -f1 >"${TMP}/sum" ) &
    spin $! "Checking the download..." circle
    [ "sha256:$(cat "${TMP}/sum")" = "$DIGEST" ] ||
      fail "The download is damaged (checksum mismatch). Please run the installer again."
    ok "Checksum verified ${DIM}(genuine GitHub release)${R}"
    ;;
  *)
    [ "$(stat -f%z "$FILE")" -eq "$SIZE" ] || fail "The download is incomplete. Please run the installer again."
    ;;
esac

# ── Install ──────────────────────────────────────────────────────────────────
if [ -w /Applications ]; then
  DEST="/Applications"
else
  DEST="${HOME}/Applications"
  mkdir -p "$DEST"
fi

if pgrep -x MovieMax >/dev/null 2>&1; then
  pkill -x MovieMax || true
  sleep 2
  ok "Closed the running MovieMax"
fi

install_app() {
  mkdir -p "$MNT"
  hdiutil attach -nobrowse -noautoopen -readonly -mountpoint "$MNT" "$FILE" -quiet || exit 11
  rm -rf "${DEST}/MovieMax.app.installing"
  ditto "${MNT}/MovieMax.app" "${DEST}/MovieMax.app.installing" || exit 12
  hdiutil detach "$MNT" -quiet -force >/dev/null 2>&1 || true
  rm -rf "${DEST}/MovieMax.app"
  mv "${DEST}/MovieMax.app.installing" "${DEST}/MovieMax.app" || exit 12
}
install_app &
if ! spin $! "Installing into ${DEST}..." bounce; then
  fail "Could not install MovieMax into ${DEST}."
fi
ok "Installed into ${DEST}"

# ── Done ─────────────────────────────────────────────────────────────────────
celebrate "$VERSION"
pause 0.3
open "${DEST}/MovieMax.app"
