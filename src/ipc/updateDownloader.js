// ── Update downloader (runs in an Electron utility process) ───────────────────
// Started by player.js with utilityProcess.fork(), so the download runs in a
// process of its own instead of the app's main process.
//
// GitHub's download servers slow each connection down once it has carried
// a lot of data. So the file is fetched in small pieces, each over a fresh
// connection, several at once, the same way download managers do. Near the
// end, a free connection takes over half of what a slow one still has left.
// If the server does not support pieces (HTTP Range), it falls back to one
// connection.
//
// argv: <url> <destPath> <allowedHostsJson>
// Messages to the parent:
//   { type: "progress", downloaded, total }
//   { type: "done" }
//   { type: "error", message }

const https = require("https");
const fs = require("fs");

const CONNECTIONS = 8;
const PIECE_SIZE = 4 * 1024 * 1024;
// A piece with less than this left is not split further
const MIN_SPLIT = 128 * 1024;
// Attempts in a row that get no data at all before the download fails
const PIECE_RETRIES = 6;
// A connection that sends nothing for this long is dropped and retried
const IDLE_TIMEOUT_MS = 20000;
const MAX_REDIRECTS = 5;

const [url, destPath, hostsJson] = process.argv.slice(2);
let allowedHosts = [];
try {
  allowedHosts = JSON.parse(hostsJson || "[]");
} catch {}

const send = (msg) => {
  try {
    process.parentPort.postMessage(msg);
  } catch {}
};

let finished = false;
const activeRequests = new Set();
const fail = (message) => {
  if (finished) return;
  finished = true;
  for (const req of activeRequests) req.destroy();
  send({ type: "error", message });
  // Give the message a moment to be delivered before exiting
  setTimeout(() => process.exit(1), 50);
};

// Progress, sent at most every 150 ms
let total = 0;
let downloaded = 0;
let lastSent = 0;
const reportProgress = (force) => {
  const now = Date.now();
  if (force || now - lastSent > 150) {
    lastSent = now;
    send({ type: "progress", downloaded, total });
  }
};

const succeed = () => {
  if (finished) return;
  finished = true;
  reportProgress(true);
  send({ type: "done" });
  setTimeout(() => process.exit(0), 50);
};

// GET reqUrl, following redirects to trusted HTTPS hosts only.
// Calls onResponse(res) with the final response, or onError(err).
function request(reqUrl, headers, onResponse, onError, depth = 0) {
  if (finished) return;
  if (depth > MAX_REDIRECTS) return onError(new Error("Too many redirects"));
  let parsed;
  try {
    parsed = new URL(reqUrl);
  } catch {
    return onError(new Error("Invalid download URL"));
  }
  if (parsed.protocol !== "https:" || !allowedHosts.includes(parsed.hostname)) {
    // An untrusted host is never retried
    return fail(`Untrusted download host: ${parsed.hostname}`);
  }

  const req = https.get(
    reqUrl,
    {
      // A fresh connection for every request (no keep-alive reuse)
      agent: false,
      headers: {
        "User-Agent": "MovieMax-AutoUpdater",
        Accept: "application/octet-stream",
        ...headers,
      },
    },
    (res) => {
      activeRequests.delete(req);
      if (res.statusCode >= 300 && res.statusCode < 400 && res.headers.location) {
        res.resume();
        return request(
          new URL(res.headers.location, reqUrl).toString(),
          headers,
          onResponse,
          onError,
          depth + 1,
        );
      }
      onResponse(res, req);
    },
  );
  activeRequests.add(req);
  req.setTimeout(IDLE_TIMEOUT_MS, () => req.destroy(new Error("Connection timed out")));
  req.on("error", (e) => {
    activeRequests.delete(req);
    onError(e);
  });
  req.on("close", () => activeRequests.delete(req));
}

// ── One connection (fallback) ────────────────────────────────────────────────
function singleDownload(res) {
  total = parseInt(res.headers["content-length"] || "0", 10);
  const file = fs.createWriteStream(destPath);
  file.on("error", (e) => fail(e.message));
  res.on("data", (chunk) => {
    downloaded += chunk.length;
    reportProgress(false);
  });
  res.on("error", (e) => fail(e.message));
  res.on("end", () => {
    if (total > 0 && downloaded !== total) {
      file.destroy();
      fail("Download incomplete, please try again");
    }
  });
  file.on("finish", () => {
    if (total > 0 && downloaded !== total) return;
    succeed();
  });
  res.pipe(file);
}

