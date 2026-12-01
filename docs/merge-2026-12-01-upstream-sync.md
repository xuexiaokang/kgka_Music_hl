# 上游合并变更说明 · 2026-12-01

本文只说明本次合并 `upstream/master` 时的 **6 处冲突**如何取舍、为什么这样取舍、以及对运行时行为的影响。上游新增功能的完整清单不在本文范围。

## 0. 合并概要

| 项 | 值 |
|---|---|
| 合并提交 | `3c5f085`（merge commit，parents `dba7909` + `2cfb596`） |
| 合并前 HEAD | `dba7909`（发版 v2026.12.01+20290 之后） |
| 上游提交 | `2cfb596`（Merge PR #184）、`464f7b4`（Fix playlist TXT export and player queue and playback regressions） |
| 上游规模 | 19 个文件，+1846 / −540 |
| 冲突分布 | `player_controller.dart` 5 处、`player_page.dart` 1 处；其余 17 个文件自动合并 |
| 安全回滚点 | tag `pre-merge-upstream-20261201` = `dba7909` |

解冲突的统一原则：**机制用上游的，业务定制保留本 fork 的**。上游这一轮重构了播放请求的生命周期（串行化 + 请求号校验 + 静音快照），本 fork 的定制集中在两处——车机全屏接管、整曲响度（RMS / 增益预置），两者恰好都落在被重构的同一批方法里，所以冲突集中在 `playSong()` 与 `prepareRestoredSong()`。

## 1. 理解冲突的前提：上游的三项机制

| 机制 | 位置 | 作用 |
|---|---|---|
| `_beginSourceChange({playbackIntent})` | `player_controller.dart:1159` | 一次换源的统一入口：记录待生效意图、取消完成兜底计时器、置 `isPreparing` / `_isChangingSource`、自增 `_playRequestSerial` 并返回 |
| `_serializeSourceChange(op)` | `:1179` | 用 Future 链把换源操作排队，避免两次换源并发改 `audioPlayer` |
| `_finishSourceChange(requestSerial)` | `:1167` | 请求号仍是当前时才收尾：清 `_pendingPlaybackIntent`、复位 `_isChangingSource`、解除切歌静音、兜底处理播放完成 |
| `_startPlayback(expectedIntent, expectedRequest)` | `:1191` | 启动播放前校验请求号与意图号，过期请求直接 return，不 play |
| `_setSwitchMuted(bool)` | `:2712` | 切歌静音统一入口，解除时按 `_volumeBeforeAttenuation` 快照还原用户音量（与系统 ducking 共用一个原值） |

本 fork 的定制还在原位：`_settlePreviousTrackRms()`（切歌前结算上一曲端上 RMS）、`_resetRecovery()`（卡顿看门狗/自动重连状态机）、`_captureSongLoudnessMeta()` / `_warmLoudnessMetadata()` / `_applyPresetGainForCurrentSong()`（整曲响度预置三件套）。

## 2. 六处冲突逐条

### C1 · `playSong()` 请求号接管 — `player_controller.dart:966-970`

**本 fork**
```dart
_pendingPlaybackIntent = intentSerial;
final requestSerial = ++_playRequestSerial;
await _settlePreviousTrackRms();      // 本 fork 新增
```

**上游**
```dart
final requestSerial = _beginSourceChange(playbackIntent: intentSerial);
```

**合并结果**
```dart
final requestSerial = _beginSourceChange(playbackIntent: intentSerial);
await _settlePreviousTrackRms();
```

**取舍**：接受上游的封装。`_beginSourceChange` 内部做的正是 fork 那两行的等价动作（`_pendingPlaybackIntent = playbackIntent` 与 `return ++_playRequestSerial`），另外多做三件事：`_completionFallbackTimer?.cancel()`、`isPreparing = true`、`_isChangingSource = true`。自己再自增一次会导致请求号被跳号、并绕过 `_isChangingSource` 标记，所以不能保留原写法。

