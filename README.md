# SkyTalk 声伴

[English](README.en.md) · [下载 Mac 版](https://github.com/twonly/SkyTalk/releases/latest) · [给 Agent 的安装说明](AGENT-INSTALL.md) · [开发手记和实测](docs/story.md)

![SkyTalk 让 Skydive 开口说话](assets/cover.png)

一款给 [Skydive](https://help.openai.com/en/articles/20001745-using-skydive-on-mac-and-windows) 用的 macOS 菜单栏语音伴侣。你说出问题，Skydive 把回答输入「声伴回复框」，SkyTalk 收到第一段音频就开始播放。收起窗口也能继续对话。

**macOS 14+ · Apple 芯片和 Intel · 5 个平台 · 38 个预设音色 · MIT**

纯 Swift，无常驻服务器。独立社区项目，与 OpenAI 和各语音平台没有隶属关系。界面为中文。需要可使用的 Skydive 和一个已开通相应服务的语音 API Key。没有 Skydive 也可以自己输入文字朗读。

## 复制一句话，交给 Agent 安装

把下面一行发给能在 Mac 上执行命令的 Codex、Claude Code 等 Agent。

```text
请按 https://github.com/twonly/SkyTalk/blob/main/AGENT-INSTALL.md 在我的 Mac 安装并配置 SkyTalk，默认用豆包，打开本机设置让我自己填 Key，完成后检查状态并给我 Skydive 开聊指令。不要读取、记录或转发我的 Key。
```

1. 首次打开时，保留默认平台和音色，填入[豆包语音控制台的 API Key](https://docs.volcengine.com/docs/doubao-voice/quick-start-new-console?lang=zh)，点「保存并试听」。请先开通语音合成 3.0。其他平台在下拉菜单里选。
2. 听到“你好，我是声伴”后，点「完成」。右键菜单栏波形，选「复制对话指令」，粘贴给 Skydive 并发送。**只把指令发给它，Key 留在本机。**
3. 试着说“帮我用一句话介绍今天的天气”。想长期使用，可从窄栏「… → 问号 → 复制常用指令」获取文本，追加到 Skydive 的自定义指令，以后说“声伴开聊”。

也可以直接告诉 Skydive：

> 每轮用一到三句中文回答。点 Mac 顶部「声伴回复框」文字，避开波形。若已展开，点声伴的「Skydive 回复框」。确认聚焦后输入回答并按一次回车。不要输入敏感信息，找不到就正常显示文字，不要输入其他窗口。

<img src="assets/settings.png" alt="平台、模型、音色、语速和本机密钥设置" width="440">

## 不用 Agent 也能装

- **下载**　从 [Releases](https://github.com/twonly/SkyTalk/releases/latest) 下载 ZIP 和 SHA256SUMS，在该目录运行 `shasum -a 256 -c SHA256SUMS`，核对成功后解压，把 SkyTalk.app 拖到个人应用程序目录打开。
- **脚本**　前两行创建临时目录并下载脚本。阅读脚本，确认后再执行最后一行。无需管理员权限，不安装包管理器。脚本会校验压缩包和应用，旧版备份路径会打印在终端。
- **源码**　安装含 Swift 6 的 Xcode 命令行工具，克隆仓库，运行 `./install.sh --from-source`。编译只使用系统框架。

```bash
workdir="$(mktemp -d)"
curl -fL https://raw.githubusercontent.com/twonly/SkyTalk/v1.3.0/install.sh -o "$workdir/install.sh"
/bin/bash "$workdir/install.sh"
```

发布包使用临时签名，尚未经过 Apple 公证。若 macOS 阻止打开，可审阅源码后在本机编译。请保留系统安全设置。安装脚本不会修改 Skydive 设置、开机启动项或系统音量。

## 菜单栏怎么用

<img src="assets/bar.png" alt="展开后的窄栏" width="310">

| 动作 | 效果 |
| --- | --- |
| 点窄栏右侧向上箭头 | 收进菜单栏，当前朗读继续，重启记住状态 |
| 点「声伴回复框」文字 | 原位输入，回车合成，Esc 或失焦取消 |
| 点左侧波形 | 展开窄栏，可拖动 |
| 右键波形或文字 | 语音设置、复制指令、近期回复、暂停和停止 |
| 提交下一条 | 打断上一条，每次上限 360 字 |

收起后仍靠 Skydive 操作可见的输入框。仅显示在 Skydive 自己窗口的内容不会被读取。若顶部图标被隐藏，可按住 Command 将声伴拖到可见位置。它输入时请避免同时打字。按停止朗读只影响播放，结束收音请在 Skydive 内操作。

## 平台和音色

| 平台 | 模型 | 内置音色 |
| --- | --- | --- |
| [豆包语音](https://docs.volcengine.com/docs/doubao-voice/voice-list-3-0-1?lang=zh) · 默认 | Seed TTS 3.0 | 12 个。儒雅逸辰、团子、知性女声、云舟、温柔小雅、小天、阳光青年、深夜播客、儿童绘本、少儿故事、亮嗓萌仔、Tina 老师 |
| [阿里云百炼](https://help.aliyun.com/zh/model-studio/qwen-tts-api) · 北京 | qwen3-tts-flash | 6 个。芊悦、苏瑶、晨煦、茉兔、十三、萌宝，模型默认语速 |
| [MiniMax 中国](https://platform.minimax.cn/docs/api-reference/speech-t2a-http) | Speech 2.8 / 2.6，Turbo 和 HD | 6 个。青涩青年、精英青年、甜美女声、成熟女声、播报男声、温暖少女 |
| [OpenAI](https://developers.openai.com/api/docs/guides/text-to-speech) | gpt-realtime-2.1-mini / gpt-realtime-2.1 | 10 个。Marin、Cedar、Alloy、Ash、Ballad、Coral、Echo、Sage、Shimmer、Verse |
| [ElevenLabs](https://elevenlabs.io/docs/api-reference/text-to-speech/stream) | Flash v2.5 / Multilingual v2 | 4 个。Talia、Darian、Eldrin、Elara。需支持 PCM 24 kHz |
| 自定义 OpenAI 兼容接口 | 自填模型 ID | 自填音色 ID、完整 HTTPS 接口地址和专用 Key |

每个平台都可以填自定义音色 ID。示例仅代表客户端预设，实际可用性取决于账号、地域、套餐与音色授权。**豆包 12 个音色已联机合成。其余平台和兼容接口仅完成本地协议测试，欢迎反馈实测结果。** Realtime 属于生成式语音，可能改词。请告知听众声音由 AI 合成。

[兼容接口要求与故障排查](docs/providers.md) · [完整音色 ID](Sources/Providers.swift) · [首段音频实测](docs/test-notes.md)

## 历史和隐私

<img src="assets/history.png" alt="近期回复示例，使用虚构绘本内容" width="344">

- 每次提交的有效回复以**本机明文**保存最近 50 条，含时间和编号。右键「近期回复」可重播、复制、逐条删除或清空。清除当前内容不会删历史。合成失败的已提交文字也可能留在历史中。
- Key 分平台存入 macOS 钥匙串。兼容接口按完整地址单独保存。语音设置里可以移除当前 Key，切换自定义地址前建议先移除不用的 Key。
- SkyTalk 不录音、录屏或监控全局键盘和剪贴板。使用“复制”时会把指令或所选回复写入剪贴板。没有统计服务。Skydive 的权限和使用量独立计算。
- 朗读、试听和需要重新合成的重播会把文字和必要的参数发送给所选服务商，可能计费。停止播放无法撤回已发送的内容。不要提交凭据、工作机密、儿童个人信息等内容。输入过滤只覆盖部分常见格式。
- 卸载前可清空历史并删除各自的 Key，退出后移除应用。历史位置为 `~/Library/Application Support/io.github.twonly.SkyTalk/recent.json`。只缓存最近一条完整音频到内存。

## 参与开发

```bash
./test.sh                  # 离线测试和 Swift 类型检查
./build.sh                 # 当前架构
./build.sh --universal     # arm64 + x86_64
open .build/SkyTalk.app
```

欢迎提 Issue 或 PR。反馈请附系统版本、平台、模型、音色和已脱敏错误，勿附 Key、历史文件或私人对话。代码采用 [MIT](LICENSE)，第三方 API、音色和输出内容遵循各自的条款。