// ── Several connections ──────────────────────────────────────────────────────
function parallelDownload() {
  let fd;
  try {
    fd = fs.openSync(destPath, "w");
    fs.ftruncateSync(fd, total);
  } catch (e) {
    return fail(e.message);
  }

  const pieces = [];
  for (let start = 0; start < total; start += PIECE_SIZE) {
    pieces.push({ end: Math.min(start + PIECE_SIZE, total) - 1, pos: start, tries: 0, active: false });
  }
  let next = 0;
  let done = 0;

  const finishAll = () => {
    try {
      fs.closeSync(fd);
      if (fs.statSync(destPath).size !== total) {
        return fail("Download incomplete, please try again");
      }
    } catch (e) {
      return fail(e.message);
    }
    succeed();
  };

  // Start the next piece; when none are left, split the slowest one
  const startNext = () => {
    if (next < pieces.length) return runPiece(pieces[next++]);
    let biggest = null;
    for (const p of pieces) {
      if (p.active && p.end - p.pos + 1 > MIN_SPLIT * 2 && (!biggest || p.end - p.pos > biggest.end - biggest.pos)) {
        biggest = p;
      }
    }
    if (!biggest) return;
    const mid = biggest.pos + Math.floor((biggest.end - biggest.pos) / 2);
    const rest = { end: biggest.end, pos: mid + 1, tries: 0, active: false };
    biggest.end = mid;
    pieces.push(rest);
    next = pieces.length;
    runPiece(rest);
  };

  const runPiece = (piece) => {
    if (finished) return;
    piece.active = true;
    // An attempt can end through both the request error and the response
    // close; only the first one counts.
    let settled = false;
    const complete = () => {
      if (finished || settled) return;
      settled = true;
      piece.active = false;
      done += 1;
      if (done === pieces.length) return finishAll();
      startNext();
    };
    const retry = (message) => {
      if (finished || settled) return;
      if (piece.pos > piece.end) return complete();
      settled = true;
      piece.active = false;
      piece.tries += 1;
      if (piece.tries > PIECE_RETRIES) return fail(message || "Download failed, please try again");
      setTimeout(() => runPiece(piece), 500 * piece.tries);
    };

    // Each piece starts again from the original link, so an expired
    // signed download link never breaks a retry.
    request(
      url,
      { Range: `bytes=${piece.pos}-${piece.end}` },
      (res, req) => {
        if (res.statusCode !== 206) {
          res.resume();
          return retry(`HTTP ${res.statusCode}`);
        }
        res.on("data", (chunk) => {
          if (finished) return;
          const room = piece.end + 1 - piece.pos;
          const len = Math.min(chunk.length, room);
          if (len <= 0) return;
          try {
            fs.writeSync(fd, chunk, 0, len, piece.pos);
          } catch (e) {
            return fail(e.message);
          }
          piece.pos += len;
          piece.tries = 0;
          downloaded += len;
          reportProgress(false);
          // The piece may have been shortened by a split: stop once it is complete
          if (piece.pos > piece.end) req.destroy();
        });
        res.on("error", () => {});
        res.on("close", () => {
          if (finished || settled) return;
          if (piece.pos > piece.end) {
            complete();
          } else {
            // Connection dropped: fetch only the rest of this piece
            retry("Download interrupted, please try again");
          }
        });
      },
      (err) => retry(err && err.message),
    );
  };

  for (let i = 0; i < CONNECTIONS && next < pieces.length; i++) startNext();
}

// ── Start: ask for the first byte to learn the size and Range support ────────
request(
  url,
  { Range: "bytes=0-0" },
  (res) => {
    const match = /\/(\d+)\s*$/.exec(res.headers["content-range"] || "");
    if (res.statusCode === 206 && match && parseInt(match[1], 10) > 0) {
      res.resume();
      total = parseInt(match[1], 10);
      reportProgress(true);
      return parallelDownload();
    }
    if (res.statusCode === 200) return singleDownload(res);
    res.resume();
    fail(`HTTP ${res.statusCode}`);
  },
  (err) => fail(err.message),
);
