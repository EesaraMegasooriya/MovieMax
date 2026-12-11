// ── Sinhala subtitles for the streaming player ───────────────────────────────
// Renders a "සිංහල" button for the player's overlay bar, a settings panel
// (source, style, timing) and the subtitle text itself, drawn over the
// embedded player and kept in sync with its <video> element.

import { useCallback, useEffect, useLayoutEffect, useRef, useState } from "react";
import { createPortal } from "react-dom";
import { useTranslation } from "react-i18next";
import { storage, secureStorage, STORAGE_KEYS } from "../utils/storage";
import {
  SINHALA_LANG,
  SINHALA_FONT_STACK,
  TEXT_COLORS,
  DEFAULT_SUB_STYLE,
  loadSubStyle,
  saveSubStyle,
  parseSubtitles,
  cueAt,
} from "../utils/sinhalaSubs";

const ENABLED_KEY = "sinhalaSubEnabled";
const CLOCK_POLL_MS = 250;
const BASE_PLAYER_HEIGHT = 720; // style.size is in px at a 720-px-high player

async function getApiKeys() {
  const [subdl, wyzie] = await Promise.all([
    secureStorage.get(STORAGE_KEYS.SUBDL_API_KEY),
    secureStorage.get(STORAGE_KEYS.WYZIE_API_KEY),
  ]);
  return {
    subdlApiKey: subdl || import.meta.env.VITE_SUBDL_API_KEY || "",
    wyzieApiKey: wyzie || import.meta.env.VITE_WYZIE_API_KEY || "",
  };
}

