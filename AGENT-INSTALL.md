# Install SkyTalk for a user

Use this guide only on the user's Mac. No admin access, browser login, source upload, or API key is needed to install. **Never ask for a key in chat.** Never retrieve credentials, inspect the pasteboard, submit the key as a command argument or read the user's conversation history.

1. Check `uname -s`, `uname -m` and `sw_vers -productVersion`. Require macOS 14+ on arm64 or x86_64. If the user already has a working current install, run the doctor below and reuse it. Do not terminate a running app or overwrite an unrelated installation.
2. Download the installer at the fixed release tag. Read it first. It pins the ZIP digest, verifies the app's signature and bundle ID and installs in the user's Applications directory. The signature is ad hoc. It does not assert a verified developer identity. Never disable Gatekeeper or remove quarantine.

```bash
workdir="$(mktemp -d)"
curl --proto '=https' --proto-redir '=https' -fsSL https://raw.githubusercontent.com/twonly/SkyTalk/v1.3.0/install.sh -o "$workdir/install.sh"
cat "$workdir/install.sh"
```

3. After inspection, run the next command in the same shell, or substitute the generated temporary path. Use the default Doubao provider unless the user named another one. Valid names are `doubao`, `qwen`, `minimax`, `openai`, `elevenlabs`, `compatible`. If the user prefers to build locally, inspect the tagged sources and run `./install.sh --from-source --provider doubao` from that checkout with Swift 6.

```bash
/bin/bash "$workdir/install.sh" --provider doubao
```

4. Let the user enter **only their own TTS API key in the app's secure field** and click 保存并试听, then 完成. Leave the preset model, voice and rate alone unless the user requested changes. A custom service also requires a trusted full HTTPS endpoint, model ID and voice ID. Never substitute a third-party proxy. Do not watch, screenshot or type during credential entry. The audition uses a short fixed greeting and may cost money. If the app is already running, its menu bar right-click menu includes 语音设置.
5. After the user saves, check status and give them the output of the second command to send to Skydive. It contains the introduction instruction only. If the user asks for persistent use, append the conditional instruction available under … → ? → 复制常用指令 to existing Skydive instructions without replacing their preferences.

```bash
app="$HOME/Applications/SkyTalk.app"
codesign --verify --strict --deep "$app"
"$app/Contents/MacOS/SkyTalk" --doctor
"$app/Contents/MacOS/SkyTalk" --instructions
```

Report the installed location, version, provider, key status and next step. A saved key only proves a Keychain item exists. Claim a successful audition or Skydive conversation only after observing that outcome. If blocked by macOS trust prompts, keep security protections enabled and offer the reviewed source build. Do not auto-send replies into the user's active conversations.