**保留顺序**：`_settlePreviousTrackRms()` 必须在请求号自增之后执行——一来结算对象是"仍为旧歌的 `currentSong`"，二来序号先自增能让仍在飞的旧请求立即失效（这是 fork 原有语义，与 `_beginSourceChange` 的时序一致）。

**影响（已实测，2026-12-01 19:37 MuMu）**：

| 指标 | 本地命中（已缓存） | 网络路径（未缓存） |
|---|---|---|
| `_beginSourceChange` 本身 | 7–11 µs | 10 µs |
| `_settlePreviousTrackRms()` | 0.87–1.60 ms | 1.30 ms |
| 整次换源 `changing-total` | 541–585 ms | 1098 ms |
| settle 占比 | 0.15–0.3% | 0.12% |
| `isPreparing` 提前量 | 约 1 ms + 本地查询 4–11 ms | 约 0.4 s（原位置在 `url-resolve` 之后） |

- settle 是本地 MethodChannel 往返（`consumeTrackRms`），与网络无关：网络路径下也只 1.30 ms，与本地命中的 0.87–1.60 ms 同量级。**提前 `isPreparing` 的代价可以忽略。**
- 网络路径下 `isPreparing` 实际提前约 0.4 s，UI 表现仅是歌词页文案更早从「暂无歌词」切到「正在准备音乐...」（`player_page.dart:1349`），以及车机 snapshot 的 `isPreparing` 字段（`car_player_service.dart:196`）更早为真。属状态更贴近真实，无功能影响。
- 连点 5 次（`input tap` 连发）实测落地 2 个请求，`next()` 本身无防抖（`player_controller.dart:2344`），是 adb 连发在触摸层被合并所致。
- 并发边界：两次 `playSong` 的 settle 理论上可落在同一窗口、重复结算同一首歌。实测未复现（窗口仅 1–2 ms）。即便发生也无害——原生 `consumeTrackRms()`（`MainActivity.kt:1385`）是"取走即清零"，第二次返回 `samples=0` → `hasData=false` → Dart 侧直接 return，不会写入脏响度。
- 另需区分：`_isChangingSource` 期间确实存在排队（实测第二个请求等前一个完成 436 ms，`changing-total` 由 553 ms 涨到 974 ms），但这是上游 `_serializeSourceChange` 里 `await previous` 造成的串行化，**与 C1 的 settle 无关**；settle 只占该状态总时长的 0.1–0.3%。


---

### C2 · 完成兜底计时器 — `player_controller.dart:989-990`

**本 fork**
```dart
_completionFallbackTimer?.cancel();
_resetRecovery();                     // 本 fork 新增
```

**上游**：整段删除（cancel 已移进 `_beginSourceChange`）

**合并结果**
```dart
// `_beginSourceChange` 已取消完成兜底计时器，这里只复位卡顿恢复状态
_resetRecovery();
```

**取舍**：cancel 交给 `_beginSourceChange`（C1 已在 `playSong` 入口调用），此处若再写一次不会出错，但属于同一职责两处维护，去掉。`_resetRecovery()` 必须保留，它清的是本 fork 独有的播放恢复状态：`_stallWatchdogTimer`、`_recoveryRetryTimer`、`_recoveryAttempts`、`_waitingForNetwork`、`_savedResumePos`。丢掉它会让上一首的重试计数与待恢复断点污染新歌，典型表现是"切歌后莫名从头再恢复一次"。

**影响**：无行为变化（cancel 只是换了位置）。

---

### C3 · 出声前的音量与增益 — `player_controller.dart:1116-1131`（`playSong()` 内 `_serializeSourceChange` 回调）

**本 fork**
```dart
if (wasPlaying) {
  unawaited(audioPlayer.setVolume(1.0));
}
_captureSongLoudnessMeta(song, resolvedPlayUrl);
unawaited(_warmLoudnessMetadata(song));
await _applyPresetGainForCurrentSong();
await _startPlayback(expectedIntent: intentSerial);
```

**上游**
```dart
await _startPlayback(
  expectedIntent: intentSerial,
  expectedRequest: requestSerial,
);
```