export default function SinhalaSubs({
  webviewRef,
  wrapRef,
  tmdbId,
  mediaType,
  season = null,
  episode = null,
  disabled = false,
}) {
  const { t } = useTranslation();
  const btnRef = useRef(null);
  const panelRef = useRef(null);

  const [open, setOpen] = useState(false);
  const [panelPos, setPanelPos] = useState(null);
  const [enabled, setEnabled] = useState(() => storage.get(ENABLED_KEY) === true);
  const [style, setStyle] = useState(loadSubStyle);
  const [offset, setOffset] = useState(0); // seconds, + = later

  const [status, setStatus] = useState("idle"); // idle | searching | loading | ready | none | error
  const [message, setMessage] = useState("");
  const [results, setResults] = useState([]);
  const [selectedId, setSelectedId] = useState(null);
  const [cues, setCues] = useState([]);
  const [sourceLabel, setSourceLabel] = useState("");
  const [waitingForVideo, setWaitingForVideo] = useState(false);

  // ── Load one online result ──────────────────────────────────────────────
  const loadResult = useCallback(async (r) => {
    if (!r) return;
    setSelectedId(r.file_id);
    setStatus("loading");
    const res = await window.electron?.fetchSubtitleText?.({
      fileId: r.file_id,
      directUrl: r.direct_url,
    });
    const parsed = res?.ok ? parseSubtitles(res.text) : [];
    if (parsed.length) {
      setCues(parsed);
      setSourceLabel(r.release || r.file_name || "Online");
      setStatus("ready");
      setMessage("");
    } else {
      setCues([]);
      setStatus("error");
      setMessage(res?.error || t("sinhalaSubs.unreadable"));
    }
  }, [t]);

  // ── Search when switched on, and for every new movie / episode ──────────
  const searchSeq = useRef(0);
  useEffect(() => {
    setOffset(0);
    setCues([]);
    setResults([]);
    setSelectedId(null);
    setSourceLabel("");
    if (!enabled || !tmdbId) {
      setStatus("idle");
      return;
    }
    const seq = ++searchSeq.current;
    (async () => {
      setStatus("searching");
      setMessage("");
      const keys = await getApiKeys();
      const res = await window.electron?.searchSubtitles?.({
        tmdbId,
        mediaType,
        season,
        episode,
        languages: SINHALA_LANG,
        ...keys,
      });
      if (seq !== searchSeq.current) return; // a newer search started
      const list = (res?.ok ? res.results : []).filter((r) =>
        /^(si|sin|sinhala)$/i.test(String(r.language || "").trim()),
      );
      setResults(list);
      if (list.length) {
        loadResult(list[0]);
      } else {
        setStatus("none");
        setMessage(
          !keys.subdlApiKey && !keys.wyzieApiKey
            ? t("sinhalaSubs.noKey")
            : t("sinhalaSubs.noneOnline"),
        );
      }
    })();
  }, [enabled, tmdbId, mediaType, season, episode, loadResult, t]);

  // ── Local file ──────────────────────────────────────────────────────────
  const pickFile = async () => {
    const res = await window.electron?.pickSubtitleFile?.();
    if (!res || res.canceled) return;
    const parsed = res.ok ? parseSubtitles(res.text) : [];
    if (!parsed.length) {
      setStatus("error");
      setMessage(res.error || t("sinhalaSubs.unreadable"));
      return;
    }
    if (!enabled) {
      setEnabled(true);
      storage.set(ENABLED_KEY, true);
    }
    searchSeq.current++; // ignore any search still running
    setSelectedId("local");
    setCues(parsed);
    setOffset(0);
    setSourceLabel(res.name);
    setStatus("ready");
    setMessage("");
  };

  const toggleEnabled = () => {
    const next = !enabled;
    setEnabled(next);
    storage.set(ENABLED_KEY, next);
  };

  const updateStyle = (patch) => {
    setStyle((s) => {
      const next = { ...s, ...patch };
      saveSubStyle(next);
      return next;
    });
  };

  // ── Panel open / close ──────────────────────────────────────────────────
  // Place the panel under its button and keep it inside the window
  const placePanel = useCallback(() => {
    const rect = btnRef.current?.getBoundingClientRect();
    if (!rect) return;
    const width = 320;
    const top = rect.bottom + 8;
    setPanelPos({
      top,
      left: Math.max(12, Math.min(rect.left, window.innerWidth - width - 12)),
      maxHeight: Math.max(160, window.innerHeight - top - 12),
    });
  }, []);

  const togglePanel = () => {
    if (!open) placePanel();
    setOpen((v) => !v);
  };

  // Follow the button when the page scrolls or the window is resized
  useEffect(() => {
    if (!open) return;
    window.addEventListener("scroll", placePanel, true);
    window.addEventListener("resize", placePanel);
    return () => {
      window.removeEventListener("scroll", placePanel, true);
      window.removeEventListener("resize", placePanel);
    };
  }, [open, placePanel]);

  useEffect(() => {
    if (!open) return;
    const onDown = (e) => {
      if (panelRef.current?.contains(e.target) || btnRef.current?.contains(e.target))
        return;
      setOpen(false);
    };
    const onKey = (e) => e.key === "Escape" && setOpen(false);
    document.addEventListener("mousedown", onDown);
    document.addEventListener("keydown", onKey);
    return () => {
      document.removeEventListener("mousedown", onDown);
      document.removeEventListener("keydown", onKey);
    };
  }, [open]);

  // ── Video clock: poll the embedded player, interpolate between polls ────
  const clockRef = useRef(null); // { t, paused, rate, at }
  const showing = enabled && cues.length > 0 && !disabled;

  useEffect(() => {
    if (!showing) return;
    let alive = true;
    let misses = 0;
    const poll = async () => {
      const wv = webviewRef.current;
      let r = null;
      try {
        const id = wv?.getWebContentsId?.();
        if (id != null) r = await window.electron?.queryVideoClock?.(id);
      } catch {}
      if (!alive) return;
      if (r) {
        clockRef.current = { ...r, at: performance.now() };
        misses = 0;
        setWaitingForVideo(false);
      } else if (++misses > 12) {
        clockRef.current = null;
        setWaitingForVideo(true);
      }
    };
    poll();
    const id = setInterval(poll, CLOCK_POLL_MS);
    return () => {
      alive = false;
      clearInterval(id);
      clockRef.current = null;
    };
  }, [showing, webviewRef]);

  const [cueText, setCueText] = useState("");
  const offsetRef = useRef(offset);
  offsetRef.current = offset;

  useEffect(() => {
    if (!showing) {
      setCueText("");
      return;
    }
    let raf;
    let last = "";
    const tick = () => {
      const c = clockRef.current;
      let text = "";
      if (c) {
        const elapsed = c.paused ? 0 : ((performance.now() - c.at) / 1000) * c.rate;
        const cue = cueAt(cues, c.t + elapsed - offsetRef.current);
        text = cue ? cue.text : "";
      }
      if (text !== last) {
        last = text;
        setCueText(text);
      }
      raf = requestAnimationFrame(tick);
    };
    raf = requestAnimationFrame(tick);
    return () => cancelAnimationFrame(raf);
  }, [showing, cues]);

  // ── Scale text with the player size ─────────────────────────────────────
  const [wrapHeight, setWrapHeight] = useState(BASE_PLAYER_HEIGHT);
  useLayoutEffect(() => {
    const el = wrapRef.current;
    if (!el) return;
    const ro = new ResizeObserver(([entry]) =>
      setWrapHeight(entry.contentRect.height || BASE_PLAYER_HEIGHT),
    );
    ro.observe(el);
    return () => ro.disconnect();
  }, [wrapRef]);

  const fontPx = Math.max(12, (style.size * wrapHeight) / BASE_PLAYER_HEIGHT);
  const textShadow = style.outline
    ? "0 0 3px #000, 0 0 3px #000, 0 2px 4px rgba(0,0,0,0.9), 0 0 1px #000"
    : "none";

  const overlay =
    showing && wrapRef.current
      ? createPortal(
          <div className="si-sub-layer" aria-live="polite">
            {cueText && (
              <div className="si-sub-line" style={{ bottom: `${style.position}%` }}>
                <span
                  className="si-sub-text"
                  lang="si"
                  style={{
                    fontFamily: SINHALA_FONT_STACK,
                    fontSize: fontPx,
                    color: style.color,
                    textShadow,
                    background:
                      style.bgOpacity > 0 ? `rgba(0,0,0,${style.bgOpacity})` : "transparent",
                  }}
                >
                  {cueText}
                </span>
              </div>
            )}
          </div>,
          wrapRef.current,
        )
      : null;

  const statusText =
    status === "searching"
      ? t("sinhalaSubs.searching")
      : status === "loading"
        ? t("sinhalaSubs.loading")
        : status === "ready"
          ? waitingForVideo
            ? t("sinhalaSubs.waitingVideo")
            : t("sinhalaSubs.showing", { count: cues.length })
          : message;

  return (
    <>
      <button
        ref={btnRef}
        className={`player-overlay-btn si-sub-btn${enabled ? " si-sub-btn--on" : ""}`}
        onClick={togglePanel}
        title={t("sinhalaSubs.buttonTitle")}
        aria-expanded={open}
        aria-haspopup="dialog"
      >
        <span lang="si" style={{ fontFamily: SINHALA_FONT_STACK }}>
          සිංහල
        </span>
        {enabled && <span className="si-sub-btn__dot" aria-hidden="true" />}
      </button>

      {open &&
        panelPos &&
        createPortal(
          <div
            ref={panelRef}
            className="si-sub-panel"
            role="dialog"
            aria-label={t("sinhalaSubs.title")}
            style={{
              top: panelPos.top,
              left: panelPos.left,
              maxHeight: panelPos.maxHeight,
              overflowY: "auto",
            }}
          >
            <div className="si-sub-panel__head">
              <div>
                <div className="si-sub-panel__title">{t("sinhalaSubs.title")}</div>
                <div className="si-sub-panel__status">{enabled ? statusText : t("sinhalaSubs.off")}</div>
              </div>
              <button
                className={`si-switch${enabled ? " si-switch--on" : ""}`}
                role="switch"
                aria-checked={enabled}
                onClick={toggleEnabled}
                title={enabled ? t("sinhalaSubs.turnOff") : t("sinhalaSubs.turnOn")}
              >
                <span className="si-switch__knob" />
              </button>
            </div>

            {enabled && (
              <>
                <div className="si-sub-group">
                  <div className="si-sub-label">{t("sinhalaSubs.subtitle")}</div>
                  {results.length > 0 && (
                    <select
                      className="si-sub-select"
                      value={selectedId && selectedId !== "local" ? selectedId : ""}
                      onChange={(e) =>
                        loadResult(results.find((r) => r.file_id === e.target.value))
                      }
                    >
                      {selectedId === "local" && <option value="">{sourceLabel}</option>}
                      {results.map((r) => (
                        <option key={r.file_id} value={r.file_id}>
                          {r.release || r.file_name}
                        </option>
                      ))}
                    </select>
                  )}
                  {selectedId === "local" && results.length === 0 && (
                    <div className="si-sub-file">{sourceLabel}</div>
                  )}
                  <button className="btn btn-secondary si-sub-load" onClick={pickFile}>
                    {t("sinhalaSubs.loadFile")}
                  </button>
                  <div className="si-sub-hint">{t("sinhalaSubs.loadHint")}</div>
                </div>

                <div className="si-sub-group">
                  <div className="si-sub-label">
                    {t("sinhalaSubs.timing")}
                    <span className="si-sub-value">
                      {offset > 0 ? "+" : ""}
                      {offset.toFixed(1)}s
                    </span>
                  </div>
                  <div className="si-sub-row">
                    {[-0.5, -0.1, 0.1, 0.5].map((d) => (
                      <button
                        key={d}
                        className="si-chip"
                        onClick={() => setOffset((o) => Math.round((o + d) * 10) / 10)}
                      >
                        {d > 0 ? "+" : "−"}
                        {Math.abs(d)}s
                      </button>
                    ))}
                    <button className="si-chip si-chip--ghost" onClick={() => setOffset(0)}>
                      {t("sinhalaSubs.reset")}
                    </button>
                  </div>
                  <div className="si-sub-hint">{t("sinhalaSubs.timingHint")}</div>
                </div>

                <div className="si-sub-group">
                  <div className="si-sub-label">
                    {t("sinhalaSubs.size")}
                    <span className="si-sub-value">{style.size}</span>
                  </div>
                  <input
                    type="range"
                    min="16"
                    max="56"
                    value={style.size}
                    onChange={(e) => updateStyle({ size: Number(e.target.value) })}
                  />

                  <div className="si-sub-label">{t("sinhalaSubs.color")}</div>
                  <div className="si-sub-row">
                    {TEXT_COLORS.map((c) => (
                      <button
                        key={c.id}
                        className={`si-swatch${style.color === c.value ? " si-swatch--on" : ""}`}
                        style={{ background: c.value }}
                        onClick={() => updateStyle({ color: c.value })}
                        title={t(`sinhalaSubs.colors.${c.id}`)}
                        aria-label={t(`sinhalaSubs.colors.${c.id}`)}
                      />
                    ))}
                    <label className="si-check">
                      <input
                        type="checkbox"
                        checked={style.outline}
                        onChange={(e) => updateStyle({ outline: e.target.checked })}
                      />
                      {t("sinhalaSubs.outline")}
                    </label>
                  </div>

                  <div className="si-sub-label">
                    {t("sinhalaSubs.background")}
                    <span className="si-sub-value">{Math.round(style.bgOpacity * 100)}%</span>
                  </div>
                  <input
                    type="range"
                    min="0"
                    max="100"
                    value={Math.round(style.bgOpacity * 100)}
                    onChange={(e) => updateStyle({ bgOpacity: Number(e.target.value) / 100 })}
                  />

                  <div className="si-sub-label">
                    {t("sinhalaSubs.position")}
                    <span className="si-sub-value">{style.position}%</span>
                  </div>
                  <input
                    type="range"
                    min="0"
                    max="40"
                    value={style.position}
                    onChange={(e) => updateStyle({ position: Number(e.target.value) })}
                  />
                  <button
                    className="si-chip si-chip--ghost"
                    onClick={() => {
                      setStyle({ ...DEFAULT_SUB_STYLE });
                      saveSubStyle({ ...DEFAULT_SUB_STYLE });
                    }}
                  >
                    {t("sinhalaSubs.resetStyle")}
                  </button>
                </div>
              </>
            )}
          </div>,
          document.body,
        )}

      {overlay}
    </>
  );
}
