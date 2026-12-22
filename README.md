<p align="center">
  <img src="public/logo.png" alt="MovieMax" width="120" />
</p>

<h1 align="center">MovieMax</h1>

<p align="center">
  Stream and download movies, TV series and anime on Mac and Windows.<br/>
  Free, with built-in ad &amp; tracker blocking and <b>Sinhala subtitles</b>.
</p>

<p align="center">
  <a href="https://github.com/EesaraMegasooriya/MovieMax/releases/latest"><b>⬇ Download the latest version</b></a>
</p>

---

## Features

- **Movies, TV series and anime** with a clean blue-and-black interface
- **Sinhala subtitles (සිංහල)**: one button finds Sinhala subtitles online, or load your own `.srt` / `.vtt` / `.ass` file (e.g. from Baiscope or Cineru)
  - Change text size, colour, background, position and timing
  - Works while streaming and with downloaded videos
- **English subtitles** on by default
- **Downloads**: save movies and episodes to watch offline
- **Built-in ad and tracker blocking**
- **Library and history**: continue watching where you left off

## Download

| Your computer | Download |
|---|---|
| Mac with Apple Silicon (M1, M2, M3, M4, M5) | [**MovieMax-arm64.dmg**](https://github.com/EesaraMegasooriya/MovieMax/releases/latest/download/MovieMax-arm64.dmg) |
| Mac with Intel processor | [**MovieMax-64bit-Intel.dmg**](https://github.com/EesaraMegasooriya/MovieMax/releases/latest/download/MovieMax-64bit-Intel.dmg) |
| Windows 10 / 11 (64-bit) | [**MovieMax-Setup.exe**](https://github.com/EesaraMegasooriya/MovieMax/releases/latest/download/MovieMax-Setup.exe) |

Not sure which Mac you have? Open the Apple menu → **About This Mac**: "Chip: Apple M…" means Apple Silicon, "Processor: … Intel …" means Intel.

These links always download the newest version. All versions are on the [releases page](https://github.com/EesaraMegasooriya/MovieMax/releases).

### Install with one command (no warning)

Paste one line and the installer downloads the latest MovieMax from this page, checks it against GitHub's checksum, installs it and opens it. Because the terminal does the download, Windows and macOS don't show the "dangerous app" warning.

**Windows:** open **PowerShell** (Start menu → type "PowerShell") and paste:

```powershell
irm https://raw.githubusercontent.com/EesaraMegasooriya/MovieMax/main/install.ps1 | iex
```

It installs for your Windows account only, so no admin rights are needed.

**Mac:** open **Terminal** (Spotlight → type "Terminal") and paste:

```sh
curl -fsSL https://raw.githubusercontent.com/EesaraMegasooriya/MovieMax/main/install.sh | sh
```

It picks the right version for Apple Silicon or Intel and installs into Applications.

You can read both scripts before running them: [install.ps1](install.ps1) and [install.sh](install.sh).

## Installing: "unknown app" / "dangerous app" warning

> [!NOTE]
> **MovieMax is safe and contains no viruses or malware.** All of its source code is public in this repository, so anyone can check it.
>
> MovieMax is a **free** app. Windows and macOS show a warning for any app that isn't signed with a paid developer certificate. The warning means the publisher is unknown to Microsoft or Apple, **not** that a virus was found.

### Windows

1. Run `MovieMax-Setup.exe`.
2. If you see **"Windows protected your PC"**, click **More info**, then **Run anyway**.
3. If your browser says the file "isn't commonly downloaded", choose **Keep** (in Edge: **⋯ → Keep → Show more → Keep anyway**).
4. Follow the installer. MovieMax will be on your desktop and in the Start menu.

### macOS

1. Open the `.dmg` and drag **MovieMax** into **Applications**.
2. Open MovieMax from Applications. If macOS says it **can't be opened** or **Apple could not verify** it:
   - Open **System Settings → Privacy & Security**, scroll down and click **Open Anyway**, then **Open**.
   - Or: right-click (Control-click) MovieMax in Applications → **Open** → **Open**.
3. You only need to do this the first time.

## Updates

In the app, open **Settings → Check for updates**. When a new version is out, click **Install Update**:

- **Mac:** MovieMax downloads the update, replaces itself and reopens, all by itself.
- **Windows:** MovieMax downloads the new installer, closes and starts it. Click through the installer and MovieMax opens again.

You can also turn on **Check for updates on startup** in Settings.

## Building from source

Requires Node.js 20 or newer.

1. Install dependencies:
   ```bash
   npm install
   ```
2. Copy `.env.example` to `.env` and add your keys:
   - `VITE_TMDB_TOKEN`: TMDB API read access token ([how to get one](tmdb-tutorial.md))
   - `VITE_SUBDL_API_KEY`: [SubDL](https://subdl.com) API key, for online subtitle search
3. Run the app:
   ```bash
   npm start
   ```
4. Build the installers (output goes to `dist/`):
   ```bash
   npm run dist:mac   # Apple Silicon and Intel .dmg
   npm run dist:win   # Windows x64 installer
   ```

## Original source and license

MovieMax is a **modified copy** of [**Streambert**](https://github.com/truelockmc/streambert), created by **truelockmc**.

- **Original project:** https://github.com/truelockmc/streambert
- **Original license:** GNU General Public License v3.0 ([GPL-3.0](LICENSE))
- **MovieMax license:** also GPL-3.0, as that license requires. The full source code is in this repository, and any fork must stay open source under the same license.

All credit for the original app, its streaming, download and ad-blocking features goes to the Streambert authors. MovieMax is not affiliated with or endorsed by them.

### What was changed in MovieMax

Modified by Eesara Megasooriya (EM), 2026:

- Renamed to MovieMax, with a new logo, splash screen and blue-and-black redesign
- Added Sinhala subtitles (online search and local files, with style and timing settings)
- English subtitles on by default; VidSrc as the default source
- Built for Mac (Apple Silicon and Intel) and Windows only, with new installers
- Updates come from this repository instead of the original project

## Responsibility

MovieMax is a modified copy of open-source software. It is provided **"as is", without any warranty**, as stated in sections 15 and 16 of the GPL-3.0 license.

- The MovieMax developer (Eesara Megasooriya) **is not responsible for any legal matters** arising from the use of this app.
- MovieMax does not host, upload or own any movies, series or other content. Everything you watch comes from **third-party websites** (such as VidSrc, Vidrift and other sources shown in the app), which are not run by, or connected to, MovieMax.
- Each user is responsible for how they use the app and for following the laws of their country.

## Privacy

MovieMax does not collect any data and has no server of its own. The streaming sources, TMDB, SubDL and GitHub (for update checks) may still collect data, as any website can. The built-in ad and tracker blocking reduces this but can't stop all of it.

## Legal disclaimer

**This application is for educational and personal use only.**

- MovieMax does not host, store or distribute any copyrighted content.
- All content comes from third-party providers and websites.
- Users are responsible for making sure they have the right to access any content, and must follow the laws where they live.
- The developer does not endorse or encourage copyright infringement, and encourages supporting creators through legal means.
- The app is provided "as is", without warranty of any kind.
