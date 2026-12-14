# mp3-normalize

A Copilot CLI extension that batch-normalizes MP3 files with mp3gain, losslessly and with no re-encoding. Use it when you want consistent volume across MP3 files, batch gain adjustment, album or track normalization, or mp3gain-based loudness fixes. Files are copied into a `normalized/` subfolder and the originals are never modified.

## How it works

```mermaid
flowchart TD
    A["/mp3-normalize slash command with optional folder"] --> S["sourceDir: top-level .mp3 files"]
    B["Agent tool normalize_mp3: sourceDir, mode, targetDb"] --> S
    S --> C["Copy files into sourceDir/normalized/"]
    C --> M{"mode"}
    M -- "track" --> T["Each file normalized independently to target dB"]
    M -- "album" --> L["All files normalized together, relative loudness kept"]
    T --> O["Gain applied in MP3 headers via mp3gain"]
    L --> O
    O --> R["Normalized copies with same filenames"]
```

1. Install the skill, link or copy it into `~/.copilot/extensions/mp3-normalize/` or `.github/extensions/mp3-normalize/`, restart Copilot CLI or run `/clear`, and install `mp3gain` on your `PATH`.
2. Run `/mp3-normalize`, optionally with a folder path, or call the `normalize_mp3` tool with `sourceDir`.
3. Choose `mode`: `track` (default) normalizes each file independently; `album` normalizes all files together and preserves relative loudness.
4. Optionally set `targetDb` (default 89, the mp3gain default). The webview enforces 70-105; the agent tool does not.
5. Normalized copies appear in `<sourceDir>/normalized/` with the same filenames. Only `.mp3` files in the top level of `sourceDir` are processed.

<!-- include-readme: mp3-normalize -->