**合并结果**
```dart
// 增益三件套原样保留
_captureSongLoudnessMeta(song, resolvedPlayUrl);
unawaited(_warmLoudnessMetadata(song));
await _applyPresetGainForCurrentSong();
await _startPlayback(
  expectedIntent: intentSerial,
  expectedRequest: requestSerial,
);
```

**取舍**：删除 `if (wasPlaying) setVolume(1.0)`，保留增益三件套，`_startPlayback` 补传上游新增的 `expectedRequest`。

- 删 `setVolume(1.0)`：本方法上游侧（`:1112`）已经 `await _setSwitchMuted(false)`，它会按 `_volumeBeforeAttenuation` 快照把音量还原到静音前的值。旧代码再把音量硬写成 `1.0`，等于把用户自定义音量（例如 0.6）覆盖成满音量。这是**回归风险，不是冗余**，所以必须删。
- 增益三件套保留，且必须 `await` 完成再 play：否则上一首的高增益会被带到新歌开头，表现为爆音。
- 补 `expectedRequest`：`_startPlayback`（`:1199`）用它判断请求是否已被更新请求取代，过期则直接 return，避免串行队列里晚到的旧请求把新歌 play 起来。

**影响**：用户可感知的一处行为修正——切歌后音量不再被强制拉满，保持用户设定值。

---

### C4 · 恢复路径的 `fromStart` 语义 — `player_controller.dart:4594-4604`（`prepareRestoredSong()`）

**本 fork**
```dart
if (fromStart) {
  _resumePosition = null;
  position = Duration.zero;
  positionNotifier.value = Duration.zero;
}
final restoredPosition = fromStart ? Duration.zero : (_resumePosition ?? position);

isPreparing = true;
```

**上游**
```dart
final restoredPosition = _resumePosition ?? position;
```

**合并结果**
```dart
if (fromStart) {
  _resumePosition = null;
  position = Duration.zero;
  positionNotifier.value = Duration.zero;
}
final restoredPosition = fromStart ? Duration.zero : (_resumePosition ?? position);
notifyListeners();
```

**取舍**：`fromStart` 是本 fork 独有语义（"恢复上次播放列表并开机自动播放"走从头开始），上游没有这个概念，必须整段保留。`isPreparing = true` 删除，因为方法入口 `:4580` 已调 `_beginSourceChange` 并且置位；此处再赋一次行为等价，只是重复维护。

**影响**：无行为变化。若不保留 `fromStart` 分支，开机自动播放会先显示上次的进度位置，随后再跳回 0（或反向跳变），这是本 fork 早期修过的瑕疵。

---

### C5 · 恢复路径的静音解除与增益 — `player_controller.dart:4649-4655`

**本 fork**
```dart
// 冷启动恢复时同样按整曲响度预置……
_captureSongLoudnessMeta(song, resolvedPlayUrl);
unawaited(_warmLoudnessMetadata(song));
await _applyPresetGainForCurrentSong();
```

**上游**
```dart
await _setSwitchMuted(false);
if (requestSerial != _playRequestSerial) return;
```

**合并结果**
```dart
await _setSwitchMuted(false);
if (requestSerial != _playRequestSerial) return;
_captureSongLoudnessMeta(song, resolvedPlayUrl);
unawaited(_warmLoudnessMetadata(song));
await _applyPresetGainForCurrentSong();
```

**取舍**：两边都保留，上游两行在前。

- 顺序：解除切歌静音必须先于增益写入，否则增益落了但输出仍是 0，恢复后无声。
- 解静音后立刻校验请求号：避免"已经过期的恢复请求"把用户刚选的新歌的静音解除掉（上游靠这个 `return` 保证）。
- 增益三件套放在 `loadSong`（audio configure）之后、`_startPlayback` 之前，保证开场第一声就用正确增益。

**影响**：冷启动恢复的开场音量与切歌路径现在走同一套逻辑，行为一致。

---

### C6 · 播放页字段区 — `player_page.dart:191-206`（`_PlayerBodyState`）

