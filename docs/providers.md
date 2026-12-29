# 语音服务与兼容接口

在菜单栏右键「语音设置」。内置服务填对应平台的 Key 就能使用默认模型和音色。切换平台后会记住上次保存的模型和音色。每次「保存并试听」都可能产生接口费用。

| 服务 | 协议 | 使用提示 |
| --- | --- | --- |
| [豆包语音 3.0](https://docs.volcengine.com/docs/doubao-voice/seed-tts-3-0-http-streaming?lang=zh) | X-Api-Key，HTTP JSONL | 需要豆包语音控制台的 API Key。请核对 [3.0 音色 ID](https://docs.volcengine.com/docs/doubao-voice/voice-list-3-0-1?lang=zh)。老版 AppID 和 Access Token 不能直接替代。 |
| [千问](https://help.aliyun.com/zh/model-studio/qwen-tts-api) | Bearer，SSE，Base64 | 使用阿里云百炼北京地域默认地址，中文合成，固定语速。[音色](https://help.aliyun.com/zh/model-studio/qwen-tts-voice-list)需匹配 HTTP 版。 |
| [MiniMax](https://platform.minimax.cn/docs/api-reference/speech-t2a-http) | Bearer，SSE，十六进制 | 中国站 T2A v2。请求不含末帧聚合音频，避免重复朗读。[音色列表](https://platform.minimax.cn/docs/guides/speech-voice-management) |
| [OpenAI](https://developers.openai.com/api/docs/guides/text-to-speech) | Bearer，Realtime WebSocket | 每个回复建立独立连接，只发送文本，不开麦。使用 Realtime API 的音频输出，可能无法逐字复述。 |
| [ElevenLabs](https://elevenlabs.io/docs/api-reference/text-to-speech/stream) | xi-api-key，二进制 PCM | 请求 pcm_24000，语速上限 1.2 倍。预设使用 [Infinity 音色](https://elevenlabs.io/docs/help-center/product/voices/my-voices/what-are-default-voices)。 |

## 自定义兼容服务

<img width="440" alt="兼容接口的配置项" src="../assets/custom.png">

选择「OpenAI 兼容接口」。填写服务商的**完整语音合成 URL**，如 `https://example.org/v1/audio/speech`（仅示例），再填模型 ID、音色 ID 和这个服务专用的 Key。只支持 HTTPS，地址不能含账号、密码、查询参数或片段。请勿在地址里写 Key。官方 Key 不会自动带到此地址，也不会跟随 HTTP 重定向。

客户端向该地址发起 POST，鉴权格式为 `Authorization: Bearer <key>`，JSON 示例如下。

```json
{"model":"your-model","voice":"your-voice","input":"你好，声伴。","speed":1.0,"response_format":"pcm"}
```

响应需为 HTTP 200，无文件头的 24 kHz、单声道、16 位有符号小端 PCM。推荐 `Content-Type: audio/pcm` 或 `application/octet-stream`。不支持 MP3、WAV、返回下载地址或只返回 JSON 的兼容网关。服务端若缓冲整段再返回，就无法提前听到首段。

## 常见问题

- **只有文字**　先用「保存并试听」区分 TTS 和桌面操作问题。能听见试听时，检查 Skydive 是否能看到回复框、是否发送过对话指令、菜单栏是否被遮住。打开后的空输入框 10 秒会退出，有输入后闲置 30 秒会退出。
- **鉴权或合成失败**　核对 Key 所属平台、地域、模型和音色是否开通，再检查余额和并发限制。应用不显示服务端原始报错，以免泄露内容。
- **没有声音**　检查系统输出设备、音量和暂停状态。耳机切换可能会中断播放，切好设备后从历史重播。
- **听到重复提问**　可降低外放或使用耳机，告诉 Skydive 忽略扬声器读出的内容，用完及时在 Skydive 结束收音。
- **升级后提示钥匙串授权**　临时签名随构建而变化。核实应用来源，按需重新保存当前服务的 Key。卸载或切换自定义地址前可在设置中「移除 Key」。
