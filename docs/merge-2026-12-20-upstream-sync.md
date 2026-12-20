# 上游同步变更说明（2026-12-20）

## 概览

- 上游范围：`42132ff..ea7cb25`，150+ 提交，新增 tag `v4.0.0`
- 变更规模：386 文件，+30728/−23894，48 冲突块 / 18 文件
- 性质：**破坏性大版本升级**（上游 3.4.0→5.0.0），全面 UI 重构 + 队列架构重写 + 音质策略 + 下载调度器 + 小部件 + Linux/MPRIS
- 决策：按用户确认「逐处解冲突完整合并」+「失败时接受降级方案（保留 fork 核心）」执行

## 一、冲突解决映射（18 处 / 48 块）

### 品牌/版本类（取 fork）
| 文件 | 处理 |
| --- | --- |
| `pubspec.yaml` | 版本 `2026.12.01+20291`；**补入上游 4 个新依赖**（connectivity_plus/just_audio_media_kit/media_kit_libs_linux/audio_service_mpris） |
| `app_config.dart` | 品牌「九九音乐」+ 版本 fork；缓存取 fork 150MB，补入上游无损池符号 `playLosslessCacheMaxBytes` |
| `car_left_player_panel.dart` | **取上游版**（修队列交互）+ 品牌文字改「九九音乐」 |
| `playlist_detail_page.dart` | **取上游版**（修队列定位）+ 创建者默认名改「九九音乐」 |
| `home_page.dart` | 取 fork（两行标题自适应，修中文被裁）；补 `onSwitchToMyTab` 兼容上游调用 |
| `car_left_player_panel`/`update.md` | 品牌/日志取 fork |

### 架构融合类
| 文件 | 处理 |
| --- | --- |
| `player_controller.dart`（11 块） | fork AGC 响度/车机插队/播放闸门 clearFocus 全保留；上游 `_order` 队列架构 + 音质策略 tuple 返回合入；`_resolvePlayUrl` 统一为 tuple 签名（serial 可选）；删除已被上游 `playback_state.dart` 抽走的重复定义；FM 会话结算因依赖旧符号删除，交上游 `_order`/`_leaveFm` |
| `music_models.dart` | `volumeDb`/`volumePeakDb`（fork AGC）与 `actualBr`/`actualFormat`（上游音质）**都保留**，`fromJson` 两边字段都赋值 |
| `download_controller.dart` | 保留 fork `_fileSizeForPlayback` + 150MB 默认；接纳上游调度器恢复链；补回丢失的 `_playbackFileCheckTimeout` 常量 |
| `app_shell.dart` | fork 启动即播 + 车机瞬切 + 上游深链搜索/小部件开播放页，两边都保留；修正 `_closePlayer` 控制流 |
| `player_page.dart`（4 块） | fork 车机 handoff + 上游横屏分栏/下拉拖拽；合并两个重复 `initState`；补回 `isCarLayout` 定义；歌词视图取上游（含 fork RepaintBoundary） |
| `MainActivity.kt` | fork 车机桥接注册 + 上游下载摘要 channel，两边都保留 |
| `.gitignore` | fork 签名/APK 忽略 + 上游 `.workbuddy-ai/` 合并 |

### 取上游类
| 文件 | 处理 |
| --- | --- |
| `api_client.dart` | 取上游（超时构造写法更简洁） |
| `music_api.dart` | 取上游（含 userPlaylistsAll/reportListeningTime 等新 API），**补回 fork 的 `albumSongs(fetchAll)` 参数**（4 处调用依赖） |
| `search_ui_settings.dart` | 取上游（热搜固定开启），删除 fork 设置页的热搜开关 UI |
| `pubspec.lock` | pub get 重新生成 |

## 二、验证结果

- `flutter analyze`：0 error（16 项既有 info/warning）
- `flutter test --concurrency=1`：**593 通过 / 2 失败**
- 核心回归全过：播放闸门 97 项、队列定位 7 项、播完切歌 3 项、AGC 响度链路
- 构建：`flutter build apk --release` 见下方结论

### 2 个失败测试（均为上游新增测试 vs fork 核心特性的预期差异，非回归）

1. `player_interaction_test.dart`「车机歌词跳转叠加补偿」——测试用 `carMode: true` 期望 Flutter `LyricView`，但 fork 车机模式交给原生 CarPlayerActivity 接管，不渲染 Flutter 歌词视图。属 fork 车机架构的固有差异。
2. `source_change_queue_test.dart`「无损空地址逐级降级」——测试期望恰好 3 次音质请求，fork 的 AGC 响度预热 `_warmLoudnessMetadata` 会额外补拉一次音源（lossless），多 1 次请求。属 fork AGC 特性的固有差异。

两项均为 fork 有意保留的功能导致，按降级预案保留 fork 行为，未修改 fork 核心代码去迎合上游测试。

## 三、关键取舍记录

- **music_api 双向融合**：先取 fork（保留 fetchAll）→ 报 20+ 错（缺上游新 API）；改取上游 → 仅 albumSongs 缺 fetchAll；最终以上游为底补 fetchAll 参数，兼顾双方。
- **car_left_player_panel / playlist_detail_page**：初取 fork 品牌版 → 队列交互/定位测试失败；改取上游版 + 仅改品牌文字 → 测试通过。教训：这两文件上游改动是功能性重构，不能整取 fork。
- **errorStream 防御**：fork 构造函数订阅 `audioPlayer.errorStream`，上游测试 mock 未实现导致 UnimplementedError；加 try-catch 防御（对真机无影响）。
- **update.md**：取 fork（九九音乐日志），上游 v4.0.0 日志由本文档记录。

## 四、待办

- 版本号仍 `2026.12.01+20291`（与线上同号），下次发版需 +1 到 `2026.12.02+20292`，资产名 `jiujiu-music-v2026.12.02-20292.apk`。
- 已推送 origin/master（`ecf92ad..3690d3a`，含 161 个提交）；本地与远端完全同步。
- 2 个上游测试与 fork 特性的差异，若后续要统一，需产品层决策（是否放弃 fork 车机原生播放器 / AGC 预热）。