**本 fork**
```dart
bool _carHandoff = false;
bool _handoffSuppressed = false;
bool _handoffScheduled = false;

bool get _lyricPageVisible => _page == 1 || _pageScrolling;
```

**上游**
```dart
bool get _lyricPageVisible => _page == _lyricPage || _pageScrolling;

void _goToPage(int page) { /* animateToPage 280ms easeOutCubic */ }
```

**合并结果**
```dart
bool _carHandoff = false;
bool _handoffSuppressed = false;
bool _handoffScheduled = false;

bool get _lyricPageVisible => _page == _lyricPage || _pageScrolling;

void _goToPage(int page) { /* 同上，原样并入 */ }
```

**取舍**：

- 车机接管三个字段保留——`_carHandoff` 是全原生 `CarPlayerActivity` 接管期间的停帧标志，`_handoffSuppressed` 负责"用户手动关掉原生页后本次不再自动拉起"，都是本 fork 独有。
- `_lyricPageVisible` **必须改用 `_lyricPage` 常量**。上游把播放页从 2 页扩到 3 页（`_posterPage = 0` / `_queuePage = 1` / `_lyricPage = 2`），`_page == 1` 的语义从"歌词页"变成了"队列页"。若保留硬编码，滑到队列页时 `_lyricPageVisible` 会为真，`_LyricPlayerPage.isPageVisible`（`:451`）收到错误信号，歌词滚动/计时会在队列页继续跑。
- `_goToPage` 原样并入，用于页点（dots）与按钮跳页。

**影响**：修掉一个会随上游页数变化而出现的误判；车机接管逻辑不受影响。

**遗留观察（未改）**：`_lyricPageVisible` 里的 `_pageScrolling` 分支没有随页数调整，`_setPageState(scrolling:)`（`:513`）在任何页滑动时都会把它置真，于是队列页跟歌词页之间的滑动过程中歌词页仍被算作可见。2 页时代价很小，3 页时属于轻微空转，不影响正确性。这是上游原有逻辑，本次按原样接受，未做改动。

## 3. 合并后相对合并前的行为变化汇总

| 项 | 变化 | 是否需要关注 |
|---|---|---|
| 切歌后音量 | 不再被强制写成 `1.0`，保持用户设定值 | 是（用户可感知的修正） |
| 换源并发 | 由"互相打断"改为 Future 链串行 + 请求号校验 | 是（新机制） |
| 播放页页数 | 2 页 → 3 页（封面 / 队列 / 歌词） | 是（新队列页） |
| `isPreparing` 置位时机 | 提前到换源入口 | 否（准备态更早出现） |
| 完成兜底计时器取消 | 位置从 `playSong` 移到 `_beginSourceChange` | 否（无行为差异） |
| `fromStart` 从头播放 | 保留，未受上游影响 | 否 |
| 整曲响度增益预置 | 两条路径（切歌 / 冷启动恢复）均保留 | 否 |
| 车机全屏接管 | 保留，未受上游影响 | 否 |

## 4. 校验结果

| 项 | 结果 |
|---|---|
| `flutter analyze` | 0 error（16 条历史 info/warning，与合并前同量级） |
| `flutter test` | 211 项全通过 |
| `scripts\build-android.bat` | exit 0 |
| MuMu 冒烟 | 冷启动 / 切歌（request=2,3,4 均 `started playing=true`）/ 车机全屏进出 / 磁带↔黑胶 / 播放队列（5 首、清空、定位、行内心形收藏）/ 收藏变实心红，全部正常，无 FATAL/OOM |

## 5. 不在本说明范围的关联改动

- `d5ebac0`「磁带标签区提亮遮罩按封面亮度自适应」是合并之后独立做的一处修复，不属于本次冲突。按当前决定**暂缓继续调整**（是否再改裁剪 `top` 系数另议）。
- 上游新增功能的完整清单（队列页、TXT 导出、`FavoriteAction` 等）见 `HANDOVER.md` 续七十四。
