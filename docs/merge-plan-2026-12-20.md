# 上游合并方案（2026-12-20）

> 状态：**待确认，尚未执行**。当前仓库处于合并冲突中（MERGE_HEAD 存在），18 文件 / 48 冲突块。

## 一、评估结论

上游 `5.0.0` 是破坏性大版本：全面 UI 重构（Levyra/BitChord、酷狗布局）、队列架构重写（`_order`/`pendingSongs`/`playback_state.dart`）、音质策略（`actualBr`/`_decideQuality`/`_currentActualBr`）、下载调度器（`download_scheduler.dart`）、桌面小部件、HarmonyOS 字体。
规模：386 文件、+30728/−23894、48 冲突块。

**核心难点**：`player_controller.dart` 中 fork 的「响度 AGC + 车机插队 + 播放闸门」与上游的「音质策略 + `_order` 排序器」在同一批方法里交织，属**架构级融合**，非简单二选一。

**有利条件**：`PlaybackGuard`、`AudioEffectsService` 两边同源（提交 `eed545c`），无冲突；fork 的车机全屏资产（`car_player_service.dart`、`CarPlayerActivity.kt`）上游没有，不会被动。

## 二、总原则

- **fork 保留**：品牌「九九音乐」、日期版本号 `2026.12.01+20291`、车机全屏原生播放器、AGC 响度均衡、启动即播、150MB 缓存、磁带/黑胶、vendored `flutter_lyric`
- **上游合入**：音质策略、下载调度器、小部件、深链搜索、队列架构、HarmonyOS 字体、UI 重构（非冲突区已自动合入）
- **闸门不动**：`PlaybackGuard` 逻辑保持 fork/上游同源版本

## 三、18 处逐处处理映射

| # | 文件 | 冲突性质 | 处理 | 理由 |
| --- | --- | --- | --- | --- |
| 1 | `pubspec.yaml` | 版本号 | 取 fork | 发版规范，日期化版本 |
| 2 | `app_config.dart` | 品牌/版本/缓存 | 冲突1取 fork；冲突2取 fork 的 150MB **并补入**上游 `playLosslessCacheMaxBytes` | 缓存收紧是 fork 明确决策；无损池符号被上游代码引用，缺失会编译失败 |
| 3 | `car_left_player_panel.dart` | 品牌 | 取 fork「九九音乐」 | 品牌统一 |
| 4 | `home_page.dart` | 标题样式 | 取 fork（两行自适应） | fork 修复了中文第二行被裁；上游固定 40px/1.16 会复现 |
| 5 | `playlist_detail_page.dart` | 品牌文案 | 取 fork「来自 九九音乐」 | 品牌统一 |
| 6 | `.gitignore` | 忽略项 | **合并两边** | fork 的签名/APK 忽略 + 上游 `.workbuddy-ai/` |
| 7 | `update.md` | 更新日志 | **待拍板**：建议取 fork | 上游 v4.0.0 日志已由 docs 记录；混排会污染九九音乐日志 |
| 8 | `MainActivity.kt` | import/注册 | **合并两边** | `kotlin.math.abs` + `MessageDigest`；fork 车机桥接 + 上游下载摘要 channel |
| 9 | `music_models.dart` | 音质字段 | **手工融合** | `volumeDb`/`volumePeakDb`（AGC）与 `actualBr`/`actualFormat`（音质）**都保留**，`fromJson` 两边字段都赋值 |
| 10 | `download_controller.dart` | 下载架构 | **手工融合** | 保留 fork `_fileSizeForPlayback`、150MB 默认；接纳上游 `DownloadScheduler` 恢复链 |
| 11 | `player_controller.dart` | 播放引擎 | **高危融合**（11 处） | 见第四节 |
| 12 | `app_shell.dart` | 启动逻辑 | **手工融合** | fork 启动即播 + 车机瞬切动画；上游深链搜索/小部件开播放页，两边都保留 |
| 13 | `player_page.dart` | 横屏布局 | **手工融合** | fork 车机 handoff 优先（保留原生全屏）；上游横屏分栏 + 下拉返回用于非车机 |
| 14 | `about_page.dart` | 关于页 | 取 fork | fork 无 HarmonyOS 字体资源，上游字体许可入口会引用缺失资源 |
| 15 | `api_client.dart` | 超时构造 | 取上游 | 语义等价，上游写法更简洁；注释差异无关功能 |
| 16 | `music_api.dart` | 搜索解析 | 取上游 | 上游 `_searchItems` 统一解析；fork 的 debugPrint 非功能 |
| 17 | `settings_page.dart` | 设置项 | 取 fork（保留 AGC 设置） | 音量均衡/目标响度是 fork 核心功能，上游精简会删掉 |
| 18 | `pubspec.lock` | 依赖锁 | 取 fork，随后 `flutter pub get` 重生成 | 锁文件不手工解 |

## 四、高危融合点：player_controller.dart 11 处

| 块 | fork 侧 | 上游侧 | 融合策略 |
| --- | --- | --- | --- |
| 1 | 响度 AGC 枚举/class（约 260 行） | `export playback_state.dart` | **两边都保留**：fork 定义 + 上游 export |
| 2 | 个人 FM 会话结算 | `_order.select(step)` | 保留 fork 的 FM 逻辑，插入上游 `_order` 调用 |
| 3/5 | `PlayUrl? resolvedPlayUrl` + 旧签名 | `networkQuality` + tuple 返回 | 用上游 `(PlayUrl, AudioQuality)` 签名，同时赋给 `resolvedPlayUrl` |
| 4/10 | `_warmLoudnessMetadata` | `_currentActualBr=null` | 两边都执行 |
| 6 | `_resolvePlayUrl(Song)` 响度预热 | `_resolvePlayUrl(Song,int)` 自适应降档 | 融合为上游 tuple 签名，内部保留 fork 响度预热 |
| 7 | 降级日志 | `_effectiveQuality` 记忆 | 上游逻辑为主，保留 fork 降级日志 |
| 8 | `playCurrentSongNext`（车机插队） | 整套队列方法（`_mediaQueue`/`_publishQueue`/`clearUpcoming`…） | **两边都保留**，注意方法名冲突 |
| 9 | `_guard.clearFocus()` + `_restoreDuckedVolume()` | `_session.setDucking(false)` | 两边都执行 |

**风险**：上游 `_order` 架构在 54 处引用，需确认 `playback_state.dart` 的自动合入完整；融合后必须全量测试兜底。

## 五、验证计划

1. `flutter analyze` —— 0 error
2. `flutter test` —— 全量（fork 305 项 + 上游新增：音质/队列/下载调度测试）
3. **重点回归**：`audio_interruption_test.dart`（播放闸门）、fork 的 AGC/车机测试
4. `flutter build apk --release` —— 构建通过
5. 写 `docs/merge-2026-12-20-upstream-sync.md` 记录

## 六、待拍板

1. `update.md`：取 fork（建议）还是把上游 v4.0.0 日志并入？
2. 若融合后测试大面积失败，是否接受**降级方案**：保留 fork 播放引擎，只合入非架构功能（音源解析/下载/小部件/UI 修复）？
