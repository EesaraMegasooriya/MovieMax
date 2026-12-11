// ── Update downloader (runs in an Electron utility process) ───────────────────
// Started by player.js with utilityProcess.fork(). Downloading in the app's
// main process was very slow (the main process delivers network data in
// small, delayed batches), so the update file is fetched here instead,
// in a process of its own, at full speed.
//
// argv: <url> <destPath> <allowedHostsJson>
// Messages to the parent:
//   { type: "progress", downloaded, total }
//   { type: "done" }
//   { type: "error", message }

const https = require("https");
const fs = require("fs");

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
const fail = (message) => {
  if (finished) return;
  finished = true;
  send({ type: "error", message });
  // Give the message a moment to be delivered before exiting
  setTimeout(() => process.exit(1), 50);
};

function download(reqUrl, redirectDepth) {
  if (redirectDepth > 5) return fail("Too many redirects");
  let parsed;
  try {
    parsed = new URL(reqUrl);
  } catch {
    return fail("Invalid redirect URL");
  }
  if (parsed.protocol !== "https:" || !allowedHosts.includes(parsed.hostname)) {
    return fail(`Untrusted download host: ${parsed.hostname}`);
  }

  const req = https.get(
    reqUrl,
    {
      headers: {
        "User-Agent": "MovieMax-AutoUpdater",
        Accept: "application/octet-stream",
      },
    },
    (res) => {
      if (res.statusCode >= 300 && res.statusCode < 400 && res.headers.location) {
        res.resume();
        return download(new URL(res.headers.location, reqUrl).toString(), redirectDepth + 1);
      }
      if (res.statusCode !== 200) {
        res.resume();
        return fail(`HTTP ${res.statusCode}`);
      }

      const total = parseInt(res.headers["content-length"] || "0", 10);
      let downloaded = 0;
      let lastSent = 0;
      const file = fs.createWriteStream(destPath);
      file.on("error", (e) => fail(e.message));

      res.on("data", (chunk) => {
        downloaded += chunk.length;
        const now = Date.now();
        if (now - lastSent > 150) {
          lastSent = now;
          send({ type: "progress", downloaded, total });
        }
      });
      res.on("error", (e) => fail(e.message));
      res.on("end", () => {
        if (total > 0 && downloaded !== total) {
          file.destroy();
          return fail("Download incomplete, please try again");
        }
      });
      file.on("finish", () => {
        if (finished) return;
        finished = true;
        send({ type: "progress", downloaded, total });
        send({ type: "done" });
        setTimeout(() => process.exit(0), 50);
      });
      res.pipe(file);
    },
  );
  req.setTimeout(60000, () => req.destroy(new Error("Connection timed out")));
  req.on("error", (e) => fail(e.message));
}

download(url, 0);
