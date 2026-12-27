# Changelog

All notable changes to the `youtube-download` skill. Format: [Keep a Changelog](https://keepachangelog.com/en/1.1.0/). Versions follow [semantic versioning](https://semver.org) and are released as the git tag `youtube-download/vX.Y.Z`.

## [Unreleased]

## [1.0.4] - 2026-12-27

### Security

- Subtitle cleanup now removes tags by scanning each line instead of with a chain of regular expressions, so code scanning no longer reports it as an incomplete sanitizer. Transcript text is unchanged.

## [1.0.3] - 2026-12-27

### Security

- Subtitle cleanup could leave a partial tag such as `ipt>` in a transcript when tags were nested. It now removes any `<` or `>` left after tags are stripped, including ones written literally in caption text.

## [1.0.2] - 2026-12-17

### Fixed

- The README now has usage walkthroughs: MP3 audio, transcript only, 720p video, each with the equivalent yt-dlp command.

## [1.0.1] - 2026-11-13

### Fixed

- Install steps were hard to find. The new `README.md` in the skill folder shows what the skill does, how to install it (skills.sh, GitHub CLI, Claude Code and Copilot CLI plugins, pinned releases), example prompts, and requirements. The skill's behavior is unchanged.

## [1.0.0] - 2026-10-15

### Added

- Initial version: a Copilot CLI extension that downloads YouTube video or audio with yt-dlp, saves metadata, and converts English subtitles to Markdown or text transcripts.
- `/youtube-download` slash command with a webview UI, the `youtube_download` agent tool, and the webview tools `youtube_dl_ui_show`, `youtube_dl_ui_eval`, and `youtube_dl_ui_close`.
- `scripts/setup.sh` and `scripts/setup.bat` for installing yt-dlp, and a `.env.example` template.
- `references/installation.md`, `references/troubleshooting.md`, and `references/development.md`, covering install into `~/.copilot/extensions/<name>/`, Windows yt-dlp auto-detection limits, agent-tool versus webview formats, and the full yt-dlp format map.
