# youtube-download

[![skills.sh](https://skills.sh/b/kdcllc/skills)](https://skills.sh/kdcllc/skills/youtube-download)

A Copilot CLI extension that downloads YouTube video or audio (MP3, M4A, WAV), saves metadata and thumbnails, and converts English subtitles to Markdown or plain-text transcripts. Use it when you want to download a video, rip audio, or get a transcript.

## Install

```bash
npx skills add kdcllc/skills --skill youtube-download
```

That works for Claude Code, Cursor, GitHub Copilot, Codex, Windsurf, Gemini CLI and any other agent that reads skills. Add `-g` to install for your user instead of the current project, or `-a <agent>` to target one agent.

Other ways to install:

| Where | Command |
| --- | --- |
| GitHub CLI (`gh` 2.90+) | `gh skill install kdcllc/skills youtube-download` |
| Claude Code (whole pack) | `/plugin marketplace add kdcllc/skills` then `/plugin install kdcllc-skills@kdcllc` |
| Copilot CLI (whole pack) | `copilot plugin marketplace add kdcllc/skills` then `copilot plugin install kdcllc-skills@kdcllc` |
| Pin to a release | `npx skills add kdcllc/skills#youtube-download/vX.Y.Z --skill youtube-download` ([releases](https://github.com/kdcllc/skills/releases)) |

Copilot CLI extension setup: after `npx skills add`, link or copy the installed skill folder to `~/.copilot/extensions/youtube-download/` (user) or `.github/extensions/youtube-download/` (project). The folder name becomes the extension name, so keep it `youtube-download`. Example, adjusting the source path to where `npx skills` installed it:

```bash
ln -s "$(pwd)/.agents/skills/youtube-download" ~/.copilot/extensions/youtube-download
```

Then restart Copilot CLI or run `/clear`. The first load runs `npm install` in the skill folder automatically. Use `/extensions manage` and the logs under `~/.copilot/logs/extensions/` if the extension does not load.

Every install channel (Codex, Cursor marketplace) is described in the [repository README](https://github.com/kdcllc/skills#install).

## Use it

In Copilot CLI, open the desktop webview with the slash command:

```
/youtube-download
/youtube-download https://www.youtube.com/watch?v=VIDEO_ID
```

Or ask the agent to call the `youtube_download` tool. Its parameters are `url` and `outputPath` (both required), `format` (`best`, `audio`, `mp4`, `mkv`, `360p`, `720p`, `1080p`; default `best`), `metadata` (default true), `transcriptEnabled`, `transcriptOnly`, `transcriptOutput` (`md` or `txt`) and `removeTimestamps`.

Example prompts:

- "Download this video as MP3 into ~/Music: <url>"
- "Get the English transcript of this video as Markdown, no media: <url>"

Output goes to your chosen directory as `Title.ext`, `Title.info.json`, `Title.jpg`, `Title.en.vtt` and `Title.en.md` (or `.txt`). The webview also offers `audio-m4a`, `audio-wav` and `best-video`.

On Claude Code, Cursor and Codex the Node extension does not load. An agent can run `yt-dlp` directly with the format flags listed in the development reference.

Known limits: one active download at a time in the webview, playlists and live streams are not fully supported, transcripts cover English tracks only, and region-locked or private videos may fail.

### Download audio as MP3

**You say:** "Download this video as MP3 into ~/Music: <url>"

**What the agent does:**

1. Calls `youtube_download` with `url`, `outputPath` `~/Music` and `format` `audio`.
2. The extension runs yt-dlp with `-f ba -x --audio-format mp3`, and saves metadata because `metadata` defaults to true.

**What you get:** files in `~/Music` as in the output layout above: `Title.mp3`, `Title.info.json` and `Title.jpg`.

**Run it yourself:** on Claude Code, Cursor or Codex, run yt-dlp with the flags from `references/development.md`:

```bash
python3 -m yt_dlp --js-runtimes node:"$(command -v node)" \
  -o ~/Music/'%(title)s.%(ext)s' \
  -f ba -x --audio-format mp3 \
  --write-info-json --write-thumbnail --write-auto-subs \
  "https://www.youtube.com/watch?v=VIDEO_ID"
```

### Get a transcript only

**You say:** "Get the English transcript of this video as Markdown, no media: <url>"

**What the agent does:**

1. Calls `youtube_download` with `transcriptEnabled` true, `transcriptOnly` true and `transcriptOutput` `md`.
2. yt-dlp runs with `--skip-download` and no format flags, plus `--write-info-json --write-thumbnail --write-auto-subs` (because `metadata` defaults to true) and `--write-auto-subs --write-subs --sub-langs en.* --sub-format vtt`, then the extension converts the English subtitles to Markdown. Timestamps are stripped because `removeTimestamps` defaults to true.

**What you get:** `Title.en.vtt`, `Title.en.md` and, because `metadata` defaults to true, `Title.info.json` and `Title.jpg` in your output directory, but no video or audio file. Only English tracks are covered.

### Save a 720p video

**You say:** "Download this at 720p into ~/Videos: <url>"

**What the agent does:**

1. Calls `youtube_download` with `format` `720p` and `outputPath` `~/Videos`.
2. yt-dlp runs with `-f "bv[height<=720]+ba/b[height<=720]"`, which caps the video at 720p.

**What you get:** `Title.ext` plus the metadata files in `~/Videos`.

## Requirements

- GitHub Copilot CLI with extension support, and Node 20+.
- yt-dlp. On Linux and macOS install it as `bin/yt-dlp` in the skill folder (`bash scripts/setup.sh` does this), via `python3 -m yt_dlp`, or in a `.venv` in the skill folder. On Windows use `pip install yt-dlp` so `python3 -m yt_dlp` works; the extension does not detect a Windows binary or `.venv\Scripts`.

## More

- [SKILL.md](SKILL.md) — the instructions the agent follows
- [CHANGELOG.md](CHANGELOG.md) — release history
- [references/installation.md](references/installation.md) — yt-dlp setup per OS
- [references/troubleshooting.md](references/troubleshooting.md) — npm, webview and download problems
- [references/development.md](references/development.md) — code flow and format flags
