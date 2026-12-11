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

Go to the [latest release](https://github.com/EesaraMegasooriya/MovieMax/releases/latest) and download the file for your computer:

| Your computer | File |
|---|---|
| Mac with Apple Silicon (M1, M2, M3, M4, M5) | `MovieMax-x.x.x-arm64.dmg` |
| Windows 10 / 11 (64-bit) | `MovieMax-Setup-x.x.x.exe` |

## Installing: "unknown app" / "dangerous app" warning

> [!NOTE]
> **MovieMax is safe and contains no viruses or malware.** All of its source code is public in this repository, so anyone can check it.
>
> MovieMax is a **free** app. Windows and macOS show a warning for any app that isn't signed with a paid developer certificate. The warning means the publisher is unknown to Microsoft or Apple, **not** that a virus was found.

### Windows

1. Run `MovieMax-Setup-x.x.x.exe`.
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

In the app, open **Settings → Check for updates**. MovieMax checks this repository's releases and tells you when a new version is out.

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
   npm run dist:mac   # Apple Silicon .dmg
   npm run dist:win   # Windows x64 installer
   ```

## Credits

Designed and developed by **Eesara Megasooriya (EM)**.

MovieMax is based on [Streambert](https://github.com/truelockmc/streambert) by truelockmc.

## License

Licensed under the GNU General Public License v3.0 ([GPL-3.0](LICENSE)), the same as Streambert. Forks must stay open source.

## Privacy

MovieMax does not collect any data and has no server of its own. The streaming sources, TMDB, SubDL and GitHub (for update checks) may still collect data, as any website can. The built-in ad and tracker blocking reduces this but can't stop all of it.

## Legal disclaimer

**This application is for educational and personal use only.**

- MovieMax does not host, store or distribute any copyrighted content.
- All content comes from third-party providers and websites.
- Users are responsible for making sure they have the right to access any content, and must follow the laws where they live.
- The developer does not endorse or encourage copyright infringement, and encourages supporting creators through legal means.
- The app is provided "as is", without warranty of any kind.
