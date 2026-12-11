// ── Sinhala subtitles: parsing, timing and style settings ────────────────────
// Used by the in-player Sinhala subtitle overlay (SinhalaSubs.jsx) and by the
// external-player launcher for downloaded files.

import { storage } from "./storage";

export const SINHALA_LANG = "si";

const STYLE_KEY = "sinhalaSubStyle";

// System fonts that ship with macOS and Windows 10+ and include Sinhala script
export const SINHALA_FONT_STACK =
  '"Noto Sans Sinhala", "Sinhala Sangam MN", "Sinhala MN", "Nirmala UI", "Iskoola Pota", sans-serif';

export const TEXT_COLORS = [
  { id: "white", value: "#ffffff" },
  { id: "yellow", value: "#ffe14d" },
  { id: "cyan", value: "#7cd8ff" },
  { id: "green", value: "#7dffa1" },
];

export const DEFAULT_SUB_STYLE = {
  size: 30, // px at a 720-px-high player; scaled to the actual player height
  color: "#ffffff",
  outline: true, // dark outline/shadow around the text
  bgOpacity: 0.35, // 0 = no box
  // Distance from the bottom, % of the player height. Sits above the area
  // where embedded players draw their own (e.g. English) subtitles.
  position: 22,
};

export function loadSubStyle() {
  const saved = storage.get(STYLE_KEY);
  return saved && typeof saved === "object"
    ? { ...DEFAULT_SUB_STYLE, ...saved }
    : { ...DEFAULT_SUB_STYLE };
}

export function saveSubStyle(style) {
  storage.set(STYLE_KEY, style);
}

// ── SRT / VTT parsing ────────────────────────────────────────────────────────

function toSeconds(stamp) {
  // 00:01:02,345 | 00:01:02.345 | 01:02.345
  const m = String(stamp)
    .trim()
    .match(/^(?:(\d+):)?(\d{1,2}):(\d{1,2})[,.](\d{1,3})$/);
  if (!m) return null;
  const [, h = "0", min, s, ms] = m;
  return (
    Number(h) * 3600 + Number(min) * 60 + Number(s) + Number(ms.padEnd(3, "0")) / 1000
  );
}

function cleanText(text) {
  return text
    .replace(/<[^>]+>/g, "") // HTML-ish tags (<i>, <font ...>)
    .replace(/\{\\[^}]*\}/g, "") // ASS override tags ({\an8})
    .replace(/&nbsp;/g, " ")
    .replace(/&amp;/g, "&")
    .replace(/&lt;/g, "<")
    .replace(/&gt;/g, ">")
    .trim();
}

// ASS/SSA: "Dialogue: Layer,Start,End,Style,Name,MarginL,MarginR,MarginV,Effect,Text"
function parseAss(text) {
  const cues = [];
  let fields = null;
  let inEvents = false;
  for (const line of text.split("\n")) {
    const l = line.trim();
    if (/^\[.+\]$/.test(l)) {
      inEvents = l.toLowerCase() === "[events]";
      continue;
    }
    if (!inEvents) continue;
    if (l.toLowerCase().startsWith("format:")) {
      fields = l
        .slice(7)
        .split(",")
        .map((f) => f.trim().toLowerCase());
      continue;
    }
    if (!l.toLowerCase().startsWith("dialogue:") || !fields) continue;
    const parts = l.slice(9).split(",");
    // Text is the last field and may itself contain commas
    const values = parts.slice(0, fields.length - 1);
    values.push(parts.slice(fields.length - 1).join(","));
    const get = (name) => values[fields.indexOf(name)]?.trim();
    const start = toSeconds(get("start"));
    const end = toSeconds(get("end"));
    const body = cleanText(
      String(get("text") || "")
        .replace(/\\N/g, "\n")
        .replace(/\\n/g, "\n")
        .replace(/\\h/g, " "),
    );
    if (start != null && end != null && end > start && body)
      cues.push({ start, end, text: body });
  }
  return cues;
}

/**
 * Parse SRT, WebVTT or ASS/SSA text into cues sorted by start time.
 * @returns {{start:number,end:number,text:string}[]}
 */
export function parseSubtitles(raw) {
  if (!raw) return [];
  const text = String(raw).replace(/^﻿/, "").replace(/\r\n?/g, "\n");
  if (/^\s*\[script info\]/i.test(text) || /^\[events\]/im.test(text)) {
    return parseAss(text).sort((x, y) => x.start - y.start);
  }
  const cues = [];
  for (const block of text.split(/\n{2,}/)) {
    const lines = block.split("\n").filter((l) => l.trim() !== "");
    const timeIdx = lines.findIndex((l) => l.includes("-->"));
    if (timeIdx === -1) continue;
    const [a, b] = lines[timeIdx].split("-->");
    const start = toSeconds(a);
    const end = toSeconds(String(b).trim().split(/\s+/)[0]);
    if (start == null || end == null || end <= start) continue;
    const body = cleanText(lines.slice(timeIdx + 1).join("\n"));
    if (body) cues.push({ start, end, text: body });
  }
  cues.sort((x, y) => x.start - y.start);
  return cues;
}

/** Find the cue showing at time t (binary search; cues sorted by start). */
export function cueAt(cues, t) {
  let lo = 0;
  let hi = cues.length - 1;
  let found = -1;
  while (lo <= hi) {
    const mid = (lo + hi) >> 1;
    if (cues[mid].start <= t) {
      found = mid;
      lo = mid + 1;
    } else hi = mid - 1;
  }
  // Overlapping cues: walk back a little to find one that still covers t
  for (let i = found; i >= 0 && i > found - 5; i--) {
    if (cues[i].end >= t) return cues[i];
  }
  return null;
}

// ── Style → mpv arguments (downloaded files) ─────────────────────────────────
// mpv colours are #RRGGBB or #AARRGGBB.
export function mpvSubArgs(style, offsetSec = 0) {
  const s = { ...DEFAULT_SUB_STYLE, ...style };
  const alpha = Math.round(Math.min(Math.max(s.bgOpacity, 0), 1) * 255)
    .toString(16)
    .padStart(2, "0");
  const args = [
    `--sub-font-size=${Math.round(s.size * 1.6)}`, // mpv scales to a 720-px canvas
    `--sub-color=${s.color}`,
    `--sub-border-size=${s.outline ? 2.5 : 0}`,
  ];
  // mpv shows one subtitle track at a time, so keep its normal position
  // unless the user moved the slider away from the default
  if (s.position !== DEFAULT_SUB_STYLE.position) {
    args.push(`--sub-pos=${Math.round(100 - s.position)}`);
  }
  if (s.bgOpacity > 0) {
    args.push("--sub-border-style=opaque-box", `--sub-back-color=#${alpha}000000`);
  }
  if (offsetSec) args.push(`--sub-delay=${offsetSec}`);
  return args;
}
