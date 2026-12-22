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

banner() {
  printf '\n'
  set -- \
    "${G1}" "███╗   ███╗ ██████╗ ██╗   ██╗██╗███████╗███╗   ███╗ █████╗ ██╗  ██╗" \
    "${G2}" "████╗ ████║██╔═══██╗██║   ██║██║██╔════╝████╗ ████║██╔══██╗╚██╗██╔╝" \
    "${G3}" "██╔████╔██║██║   ██║██║   ██║██║█████╗  ██╔████╔██║███████║ ╚███╔╝ " \
    "${G4}" "██║╚██╔╝██║██║   ██║╚██╗ ██╔╝██║██╔══╝  ██║╚██╔╝██║██╔══██║ ██╔██╗ " \
    "${G5}" "██║ ╚═╝ ██║╚██████╔╝ ╚████╔╝ ██║███████╗██║ ╚═╝ ██║██║  ██║██╔╝ ██╗" \
    "${G6}" "╚═╝     ╚═╝ ╚═════╝   ╚═══╝  ╚═╝╚══════╝╚═╝     ╚═╝╚═╝  ╚═╝╚═╝  ╚═╝"
  while [ "$#" -gt 0 ]; do
    printf '  %s%s%s%s\n' "$BOLD" "$1" "$2" "$R"
    shift 2
    pause 0.06
  done
  printf '\n'
  # "developed by Eesara", typed out
  printf '  %s' "$GREY"
  for word in developed by; do
    printf '%s ' "$word"
    pause 0.08
  done
  printf '%s%sEesara%s\n' "$R" "$ACCENT" "$R"
  pause 0.1
  printf '  %sMovies & TV in one app · Sinhala & English subtitles%s\n' "$DIM" "$R"
  printf '  %s─────────────────────────────────────────────────────────────────%s\n\n' "$DIM" "$R"
  pause 0.15
}

# Spinner shown while a background job runs: spin <pid> <message>
SPIN_FRAMES="⠋ ⠙ ⠹ ⠸ ⠼ ⠴ ⠦ ⠧ ⠇ ⠏"
spin() {
  pid="$1"
  msg="$2"
  if [ "$FANCY" = 1 ]; then
    while kill -0 "$pid" 2>/dev/null; do
      for f in $SPIN_FRAMES; do
        kill -0 "$pid" 2>/dev/null || break
        printf '\r  %s%s%s %s' "$ACCENT" "$f" "$R" "$msg"
        sleep 0.08
      done
    done
    clear_line
  fi
  wait "$pid"
}

# Progress bar: bar <done-bytes> <total-bytes> <seconds-elapsed> <frame>
BAR_WIDTH=32
bar() {
  got="$1"
  total="$2"
  secs="$3"
  frame="$4"
  pct=$((got * 100 / total))
  fill=$((got * BAR_WIDTH / total))
  cells=""
  i=0
  while [ "$i" -lt "$BAR_WIDTH" ]; do
    if [ "$i" -lt "$fill" ]; then
      # colour each filled cell along the gradient
      case $((i * 6 / BAR_WIDTH)) in
        0) col="$G1" ;; 1) col="$G2" ;; 2) col="$G3" ;; 3) col="$G4" ;; 4) col="$G5" ;; *) col="$G6" ;;
      esac
      cells="${cells}${col}█"
    elif [ "$i" -eq "$fill" ] && [ "$got" -lt "$total" ]; then
      cells="${cells}${WHITE}▓"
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
  set -- $SPIN_FRAMES
  shift $((frame % 10))
  printf '\r  %s%s%s %s%s %s%3d%%%s  %s%d/%d MB  %s  %s%s   ' \
    "$ACCENT" "$1" "$R" "$cells" "$R" "$BOLD" "$pct" "$R" \
    "$GREY" $((got / 1048576)) $((total / 1048576)) "$speed" "$eta" "$R"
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
    spin $! "Checking the download..."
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
if ! spin $! "Installing into ${DEST}..."; then
  fail "Could not install MovieMax into ${DEST}."
fi
ok "Installed into ${DEST}"

# ── Done ─────────────────────────────────────────────────────────────────────
printf '\n  %s╭─────────────────────────────────────────────╮%s\n' "$ACCENT" "$R"
printf '  %s│%s  %s🎬  MovieMax %-8s is ready. Enjoy!%s     %s│%s\n' "$ACCENT" "$R" "$BOLD" "$VERSION" "$R" "$ACCENT" "$R"
printf '  %s╰─────────────────────────────────────────────╯%s\n\n' "$ACCENT" "$R"
pause 0.3
open "${DEST}/MovieMax.app"
