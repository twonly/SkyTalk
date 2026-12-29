# SkyTalk

[中文](README.md) · [Download for macOS](https://github.com/twonly/SkyTalk/releases/latest) · [Agent setup](AGENT-INSTALL.md)

SkyTalk is an independent, open-source menu bar companion that reads [Skydive](https://help.openai.com/en/articles/20001745-using-skydive-on-mac-and-windows) replies aloud. Skydive handles the conversation and enters its answer in a small field. SkyTalk sends the text to your chosen speech provider and plays the audio as it arrives. The interface and starter instructions are in Chinese.

<img src="assets/bar.png" width="310" alt="The compact SkyTalk bar">

## Quick start

Use macOS 14 or later on Apple silicon or Intel. Bring a TTS API key with access to the selected model. Paste the following into a local coding agent.

```text
Install SkyTalk on my Mac using https://github.com/twonly/SkyTalk/blob/main/AGENT-INSTALL.md and the Doubao default. Let me enter my API key privately in the app, check the installation and give me the Skydive instructions. Never read or log my key.
```

Or download the release ZIP and checksum, verify with `shasum -a 256 -c SHA256SUMS`, extract and move the app to ~/Applications. The universal binary is ad hoc signed and has no Apple notarization. For a source build use Swift 6 and `./install.sh --from-source`. Keep macOS protections enabled.

On first launch choose a provider, paste your key in the secure field and press 保存并试听 to play a short sample. Click 完成 to finish. Tell Skydive:

> For each reply, click the words 声伴回复框 in the Mac menu bar, avoiding the waveform. If the bar is expanded, click Skydive 回复框 instead. Confirm focus there, type a short answer, and press Return once. Skip private information. If the field is unavailable, show the answer normally and never type into another app.

The app will only speak text submitted to its own field. It has no access to other Skydive messages. Avoid typing at the same time as Skydive. Expand with the waveform, collapse with the chevron, right-click for settings and history. Replies are limited to 360 characters.

## Providers

Five providers with 38 voice presets and custom voice IDs. Doubao Seed TTS 3.0 is the default. Also supported are Qwen3-TTS-Flash (Beijing), MiniMax China Speech 2.8 and 2.6, OpenAI Realtime 2.1 and 2.1 mini, ElevenLabs Flash v2.5 and Multilingual v2, and custom HTTPS OpenAI-compatible speech endpoints returning 24 kHz mono signed 16-bit little-endian PCM. Generative audio can change words. Disclose that listeners are hearing AI-generated speech.

All 12 Doubao presets have been tested live. Other adapters have offline fixture coverage only. Access depends on your region, plan and voice rights. See [provider details](docs/providers.md).

## Privacy and development

Your Mac Keychain holds one key per service or custom endpoint. Submitted text goes directly to the selected provider and may incur fees, including auditions and replays. The last 50 valid submissions are stored in plaintext under `~/Library/Application Support/io.github.twonly.SkyTalk/recent.json`. Delete records from 近期回复. Clear keys under 语音设置 before uninstalling. No telemetry, local server, microphone, screen or clipboard monitoring.

Run `./test.sh` for offline checks and `./build.sh --universal` for a dual-architecture build. [MIT](LICENSE). Independent project, unaffiliated with the listed providers.
