# 上游同步变更说明（2026-12-14）

## 概览

- 合并提交：`2cf0eaf Merge remote-tracking branch 'upstream/master'`
- 上游范围：`f969285..42132ff`，共 10 个提交（含 2 个 PR 合并提交）
- 冲突：1 处（二进制图标，已按「取上游」解决）
- 自动合并：8 处（无冲突标记残留）
- 验证：`flutter analyze` 0 error；`flutter test` 305 项全过（较上次 282 增加 23 项）

## 本次上游引入的功能（非合并提交，去重后 7 个）

| 提交 | 内容 |
| --- | --- |
| `3a914fd` | fix(netease): 通过 wyy `/song/url` 解析播放/下载 URL（#150 第一层） |
| `7b67095` | feat(search): 网易云结果开放操作菜单（下载/下一首播放/详细信息） |
| `247dd13` | feat(search): 网易云歌曲 VIP 角标（fee 解析） |
| `734ad64` | fix(netease): 切音质复用解析链、可信 URL 校验、失败分类与跨源文件名 |
| `987dade` | fix(netease): 强制校验歌曲 ID，下载/缓存路径加入稳定标识与音质 |
| `488c44d` | fix(windows): 把默认 Flutter 图标换成项目 logo |
| `42132ff` | fix(netease): 歌曲复制时保留 VIP 标记 |

（另有 2 个 PR 合并提交 `f6353e3` #199、`c9594af` #192，为上述提交的并入节点。）

## 冲突处理（1 处）

### 图标 `windows/runner/resources/app_icon.ico`

- **本 fork**：128 字节（Flutter 默认占位图标，`1c1c360`「品牌更名」时未真正替换图标文件）
- **上游**：203609 字节（`488c44d` 把默认图标换成项目 logo，实质修复）
- **合并结果**：取上游（`--theirs`）。理由：上游是真实图标修复，本地 128 字节占位图标无保留价值。

## 自动合并（8 处，已核对无冲突标记）

- `.github/workflows/windows-build.yml`
- `lib/controllers/download_controller.dart`
- `lib/controllers/player_controller.dart`（播放闸门逻辑与本 fork 改动无交集，正常合入）
- `lib/core/api_client.dart`
- `lib/models/music_models.dart`（VIP 角标 `fee`/`vipinfo` 字段已合入）
- `lib/services/download_service.dart`
- `lib/services/music_api.dart`
- `test/audio_interruption_test.dart`

## 关键澄清：third_party/flutter_lyric 并未被删除

- 差异统计中 `third_party/flutter_lyric` 的 −13661 行是「本 fork 有、上游无」的单边差异噪音，**合并不会删本地文件**。
- 上游 `pubspec.yaml` 仍为 `flutter_lyric: ^3.0.7`，同样引用 `lyric_converter.dart` 等。
- 本 fork 额外通过 `dependency_overrides` 用 path 指向 `third_party/flutter_lyric`（vendored 副本，修浮窗视频掉帧），此差异保留。

## 待办

- 下次发版版本号需 +1 到 `2026.12.02+20292`，资产名用 `jiujiu-music-v2026.12.02-20292.apk`。
- Windows 图标已随上游换为项目 logo（203KB），若本 fork 另有专属图标需另行确认。
