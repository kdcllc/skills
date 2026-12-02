# Page Assist (local chat in the browser)

[Page Assist](https://github.com/n4ze3m/page-assist) is a browser extension with a sidebar on any page, a ChatGPT-style web UI and "chat with this page", all talking to the local Ollama server. Install it from the [Chrome Web Store](https://chromewebstore.google.com/detail/page-assist/jfgfiigpkhlkbnfnbobbkinehhfdhndo), [Firefox Add-ons](https://addons.mozilla.org/firefox/addon/page-assist/) or [Edge Add-ons](https://microsoftedge.microsoft.com/addons/detail/page-assist-a-web-ui-fo/ogkogooadflifpmmidmhjedogicnhooa). The default sidebar shortcut is Ctrl+Shift+Y.

## Setup

1. Run the plan with chat covered (`--profile all` or `--profile chat`) and install it.
2. In Page Assist settings, keep the Ollama URL at `http://127.0.0.1:11434` (or `http://localhost:11434`).
3. Pick the plan's `chat` model as the default model, and the `reasoning` model for questions that need longer thinking.
4. In the RAG settings, choose the plan's `embed` model (`nomic-embed-text`) as the embedding model. Chat-with-page and document chat use it.
5. Leave Page Assist's automatic CORS fix on. It rewrites the request Origin so Ollama accepts it, which only works for `localhost`/`127.0.0.1` URLs.

## 403 errors

Ollama rejects requests from origins it does not know with a bare 403. Page Assist's CORS fix avoids that. If you turned the fix off (it conflicts with a few sites), or use Ollama on another host, allow extension origins instead:

```bash
bash scripts/configure-ollama.sh --page-assist
# sets OLLAMA_ORIGINS=chrome-extension://*,moz-extension://* in the skill's drop-in
```

`doctor.sh` step 6 tests this with a fake `chrome-extension://` origin. A 403 there is expected while the CORS fix is on.

## Tips

- Use the same model as your coding agent when the GPU is 12 GB or less, so switching between Page Assist and VS Code does not reload weights.
- Long pages and documents fill the context fast; the plan's 64k context is the practical minimum for chat-with-page on long articles.
- For a full ChatGPT-style app with agentic web search and MCP tools, Open WebUI (Docker) works against the same server and the same models.
