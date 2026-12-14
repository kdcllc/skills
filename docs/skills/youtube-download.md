# youtube-download

A Copilot CLI extension for downloading YouTube media with format control: video or audio (MP3/M4A/WAV), optional metadata and thumbnails, and English subtitles converted to Markdown or plain-text transcripts. Use it when you ask to download a YouTube video, rip audio, or get a transcript. Use the slash command for a desktop webview, or the `youtube_download` agent tool for scripted downloads.

## How it works

```mermaid
flowchart TD
    A["/youtube-download slash command"] --> W["Webview: pick URL and format"]
    B["Agent tool youtube_download: url, format, outputPath"] --> D["yt-dlp downloads with chosen format"]
    W --> D
    D --> M{"metadata true?"}
    M -- "yes" --> I["Title.info.json and Title.jpg"]
    M -- "no" --> T
    I --> T{"transcriptEnabled?"}
    T -- "yes" --> V["Download English subs: Title.en.vtt"]
    V --> X["Convert to Title.en.md or .txt"]
    T -- "no" --> O["output-directory"]
    X --> O
```

1. Install the skill, link or copy it into `~/.copilot/extensions/youtube-download/` or `.github/extensions/youtube-download/`, restart Copilot CLI or run `/clear`, and install yt-dlp.
2. Run `/youtube-download`, optionally with a video URL, to use the webview. Or call the `youtube_download` tool with `url`, `outputPath`, and an optional `format`.
3. Choose a format: `best`, `audio` (MP3), `mp4`, `mkv`, `360p`, `720p`, or `1080p` in the agent tool; the webview also offers `best-video`, `audio-m4a`, and `audio-wav`.
4. By default `metadata` is on, which saves JSON info, a thumbnail, and subtitles. Set `transcriptEnabled` to download and convert English subs, or `transcriptOnly` to skip the media.
5. Pick `transcriptOutput` (`md` or `txt`); `removeTimestamps` defaults to true.
6. Files land in the output directory as `Title.ext`, `Title.info.json`, `Title.jpg`, `Title.en.vtt`, and `Title.en.md` (or `.txt`).

<!-- include-readme: youtube-download -->
