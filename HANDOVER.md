# 九九音乐 交接文档

> 更新时间：2026-10-30（本文取代 2026-10-01 旧版；旧版所述"本机无 Flutter 环境、编译全靠 CI、会话工作区在 WorkBuddy"等已失效）
> 目的：让任何人/任何工具接手本项目时不必重新踩坑。只写**事实与规则**，不含任何凭据明文。

---

## 1. 项目是什么

| 项 | 值 |
|---|---|
| 名称 | 九九音乐（`kgka_Music_hl`，包名 `com.hoilai.mm.music`） |
| 性质 | Flutter 音乐 App，fork 自 `umr-xiaomai/kgka_Music_hl` |
| 本机克隆 | `E:\QClaw\KA-music` |
| 我的 fork | `https://github.com/xuexiaokang/kgka_Music_hl.git`（remote `origin`） |
| 上游 | `https://github.com/umr-xiaomai/kgka_Music_hl.git`（remote `upstream`，push 已禁用） |
| 默认分支 | `master`（不是 main） |
| 包名 | `com.hoilai.mm.music` |
| 目标设备 | 比亚迪海豚车机（弱 GPU / 弱网），另需适配手机与手表 |

本 fork 的**核心私有资产**是「全原生车机全屏播放器」——用 Android 原生 HWUI 覆盖 FlutterActivity，让全屏播放期间 Flutter 引擎彻底停帧，从而根治"KA 全屏播放时其他 App 掉帧"（酷我全屏不会）的问题。详见 §3。

---

## 2. 当前状态快照（2026-11-22，v2026.11.22 已发版）

```
HEAD   = cb86604 feat: 车机全屏磁带形态（续十八~四十三）+ 经验总结文档（含版本号 2026.11.22+20283）
         tag v2026.11.22（annotated, c0668f74→cb86604）
origin = 已同步（0 未 push）
Release = v2026.11.22（id 453846578，资产 app-release.apk 32,128,631 B，md5 cfc164ea…，latest ✅）
         上一版 v2026.11.21（id 452981983）保持不变
upstream/master = 落后 0（本 fork 领先；push 仍为 no_push，不可 squash——§7.3）
pubspec = version: 2026.11.22+20283
工作区 = **已发版（续十八~续四十三：车机磁带形态全部二十六轮随本版发布）**，仅余本文档收尾提交待 push。
当前 APK md5 cfc164ea7912c76571d086939effd44f（32,128,631 B / 30.6MB，versionCode 20283 / versionName 2026.11.22，正式签名 SHA-256 76a87e47…）
质量门禁 = flutter analyze 14 项既有提示无新增；flutter test 195 全绿；MuMu 覆盖安装冷启动正常。
经验总结 = docs/磁带制作经验总结.md（分层架构 / 几何公式 / 资产管线 / 调试方法论）
```

> 上一版 `v2026.11.21`（十一轮音量均衡与品牌修复，见续十七）。本版 `v2026.11.22` 为**车机磁带形态**专项发版：续十八初版 → 续十九~三十一形态迭代（照片分层/卷轴联动/刻度固定/棕黑色/投影/纹理/空卷缩离窗缘）→ 续三十二~三十六（白月牙环/清晰度阶梯/进度同步三修/面积律）→ 续三十七~四十一（可见下限/白点/坑洼/风纹/刻度还原）→ 续四十二长按切换 → 续四十三黄金尺寸 0.786。实验性标注已解除，正式功能。

> 上一版 `v2026.11.20` 为 v2026.10.31 之后的累计发版（18 个提交、66 文件 +8633 行）。音量均衡链路历经 AGC 开环前馈重构、MBC 透明增益级、时域变体回退等多轮修复；`v2026.11.20.2` 把续一~续四共四轮 AGC 修复与复审收口一并发布（详见续五节）。此后续六接入音源整曲响度预置、续七把增益语义改为**双向归一化**（所有歌统一到同一响度）、续八修正 `volume=0` 哨兵值并给无元数据歌加曲库先验、续九按实车听感把三档目标响度整体 +4 dB、续十把当前曲响度元数据摆进设置页「实时增益」、续十一让无元数据歌曲播完一轮后改用端上整曲实测、续十二删除已不可达的开场测定回退路径、续十三把应用更名为「九九音乐」并换图标精简关于页、续十四清掉全平台旧 LOGO 图标残留并统一换成新透明底高清图标、续十五修复车机歌词译文重叠与被别的 App 打断后点播放无反应、续十六关于页删服务地址行并修复推荐歌单标题字缺失，十一者**已全部随 v2026.11.21 发布**（见续十七）。

**2026-11-21 续十八（实验功能，未发版）：车机全屏「磁带」形态——单击黑胶盘图切换，卷轴/卷径与进度联动**

- 触发：用户「车机全屏的 CD 盘图，尝试点击 CD 盘图可以切换到磁带图，磁带标签图用当前歌曲专辑图，磁带要有动态效果、转动与歌曲进度联动；这是新增加的实验性功能，后期不合适需删除并无损恢复」，并提供一张写实透明壳磁带参考图（米色纸标 + 红条 + 黑底条 + 双卷轴 + 中间透明窗）。
- **实现（用户真实照片分层，零 Dart / 零通道改动）**：
  - 用户反馈首版「纯代码绘制的磁带太假」，改为直接使用其提供的写实磁带照片。用 PIL+numpy 把照片拆成三层素材（脚本 `build/cassette_assets/gen_assets.py`，源图 `C:\Users\XXK\.workbuddy\clipboard-images\clipboard-2026-11-21T02-55-59-607Z-42ac2e8d.jpg`）：
    1. `res/drawable-nodpi/cassette_body.png`：紧贴磁带外轮廓的圆角矩形遮罩（x126~904 / y246~764 / r26）+ 2.2px 羽化，外部浅蓝背景与投影全裁掉，内部透明壳、螺丝、红条、黑条、A|60 原样保留；
    2. `cassette_hub_left.png` / `cassette_hub_right.png`：从照片 1024 画布的 (352,480)/(678,480) 各裁 140×140，按暖色/冷色判定剔除米色纸标、棕色卷与背景阴影，只留银圈+黑托盘+齿轮，可独立旋转；
  - 新增 `android/app/src/main/kotlin/com/hoilai/mm/music/CarCassetteView.kt`：把素材 1024 画布等比映射到 View（磁带本体占宽 92%），绘制顺序 = 真实外壳底图 → 当前歌曲专辑图居中裁剪 clip 进米色纸标窗口（保留红条/黑条骨架、压暗 0x2A000000 保证黑字可读）→ 透明窗内冷灰蓝渐变 + 双卷磁带卷（clip 到窗区）→ 抠出的真实齿轮按进度旋转 → 随进度移动的斜向高光。
  - **进度联动**：卷轴角度 = `positionMs × 45°/s`（左逆右正），窗内左卷半径 `112→68`、右卷 `70→114`（1024 画布单位）随进度线性变化——进度推进时磁带从左侧卷向右侧，符合真实磁带工作原理；全部由绝对进度推导，seek / 1Hz 同步纠偏 / Activity 重建后自动对齐，暂停时 tick 停止即停转。
  - **渲染纪律**：磁带 View 不持有定时器 / ValueAnimator / Choreographer，只由 `CarPlayerActivity` 现有 15Hz tick 调 `setProgress()`，一次 tick 一次 invalidate，与进度/歌词同帧刷新，不叠加额外帧。磁带形态下黑胶旋转不启动（`startRotation()` 跳过），空占位 `discGroup` 不设硬件层。
  - **交互**：在既有 `GestureDetector.SimpleOnGestureListener` 加 `onSingleTapUp` 切换黑胶 / 磁带（因 `onDown` 返回 true 且 `OnTouchListener` 消费事件，`setOnClickListener` 不会触发，必须用手势回调）；左右滑动切歌保持不变。形态以 `SharedPreferences` key `show_cassette` 持久化，杀进程重进保持选择。
- **无损移除清单**（全部改动带 `[CASSETTE_EXPERIMENT]` 标记；清单与备份在 `build/cassette_assets/`，备份文件 `CarCassetteView.kt.bak` / `CarPlayerActivity.kt.bak` 为旧纯代码版，勿直接恢复）：
  1. 删除新文件 `CarCassetteView.kt`；
  2. 删除 `res/drawable-nodpi/cassette_body.png`、`cassette_hub_left.png`、`cassette_hub_right.png`（该目录为本实验新建，可整目录删除）；
  3. 在 `CarPlayerActivity.kt` 中删除所有 `[CASSETTE_EXPERIMENT]` 标记行及其紧邻的代码块：字段 `cassetteView/showCassette`、`PREF_SHOW_CASSETTE` 常量、`onCreate` 的形态恢复、`buildDisc()` 的 `if (showCassette)` 分支（保留 else 黑胶原样）、`onSingleTapUp` 回调、`tickTask` 的 `setProgress` 行、`loadCover()` 两处 `setAlbumArt`、以及 3 处 `showCassette` 判断/写入；
  4. 无 Dart 文件、无通道/桥接改动，删除后与续十七发布版完全一致。
- **验证**：`flutter analyze` 14 项既有提示无新增；`flutter test` 195 全绿（一次全量运行的偶发加载失败，单测与重跑均通过，与本次 Kotlin-only 改动无关）；`git diff --check` 干净；构建时 `pubspec.lock` 被 Flutter 自动刷新 250 行，已还原。
- **MuMu 实机**：最终 APK md5 `322d11f151fbac7c332b289e830fa5b5`（24.9MB，versionCode 20282 / versionName 2026.11.21，同证书覆盖安装）；首版纯代码绘制被用户判定「太假」后改真实照片素材，最终放大截图确认外壳/螺丝/红条/黑条与参考图一致、纸标正确显示当前歌曲专辑图且切歌后更新、抠出的卷轴齿轮清晰；间隔 6 秒两帧对比卷轴区约 9% 像素变化，进度联动实证；双向切换、prefs 持久化、杀进程重进保持形态均正常；日志零崩溃零异常。
- 状态：**未提交 / 未 push / 未打 tag / 未发版**（续十七已发布版本不受影响）；真车机观感未实测，待用户评估是否保留。

**2026-11-21 续十九（实验功能迭代，未发版）：磁带改用用户第二张照片 + 卷盘从标签下露出 + 两轮同向**

- 触发：用户再次提供磁带图（`clipboard-2026-11-21T03-35-04-411Z-3c28d75e.jpg`，1200×779 横图），明确三点要求：①用新磁带图；②展示卷盘转动、棕色磁带从左向右随进度输送；③**磁带盘要足够大、从标签上下左右都露出**；④**两个磁带轮同方向转动**（纠正续十八的左逆右正）。
- **素材重做**（脚本 `build/cassette_assets/gen_assets2.py`，源图 `ref2.png` 由原图等比缩到 1200×779）：
  1. `res/drawable-nodpi/cassette2_body.png`：白底 → 透明（轮廓圆角矩形 x14~1188 / y2~777 / r22 + 1.8px 羽化），并把卷盘凹槽 `[262,258,938,448] r88` 从 alpha 中挖空——让下层动态卷盘从米色标签下方向上下左右透出，标签文字（POSITION NORMAL / 90）与红条 B·HD、黑条 A|60、外壳螺丝完整保留；
  2. `cassette2_hub_l.png` / `cassette2_hub_r.png`：从照片卷轴中心 (355,335)/(845,335) 各裁 150×150，按「银色三通道接近且亮 / 黑齿整体暗且中性」抠出齿轮，剔除深棕凹槽底与米色标签。
- **View 重写**（`CarCassetteView.kt`，坐标改 1200×779）：绘制层序 = 外壳底图（凹槽挖空）→ 凹槽深棕底 → 动态卷盘 clip 在凹槽内（左半径 `182→86`、右 `86→182`，棕色径向渐变 + 14 圈同心纹）→ 两轮**同向**旋转 `positionMs × 45°/s` → 专辑图 clip 到米色标签减凹槽（压暗从 0x4A 减轻到 0x20，避免过暗）。磁带本体占 View 宽 96%。
- 旧版素材备份在 `build/cassette_assets/old_assets/`，旧 View 备份 `CarCassetteView.v1_photo_backup.kt` / `.v2_photo_backup.kt`。
- **无损移除清单更新**：删除 `cassette2_*.png` 三张（整 `drawable-nodpi/` 目录可删）+ `CarCassetteView.kt` + `CarPlayerActivity.kt` 中全部 `[CASSETTE_EXPERIMENT]` 块；旧版 3 张 `cassette_*.png` 已删除，不留残留。
- **验证**：`flutter analyze` 14 项既有提示无新增；`flutter test` 195 全绿；`git diff --check` 干净；构建期间 RadialGradient 颜色数组遇 Kotlin 重载解析问题（`IntArray` 被要求 `LongArray`），改 `longArrayOf(...L)` 后通过。
- **MuMu 实机**：最终 APK md5 `003c9e45125e1fd73f026402e4ad69c0`（26,460,853 B = 25.2MB，versionCode 20282 / versionName 2026.11.21）；放大截图确认新照片外壳、米色标签专辑图（压暗减轻后清晰）、凹槽四周可见棕色卷盘、两轮齿轮清晰、左卷大于右卷；间隔 8 秒两帧卷盘区约 5.7% 像素变化，联动实证。注：验证后段 MuMu 窗口被宿主重排到屏幕外（rect 负 X）导致 adb 触摸落在桌面、直接 `am start .CarPlayerActivity` 因无 Flutter 桥接数据呈 0:00 空壳，均属验证环境问题，非代码崩溃（logcat 无 FATAL）。
- 状态：**未提交 / 未 push / 未打 tag / 未发版**；真车机观感待用户评估。

**2026-11-24 续七十（未发版）：负增益上限由 −24dB 收紧到 −3dB**

- 触发：用户「是否有必要增益限制，在特定范围内不做负增益，国内用户习惯响的歌；如果做负增益，热门歌全部变小声，反馈差」。经 AskUserQuestion 三选一，用户选「负增益最多 −3dB（推荐）」。
- 数据依据：`C:\Users\XXK\WorkBuddy\代可行\loudness_samples.csv`（143 首有效样本，中位 volume −10.3）按 `gain = target − volume` 统计：
  | 档位 | 被衰减占比 | 中位衰减 | 最大衰减 |
  |---|---|---|---|
  | 轻柔 −16 | 97% | 5.8dB | 11.1dB |
  | 标准 −12（默认） | 70% | 2.4dB | 7.1dB |
  | 响亮 −8 | 9% | 0.6dB | 3.1dB |
  热门歌母带普遍更响（volume≈−8），恰在标准档衰减最重的一端——「切到热门歌就小一截」是系统性必然，不是个例。
- 需求冲突已向用户明示并确认：续七（2026-11-20）的「所有歌统一响度」与本次「不要压小热门歌」不可兼得；本次选择保留一致性方向但把衰减幅度封顶，非回退到续六前的只补不减。
- 改动（提交 `fa13bdf`，3 文件 +28/−21）：
  1. `player_controller.dart`：`_agcPresetMinGainDb` 24→3，注释记录数据与理由；`_presetGainForVolume()` clamp 下限同步变为 −3。
  2. `MainActivity.kt`：`AGC_PRESET_MIN_GAIN_DB` −24→−3（`applyPresetGain` / `setAgcTarget` / pulse 三处共用同一常量，自动同步），文件头、常量区、方法注释同步。
  3. `settings_page.dart`：修复续七遗留的旧文案（原写「只补不减、正常/偏响保持原样」，与实际双向归一化早已不符）——策略弹层、开关副标题、策略行、目标响度行共 6 处，统一改为「偏轻的歌补上来、偏响的歌最多减 3dB」。
- MuMu 实机验证（固定横屏，未改任何显示设置）：当前曲《你还要我怎样》volume=−12.4dBFS；切到轻柔档（目标 −16，理论增益 −3.6dB）后设置页「实时增益」显示预置增益 **−3.0dB**、当前增益 −3.0dB，确认 clamp 生效且已下发原生；还原标准档后恢复 +0.4dB，与改动前一致。目标响度弹层文案显示为「偏响的歌最多减 3dB」。
- 状态：**已提交（本地 `fa13bdf`）/ 未 push / 未打 tag / 未发版**；未 bump 版本号（线上仍 v2026.11.23+20288），`pubspec.lock` 构建附带改动已还原。

**2026-11-24 续六十九（未发版）：车机作者字号调大 + 启动自动播放从头开始**

- 触发：用户「车机全屏的磁带下方歌曲作者的字体显示太小，调整一下；打开应用如果自动播放，不要从中间开始，要重头开始播放」。
- 改动（提交 `860356b`，3 文件 +14/−3）：
  1. `CarPlayerActivity.kt`：磁带下方作者/专辑行 `infoSub` 字号 `12f → 16f`，文字色 `0x9AFFFFFF → 0xB3FFFFFF`（与 21f 歌名形成层级且更清晰）。
  2. `player_controller.dart`：`prepareRestoredSong()` 增加 `fromStart`（默认 false）参数；为 true 时清掉 `_resumePosition`、把 `position` 与 `positionNotifier` 归零，`restoredPosition` 取 0，loadSong 后不再 seek 到磁盘进度。
  3. `main.dart`：「恢复上次播放列表」自动播放的两处调用（本地恢复 / 服务端兜底恢复）均传 `fromStart: true`；普通预加载路径不传，仍保留「继续播放」语义；首页推荐歌单自启走 `playSong` 本来就从头开始，不受影响。
- MuMu 实机验证（固定横屏，未改任何显示设置）：设备已开启「恢复上次播放列表」+「启动即进全屏」；播放至磁盘进度 **34.771 秒**后 force-stop 冷启动，7 秒截图左下角显示 **0:05**，确认从头开始（此前会从 0:35 左右继续）；车机全屏作者行字号放大后清晰可读。
- 状态：**已提交（本地 `860356b`）/ 未 push / 未打 tag / 未发版**；未 bump 版本号，`pubspec.lock` 构建附带改动已还原。

**2026-11-23 续六十八（发版）：新建 v2026.11.23+20288，收口续六十四~续六十七**

- 触发：用户「发版」。澄清策略 = **新建 v2026.11.23+20288，保留线上 11-22 旧 Release**（非删旧重发）。
- 版本号：`pubspec.yaml` `2026.11.22+20287` → `2026.11.23+20288`，`lib/config/app_config.dart` `appVersion` / `appVersionCode` 同步；`update.md` 新增 `## v2026.11.23` 段汇总本轮四项功能。发布提交 `212b332`（3 文件 +23/−3）。
- 流程（§6 本地构建 + 手动发布）：先 `git push origin master`（`f4e0928..212b332`，符合「先 push 再打 tag」）→ 构建 `scripts/build-android.bat`（pub get → analyze → assembleRelease 78.8s，exit 0）→ `git checkout -- pubspec.lock` 还原镜像 URL 改写 → Git Data API 建 annotated tag object `f4bba21`（message 中英混排已避免，纯中文）→ `POST /git/refs` 建 `refs/tags/v2026.11.23` → `POST /releases`（id `455047902`，名称 `v2026.11.23+20288 · 车机体验专项更新`，正文 1047 字符由 `update.md` 段 + 构建号/签名/摘要说明组成，`make_latest` 传**字符串** `"true"`）→ `uploads.github.com` 上传资产 `jiujiu-music-2026.11.23-20288.apk`（id `781764981`）。
- APK 实证：32,144,847 B / md5 `2e1531843214fbca6fe75afe97b6a489` / sha256 `5050d9a1a1121312331d06adb87a46574e062f19b07b543f2be55c30d8185b8d`；`aapt dump badging` = versionCode **20288** / versionName **2026.11.23**；`apksigner verify --print-certs` 正式证书 SHA-256 `76a87e479a20f071…`（与历史一致，可覆盖安装）；GitHub 资产 `digest` 与本地 sha256 完全一致。
- 线上验证：`GET /releases` = **2 个**（旧 `454421392` / 新 `455047902`，旧版保留）；`GET /releases/latest` = `v2026.11.23` ✅；`GET /git/ref/tags/v2026.11.23` = annotated object `f4bba21`（type=tag）指向 commit `212b332`；`master` 本地与 origin 均为 `212b332`。
- 坑复用：① `POST /releases` 的 `make_latest` 必须是字符串 `"true"`，传布尔会 422；② 生成 Release 正文时 bash 双引号里的 markdown 反引号会被当命令替换执行，改用 `Write` 直接落 UTF-8 文件再 `--data-binary @file`；③ `cmd //c` 前**不能**加 `MSYS_NO_PATHCONV=1`，否则 apksigner.bat 不执行只显示 cmd 横幅。
- 状态：**已发版（本地 `212b332` = origin/master = 远端 tag `v2026.11.23` = latest Release）**。

**2026-11-23 续六十七三补正（未发版）：三档小胶囊圆角与大胶囊一致**

- 触发：用户「三档小胶囊的外框弧度和大胶囊一样，是个圆弧」。
- 改动（提交 `68fad7d`，1 文件 +2/−1）：`applyQualityOptions()` 里三档按钮背景 `GradientDrawable.cornerRadius` 由 8dp 改为 **20dp**，与音质大胶囊 `applyTrackQuality()` 的 20dp 完全相同，端点为半圆弧（pill 形）。
- MuMu 实机验证（固定横屏未改显示设置）：高倍放大截图确认三枚小胶囊左右端点均为半圆圆弧，与大胶囊外形一致。
- 状态：**已提交（本地 `68fad7d`）/ 未 push / 未打 tag / 未发版**；未 bump 版本号，`pubspec.lock` 构建附带改动已还原。

**2026-11-23 续六十七再补正（未发版）：三档小胶囊配色与各自档位大按钮完全一致**

- 触发：用户「三个可选胶囊的颜色和各自的大按钮保持一致」。上一补正虽然分了灰/蓝/金，但小胶囊用的是「选中实色拉满、未选中弱化」的变体（alpha 0xFF/0x70/0x3D），与大按钮的半透明底 + 描边风格并不一致。
- 改动（提交 `e75c1cb`，1 文件 +9/−12）：`applyQualityOptions()` 直接复用 `applyTrackQuality()` 的档位三色值——badge（主文字）/ label（副文字）/ bg（胶囊底）：标准 `0xEBFFFFFF / 0x99FFFFFF / 0x26FFFFFF`、高品 `0xFFB6D2FF / 0xCCB6D2FF / 0x2F5C9BFF`、无损 `0xFFF5D79B / 0xCCF5D79B / 0x2FE3B052`；底色不再改 alpha，描边沿用大按钮规则 `badge去alpha + 0x5A`，仅选中档提到 `0x99` 作唯一区分；文字选中用 badge、未选中用 label。
- MuMu 实机验证（固定横屏未改显示设置）：展开后大按钮（无损）为金描边金字 + 淡金底，下方三档为标准灰白 / 高品蓝 / 无损金，均为同款半透明底 + 描边风格，与各自档位大按钮观感一致。
- 状态：**已提交（本地 `e75c1cb`）/ 未 push / 未打 tag / 未发版**；未 bump 版本号，`pubspec.lock` 构建附带改动已还原。

**2026-11-23 续六十七补正（未发版）：音质展开不推动胶囊、三档各自配色、去掉外框**

- 触发：用户「音质胶囊按钮正下方就地展开三档按钮不要推动原来音质胶囊改变位置，同时三档音质胶囊也要不同的颜色，不需要包围三档按钮的大框」。
- 改动（提交 `860030e`，1 文件 +23/−22）：
  1. 展开行从 `buildTrackInfoBar()` 的垂直 `stack` 里移出，改在 `buildBody()` 中作为 `leftFrame` 的独立子 View 叠加（`Gravity.BOTTOM|CENTER_HORIZONTAL`、`bottomMargin=6dp`）。信息区仍贴底 48dp，展开行落在那 48dp 预留带内；展开/收起只切自身 `VISIBLE/GONE`，**胶囊与歌名铭牌的测量/位置完全不受影响**。
  2. `infoQualityOptions` 去掉半透明深色圆角底与描边（无外框、无底色），只保留三枚独立档位胶囊（间距 4dp）。
  3. `applyQualityOptions()` 按档位配色：标准灰白（`0xEBFFFFFF` / 底 `0x26FFFFFF`）、高品蓝（`0xFFB6D2FF` / 底 `0x2F5C9BFF`）、无损金（`0xFFF5D79B` / 底 `0x2FE3B052`）；选中档 alpha 拉满 + 亮描边，未选中保留色相但 alpha 弱化（字 0xB3 / 底 0x70 / 描边 0x3D）。
- MuMu 实机验证（固定横屏未改任何显示设置）：收起态与展开态各截一帧，对左栏金色像素做测量——胶囊 y 范围两帧均为 **603–614、中心 608.8**，完全一致，确认展开不推动胶囊；展开后三档为独立灰/蓝/金胶囊、无包围框，当前无损档金色高亮。
- 状态：**已提交（本地 `860030e`）/ 未 push / 未打 tag / 未发版**；未 bump 版本号，`pubspec.lock` 构建附带改动已还原。

**2026-11-23 续六十七（未发版）：车机全屏音质选择改为在按钮下方就地展开**

- 触发：用户「车机全屏界面的音质选择，直接在按钮下面列出音质按钮来切换」。
- 改动（提交 `b59db71`，1 文件 +88/−23）：`CarPlayerActivity.kt`
  - 删除 `showQualitySheet()`（原底部弹窗入口）与音质行 `Row` 列表；磁带下方歌名铭牌的音质胶囊点击从弹窗改为 `toggleQualityOptions()`——在胶囊正下方就地展开/收起一行三档按钮（标准 128K / 高品 320K / 无损 FLAC），胶囊内下拉箭头随展开方向翻转（−90° ↔ 90°）。
  - 展开行 = 半透明深色圆角容器（12dp 圆角、1dp 弱描边、6dp 内边距）+ 三枚胶囊按钮（11sp 粗体、9dp/6dp 内边距、选中的高亮填充+亮描边，其余弱描边）；按钮经度与当前 `qualityIndex` 实时选中态由 `applyQualityOptions()` 维护，`applyTrackQuality()`（meta 回推时调）会同步刷新。
  - 点某档 `selectQuality(idx)`：先本地更新 `qualityIndex` / `qualityBadge` / `qualityLabel` 并立即刷新胶囊与选中态、收起展开行，再发 `setQuality` 事件由 Flutter 重载后回推 meta 校正。
  - 「更多」面板的音质磁贴副标题改为「在音质按钮下直接切换」，点击沿用面板自带的 `closeSheet()` 后 `toggleQualityOptions(true)`：关面板同时在音质胶囊下方就地展开，两个入口体验一致。
  - 展开行落在信息区原有的 48dp 贴底预留空间内，不挤压磁带布局；展开/收起只切 `View.GONE/VISIBLE`，无动画、无遮罩、无额外层。
- MuMu 实机验证（固定横屏，未改任何显示设置）：冷启动进车机全屏 → 点音质胶囊「FLAC 无损音质」，胶囊下方**直接列出**「标准 128K / 高品 320K / 无损 FLAC」三枚按钮（无损高亮），箭头转向上，**无底部弹窗、无遮罩**；点「标准 128K」→ 胶囊变「128K 标准音质」、三档行收起；点「更多」→ 音质磁贴 → 面板关闭且三档行在胶囊下方展开（当前标准档高亮）。验证结束把音质点回原「无损 FLAC」档。
- 状态：**已提交（本地 `b59db71`）/ 未 push / 未打 tag / 未发版**；未 bump 版本号，`pubspec.lock` 构建附带改动已还原。

**2026-11-23 续六十六（未发版）：关于页更新日志默认不展开**

- 触发：用户「关于里的更新日志，默认不要展开」。
- 改动（提交 `8e9c6ef`，1 文件 +1/−4）：`lib/ui/pages/about_page.dart` 的 `SliverList` 原先给第一项传 `initiallyExpanded: index == 0`（当前版本默认展开），改为不传，`_VersionCard` 的默认 `initiallyExpanded = false` 生效 → **所有版本卡片进入页面时均为收起状态**；点击仍可展开/收起（交互式功能未变）。
- MuMu 实机验证（固定横屏未改任何显示设置）：设置 → 应用 → 关于 → 更新日志，v2026.11.22 / v2026.11.21 两张卡片均显示右向箭头、下方无条目文字；点第一张后箭头转为向下并展示更新条目，展开功能正常。
- 状态：**已提交（本地 `8e9c6ef`）/ 未 push / 未打 tag / 未发版**；未 bump 版本号，构建脚本改写的 `pubspec.lock` 已还原。
- 插曲：验证途中在 App 冷启动约 7 秒时过早按返回键触发过一次 ANR（`九九音乐没有响应`），点「等待」+ `am force-stop` 后重启即恢复，与该 Dart 单行改动无因果关系，记录以免误判。

**2026-11-23 续六十五补正（未发版）：歌词淡入淡出改为「文字自身渐隐」，去掉矩形遮罩**

- 触发：用户看到续六十五实机效果后指出「歌词上下淡入淡出不是把歌词窗口做淡入淡出，修复一下」——上一版在绘制末尾用 `DST_OUT` 渐变矩形擦除，车机上露出了明显的上/下深色矩形色块，观感像「歌词窗口」在渐隐，而非文字渐隐。
- 改动（提交 `40c2ef7`，1 文件 +46/−55）：`CarLyricView.kt` 彻底移除 `drawEdgeFade()` / `invalidateEdgeFade()` / `fadeMaskPaint` / 上下两条 shader 及全部 `PorterDuff` / `DST_OUT` 代码；改为 `ensureFadeShaders()` 给 5 支文字画笔各挂一条覆盖**整个视图高度**的 `LinearGradient`（透明 → 原色 → 原色 → 透明，透明端用同 RGB、alpha=0 以避免黑边），`drawText` 按字形像素的 y 取 alpha，实现文字自身逐像素渐隐；**零矩形、零 `saveLayer`**，背景/封面渐变完全不受影响。缓存键 = `height|band|baseColor|activeColor|transBaseColor`，`setProgress()` 回到只刷当前行脏矩形。
- MuMu 实机验证（全程固定横屏 `accelerometer_rotation=0` + `user_rotation=1`，未改任何显示设置）：冷启动进车机全屏，歌词区上下边缘**矩形色块消失**，最上/最下行文字贴近边界处平滑淡出，背景保持连续封面渐变；点右上「…」复核「更多」面板仍为左侧滑入 2 列磁贴，未被牵连。
- 状态：**已提交（本地 `40c2ef7`）/ 未 push / 未打 tag / 未发版**；本轮未 bump 版本号，构建脚本引起的 `pubspec.lock` 改写已还原。

**2026-11-23 续六十五（未发版）：车机「更多」面板恢复左侧滑入 + 歌词视口上下边缘渐隐淡出**

- 触发：用户「车机全屏版的设置还是遵守左侧滑入弹窗是车机专属交互的设计；歌词最上和最下的文字，和边缘直接截断有点突兀，这里处理一下淡入淡出」。
- 澄清（AskUserQuestion）：①回退范围 = **仅「设置/更多」面板**，`showQueue()` 播放列表保持续六十四的底部弹窗（含每行收藏心形）；②形态 = **参考上游车机全屏的外观设计和功能**，不是「保留底部弹窗内容只换位置」。据此按 Flutter `showSongActionSheet` 的车机分支（`_buildCarActionDialogContent`）重做原生面板，而非简单 `git revert`。
- **改动清单**（提交 `6177b55`，3 文件 +202 / −178）：
  1. `CarPlayerActivity.showMoreSheet()`：从居中贴底 640dp 弹窗重写为车机专属左侧滑入——`scrim(0x80000000) > card(surface, 圆角 16=AppRadius.lg, elevation 12dp 投影, 320dp 宽, 贴左垂直居中, 外边距 24dp)`；头部 = 关闭 X（surfaceContainerHighest @50% 圆形底）+ 曲名(w900)/艺人；内容 = 2 列网格磁贴（列距 10dp、单枚高 = 宽 / 1.35 ≈ 103dp）、surfaceContainer 圆角 16 卡片、图标 22dp / 标题 12sp 粗体 / 副标题 9sp；`translationX = -320dp → 0`，280ms `PathInterpolator(0.215,0.61,0.355,1)` 对齐 `Curves.easeOutCubic`。
  2. 磁贴功能项沿用旧车机集合并补齐：倍速/音质/试听高潮/音效(条件)/下一首播放/定时/桌面歌词(条件)/歌词设置(条件)/歌词字号/详细信息/查看评论(条件)/添加到歌单(条件)，共 12 项；为避免功能回退，把续六十四底部弹窗头部的**分享**入口补成第 13 枚磁贴（沿用 `shareSong` 事件）。`buildSheetSongInfo()` / `sheetGridItem()` 随之删除。
  3. 新增 `res/drawable/ic_ms_close.xml`：Material `close_rounded` 标准 X。原 `ic_kg_close.xml` 实为向下箭头，直接复用会与 Flutter 车机弹窗的 X 不一致。
  4. `CarLyricView.kt`：正文绘制末尾 `drawEdgeFade(canvas)`——顶部/底部各一条 `LinearGradient` 矩形，以 `PorterDuff.Mode.DST_OUT` 按像素 alpha 反向擦除已画字形（边缘 src alpha=1 全擦、渐隐带外 alpha=0 不擦），得到真正的纵向逐像素渐隐；**零 `saveLayer`**，仅两条薄带额外混合。渐隐带 `max(paddingVerticalPx(), activePaint.textSize×0.6)`，默认等于 40dp 上下内边距，静止时首行/末行不被削弱；shader 按 height/band 缓存；`setProgress()` 的局部脏矩形额外 `invalidate` 上下两条薄带，滚动动画本就整块刷新。
- **MuMu 实机验证（全程固定横屏 `accelerometer_rotation=0` + `user_rotation=1`，未做任何 `wm size/density/rotation` 改动）**：
  - 车机模式临时打开后冷启动，`mCurrentFocus = .CarPlayerActivity`；点右上「…」→ 更多面板确实**从左侧滑入**，贴左竖居中、约屏宽 29%（320dp × 本机密度）、圆角卡片 + 阴影，头部为标准 X + 曲名「后来我再没打扰过你」/歌手「任夏」，2 列磁贴（倍速 1x / 音质 无损 / 试听高潮 / 音效 关闭 / 下一首播放 / 定时 不开启 / 桌面歌词 已关闭 / 歌词设置 100% …可滚动）。
  - 点「倍速播放」→ 底部选择面板正常（0.5x~3.0x，1.0x 带勾），`openSheet()` 等子菜单未受影响。
  - 点播放列表按钮 → **仍是居中贴底弹窗**、每行右侧心形收藏（首行实心红），确认按用户要求未回退。
  - 歌词视图上下边缘：放大截图确认最上/最下行贴近视口边界处逐像素淡出至消失，背景封面渐变未被擦除，硬截断感消除。
  - 验证结束已把 App 的车机模式**恢复为验证前的关闭状态**；`auto_fullscreen_on_start` 保持 ON；设备旋转/分辨率始终未变。
- 构建：`scripts/build-android.bat`（Temurin JDK17），`flutter analyze` 通过，APK 32,144,679 B；本轮**未 bump 版本号**（仍 2026.11.22 / 20287），构建脚本引起的 `pubspec.lock` 镜像 URL 改写已 `git restore` 还原。
- 状态：**已提交（本地 `6177b55`）/ 未 push / 未打 tag / 未发版**；真车机观感待用户评估。

**2026-11-23 续六十四（未发版）：新增「启动即进全屏播放」开关 + 车机全屏菜单对齐普通横屏底部弹窗**

- 触发：用户「在设置的个性化里增加一个选项开关，启动时自动进入全屏播放界面；车机全屏播放界面的播放列表，设置等弹出的菜单，改成和普通横屏界面一样的菜单，宽度占比等信息都要一样，同时功能都要一样」。
- 澄清（AskUserQuestion）：①参照界面 = **非车机模式的横屏**（即 `showModalBottomSheet` 的标准底部弹窗）；②功能对齐方向 = **以参照界面为准「补齐」车机全屏缺失的功能**（不是逐条删减）。
- **改动清单**（提交 `bfd30f2`，6 文件 +336 / −103）：
  1. `lib/controllers/theme_controller.dart`：新增键 `theme.auto_fullscreen_on_start`、字段/getter `autoFullscreenOnStart`、`load()` 读取、`setAutoFullscreenOnStart(bool)`。
  2. `lib/ui/pages/settings_page.dart`：个性化分区、`车机界面缩放` 之后插入开关「启动即进全屏播放」（副标题「打开 App 后自动进入全屏播放界面（车机模式下即直接进车机全屏）」）。
  3. `lib/ui/pages/app_shell.dart`：`_scheduleAutoOpenFullscreenPlayer()` / `_onPlayerChangedForAutoOpen()` / `_autoOpenFullscreenPlayer()`——开关开且已有当前歌曲则下一帧打开；冷启动时「恢复上次播放列表」是异步的，故监听 `PlayerController` 等歌曲就绪后再打开，**只自动打开一次**（`_autoOpenAttempted` 幂等）。
  4. `lib/services/car_player_service.dart`：`_queueList()` 每项补 `liked`；`handleMethodCall` 新增分支 `likeQueueIndex`（切收藏）、`shareSong`（复制分享信息到剪贴板）。
  5. `android/app/src/main/kotlin/com/hoilai/mm/music/CarPlayerActivity.kt`（核心，+332/−103）：新增 `sheetWidth()`（= min(屏宽, 640dp)）与 `sheetMaxHeight()`（= 9/16 屏高）两个通用约束；`showQueue()` 由「满宽 × 62% 屏高」改为与 Flutter 侧一致的居中贴底弹窗（宽 min(屏宽,640dp)、顶部 28dp 圆角、32×4 拖拽把手、每行补收藏心形按钮）；`showMoreSheet()` 由「左侧滑入 2 列网格卡片」重写为 `scrim(0x8A000000) > panel(surface, 顶部 28dp 圆角) > ScrollView > Padding(16,0,16,18)[ 歌曲信息行 + 8dp 间距 + card(surfaceContainer, 圆角 16){ 3 列网格 + Divider(indent16) + 列表行 + Divider(indent58) } ]`，panel 用 `measure/layout` 实现高度自适应并封顶 9/16 屏高、`gravity=BOTTOM|CENTER_HORIZONTAL`。网格项与 Flutter 侧 `_showMoreSheet` 对齐：倍速/音质/音效(条件)/试听高潮/定时播放/桌面歌词(条件)/下一首/歌词字号（车机独有，保留）；列表行为详细信息/查看评论(条件 canComment)/添加到歌单(条件 canAddToPlaylist)。新增辅助 `buildSheetSongInfo()` / `sheetGridItem()` / `sheetRow()` / `sheetDivider()` / `speedText()`。
  6. 新增资源 `android/app/src/main/res/drawable/ic_ms_share.xml`（分享图标）。
- **MuMu 实机验证（全程保持用户固定横屏 `accelerometer_rotation=0` + `user_rotation=1`，未改任何 `wm size/density/rotation`）**：
  - 车机模式 ON + 新开关 ON → `am force-stop` + `am start .MainActivity` 冷启动，`mCurrentFocus` 直接为 `com.hoilai.mm.music/.CarPlayerActivity`，首屏即车机全屏（全屏封面 + 歌词 + 大号控制），**开关生效**。
  - 车机模式 OFF + 新开关 ON → 冷启动进入 Flutter 全屏播放页（`app_shell` 的播放页覆盖层），开关在非车机模式同样生效。注：非车机横屏下播放页沿用竖屏翻页布局（`player_page.dart` 注释「横屏分栏布局是车机专属，普通横屏仍用竖屏的翻页布局」），故观感偏空，属**既有设计**，本次未改动。
  - 车机全屏菜单：队列面板为居中贴底弹窗、宽约 60%（= 640dp × 本机密度）、顶部圆角 + 拖拽把手、每行带收藏心形；点第一行心形变实心红、第二行仍描边 ⇒ 收藏切换与 Flutter 侧同步正常。更多面板为同规格底部弹窗，歌曲信息行（封面/歌名/歌手/分享）+ 3 列网格 + 列表行齐全；点分享弹 Toast「已复制歌曲分享信息到剪贴板」；点「添加到歌单」正常弹出歌单选择（默认收藏 0 首 / 我喜欢 67 首 / 我喜欢听 0 首）；倍速子菜单同为底部弹窗、1.0x 带选中勾。
  - 装包：`scripts/build-android.bat`（Temurin JDK17 + `--rerun-tasks`），覆盖安装后 `dumpsys package` = versionCode **20287** / versionName **2026.11.22**（本轮**未 bump 版本号**）。
  - 验证结束时已把设备恢复为用户原状：**车机模式 ON**、新开关保留 ON；旋转状态仍为 `accelerometer_rotation=0` / `user_rotation=1`。
- 状态：**已提交（本地 `bfd30f2`）/ 未 push / 未打 tag / 未发版**。

**2026-11-23 续六十三（已撤回）：车机模式「锁定横屏」的尝试——按用户要求撤回，代码不做改动**

- 触发：用户「勾选车机模式后，第一次打开软件，车机模式没有完全生效，进入车机全屏再返回才生效，修复一下」。
- 定位过程：`ThemeController.applyOrientations` 在车机模式下与 `isTablet` / `landscape_enabled` 走同一条分支——**四个方向全部放开**（只「允许」横屏，不锁定横屏）；而车机布局（`CarLeftPlayerPanel` + 顶栏）只在 `isLandscape && carModeEnabled` 时渲染。于是在「系统自动旋转关闭 + 竖屏锁定」的复现环境下冷启动会停在竖屏普通布局，必须进一次 `CarPlayerActivity`（manifest `sensorLandscape`）掰成横屏再返回才补生效。把车机分支单独改成只传 `landscapeLeft/landscapeRight`（提交 `cc61d92`）后，竖屏锁定冷启动确实首帧即为车机布局（实测 `mCurrentRotation` 提前转为 ROTATION_90，无竖屏闪现）。
- **用户判定该修改无意义并要求撤回**：其实际使用环境是 MuMu **固定横屏**（`accelerometer_rotation=0` + `user_rotation=1`），该环境下车机模式冷启动本来就正常；只有把模拟器改成竖屏锁定才会复现，**复现条件本身是验证时人为构造的**。已 `git revert cc61d92`（提交 `8d5a5e9`），`applyOrientations` 恢复原样，`update.md` 与本节的相关内容一并撤回；用户模拟器已复位为固定横屏。
- **纪律（重要，后续必须遵守）**：**不得为验证方便去改用户的 MuMu 模拟器设置**（`wm size` / `wm density` / `user_rotation` / `accelerometer_rotation`）及其横竖屏状态。用户的模拟器固定在横屏，验证就在该状态下做。确实需要竖屏/其它分辨率复现时，先向用户申请，不要自行切换；用完立即复位。
- 状态：**已撤回（本地提交 `8d5a5e9`）/ 未 push / 未发版**；源码功能内容与线上 20287 一致（不含本次尝试）。

**2026-11-22 续六十二（发版）：删除今日旧版重发 v2026.11.22+20287**
- 触发：用户「删除今天的版本，重新发新版」。本版在 20286 基础上收口续六十一（黑胶圆盘与歌名间距修复）；上文续六十一「未发版」标注以本节为准。
- 删除：旧 Release `454388195`（v2026.11.22+20286，资产 `jiujiu-music-2026.11.22-20286.apk`）+ 远端 `refs/tags/v2026.11.22`（annotated `9f438a2`）；本地 tag 此前已删。删除后 releases=0 / remote tags=0。
- 版本号：`pubspec.yaml` `2026.11.22+20286` → `+20287`，`lib/config/app_config.dart` 的 `appVersionCode` 同步 20287；versionName 仍 `2026.11.22`。提交 `0d8dab7`，连同续六十一 `341f9d0` 一起 push master（先 push 再建 tag，遵循 §6.2）。
- 重建：annotated tag object `2a034ed` → commit `0d8dab7`；Release id `454421392`，名称 `v2026.11.22+20287 · 黑胶圆盘间距修复`，正文 4383 字符（由 `update.md` 的 `## v2026.11.22` 段生成 + 重发说明，不依赖 tag message）；资产 `jiujiu-music-2026.11.22-20287.apk` 32,127,263 B，md5 `70677c008552913228c3ef2982068e78`，sha256 `d05370eb520c8645686d6628df6f06ba2029cfa2622f5068e948d5c1bab10579`。
- 验证：`aapt dump badging` 实证 versionCode 20287 / versionName 2026.11.22；`apksigner verify` 正式证书 SHA-256 `76a87e47…` 可覆盖安装；GitHub 资产 `digest` 与本地 sha256 完全一致；线上仅剩 1 个 Release 且为 latest、tag `v2026.11.22^{}` 指向 `0d8dab7`，master 与 origin 同步。构建 `scripts/build-android.bat`（pub get → analyze → assembleRelease 83.4s）exit 0。
- 沿用续六十两个坑并预先规避：发布载荷直接写字符串 `"make_latest":"true"`（布尔 true 会 422）；构建后立即 `git checkout -- pubspec.lock` 还原镜像 URL 改写，发版 diff 仅版本号两行。

**2026-11-22 续六十一（已随 20287 发布）：黑胶圆盘与歌名拉开间距（含超宽屏补偿）**
- 用户反馈：切到黑胶（圆盘）形态时「圆盘边缘会和歌名接触」，要求优化圆盘大小。
- 根因：黑胶是满圆（半径 = size/2），磁带本体却只占 View 宽 96%、上下留白；两者共用 `buildDisc(sizePx)` 的同一尺寸，黑胶底缘正好落在信息区文字顶（20286 实测 1280×720 间距 1px）。且超宽屏下 `sizePx` 由左栏高度决定、比 720P 大约 25%，盘心与歌名位置几乎不变，半径变大会让底缘进一步压住歌名。
- 实现（仅 `CarPlayerActivity.kt` 黑胶分支）：
  1. `val vinylSize = (sizePx * 0.84f).toInt()`：盘体 `makeVinylBitmap`、中心封面 `coverSize = vinylSize*0.585f`、静态光泽 `makeSheenBitmap` 三者统一改用该尺寸并在 `discGroup` 内居中；外层旋转组与 `infoCard` 宽度仍为 `sizePx`。`FrameLayout CENTER` 的中心与 childHeight 无关，同样的 bottomMargin 下亮弧仍精确贴合缩小后的盘缘，歌名框与磁带的等宽关系不变。
  2. `val vinylBottomMargin = dp(48f) + dp(16f)`：黑胶盘面与光泽层在共用 48dp 上移之外再抬 16dp，抵消超宽屏 `sizePx` 变大带来的底缘下探；磁带分支保持 48dp 不变。
- 参数取舍（同一设备逐版量化）：k=0.90 → 720P 仅 6px；k=0.84 → 720P 18px 但 1920×720 为 -2px（仍接触）；最终 k=0.84 + 16dp 补偿 → **720P 39px / 1920×720 22px**。固定缩放系数只在一种布局下成立，是续五十六复审教训的延续。
- 验证（MuMu 192.168.7.53:5555，1280×720 与 1920×720，正式签名 APK）：圆盘底/歌名顶像素量化如上；长按切磁带 / 切回黑胶、切歌刷新文字、音质三档胶囊、盘体旋转与中心封面均正常；磁带形态与歌名间距不受影响；logcat 无 FATAL；`wm size` 验完已 reset。最终交付 APK 重装后再做一次黑胶冒烟，间距与界面一致。
- 坑：① 换歌后背景变深时，用「列像素 max<45」判定黑胶边界会把深色背景一并算入，量化须换更严格阈值或按圆形边界取样；② `dumpsys activity top` 里的 `0,0-1280,720` 是 Launcher 窗口的 View 树，不代表 CarPlayerActivity 在超宽屏下的实际尺寸。
- 最终 APK 32,127,263 B / md5 `c78bb97969670af9edae205f66dcafb1` / sha256 `9ac189940e71170c2fd1e7ebe806d40d787dcd01b75d73ca4f82a012b0b338a8`；`aapt` 实证 versionCode 20286 / versionName 2026.11.22，`apksigner` 正式证书 SHA-256 `76a87e47…`。该 APK 为发版前验证版；源码已随续六十二的 20287 发布（versionCode 已递增为 20287）。

**2026-11-22 续六十（发版）：删除今日旧版重发 v2026.11.22+20286**
- 触发：用户「删除今天发布的版本，重新发新版」。本版把续五十三~续五十九共 7 项未发版改动一次性收口；上文各节「未发版」标注以本节为准。
- 删除：旧 Release `453901935`（v2026.11.22+20285，资产 `jiujiu-music-2026.11.22-20285.apk`）+ 远端 `refs/tags/v2026.11.22`（annotated `a6414d1`）+ 本地同名 tag；删除后 releases=0 / remote tags=0。
- 版本号：`pubspec.yaml` `2026.11.22+20285` → `+20286`，`lib/config/app_config.dart` 的 `appVersionCode` 同步 20286；`appVersion` 与 versionName 仍 `2026.11.22`。提交 `839d07f`，连同续五十三~五十九共 8 个本地提交 push master（先 push 再建 tag，遵循 §6.2）。
- 重建：annotated tag object `9f438a2` → commit `839d07f`；Release id `454388195`，名称 `v2026.11.22+20286 · 车机曲目铭牌与音质选择`，正文 4046 字符（由 `update.md` 的 `## v2026.11.22` 段生成 + 重发说明，不依赖 tag message）；资产 `jiujiu-music-2026.11.22-20286.apk` 32,126,947 B，md5 `394ade95d154eae4cd7b8896e74c0172`，sha256 `569f7cb9abc6ed180d8f2b3fcf6eca64530c7b91c42018a6effbf11f1f8bad3f`。
- 验证：`aapt dump badging` 实证 versionCode 20286 / versionName 2026.11.22；`apksigner verify` 正式证书 `CN=KA Music Release` / SHA-256 `76a87e47…` 可覆盖安装；GitHub 资产 `digest` 与本地 sha256 完全一致；线上仅剩 1 个 Release、tag `v2026.11.22^{}` 指向 `839d07f`，master 与 origin 同步。构建 `scripts/build-android.bat`（pub get → analyze → assembleRelease 93.8s）exit 0。
- 坑：① `POST /repos/{o}/{r}/releases` 的 `make_latest` 必须是字符串 `"true"`/`"false"`，传布尔 `true` 会 422 `For 'properties/make_latest', true is not a string`；② `flutter pub get` 走 `pub.flutter-io.cn` 镜像会把 `pubspec.lock` 里 125 个 hosted `url` 从 `pub.dev` 改写成镜像地址，发版前必须 `git checkout -- pubspec.lock` 还原，否则产生无意义 250 行 diff（§12 已强调 lock 不应被改写）。

**2026-11-22 续五十九（未发版）：歌名区去边框居中、音质按钮改单行**
- 用户反馈：「磁盘底下的歌名框不需要边框，内容全部居中对齐磁盘；音质按钮里面的文字不要换行，一行显示」。
- 实现（仅 `CarPlayerActivity.kt`）：
  1. `infoCard` 去掉 `background`（原半透明深色圆角底 + 1px 白描边），只保留 14dp / 10dp padding；`gravity` 由 `CENTER_VERTICAL` 改 `CENTER`，两个 TextView 的 LayoutParams 由 `MATCH_PARENT` 改 `WRAP_CONTENT`，短歌名收缩后由父容器居中、超长歌名仍撑满父宽继续跑马灯。宽度仍由 `buildDisc(sizePx)` 同步为盘面尺寸，文字块中心与磁带一致。
  2. `infoQualityBox` 由 `VERTICAL`（规格行 + 中文名行两行）改 `HORIZONTAL` 单行：顺序为规格 → 中文名 → 下拉箭头，删除 `badgeRow` 中间层与 `minimumWidth 66dp`；`infoQualityBadge` / `infoQualityLabel` 都补 `isSingleLine = true`，label 字号 9.5→10sp。`applyTrackQuality()` 的 RippleDrawable 圆角胶囊与档位配色不变。
- **验证**（MuMu 1280×720 @160dpi）：静态曲目歌名「你是我曾经拼了命爱过的人」、副标题「洋澜一」、音质胶囊「FLAC 无损音质 ⌄」三者中心 x≈281，与磁带中心 x≈284 对齐；无任何边框或底色；音质三档均一行显示（FLAC 无损音质 / 128K 标准音质 / 320K 高品音质），徽章区 RGB 金 `[66,58,42.8]` / 灰白 `[62.2,65.3,70.3]` / 蓝 `[40.3,56,79.7]`，恢复帧与初始帧一致；点按钮弹三档面板正常；超宽 1920×720 下居中与单行均保持、`dumpsys` bounds 同为 `154..620`；长按切黑胶再切回磁带正常；零崩溃。
- `flutter test -j 1` 首次偶发 `did not complete`（已知本机资源争抢），重跑 195 全绿；`flutter analyze` 14 项既有无新增、`git diff --check` 干净。
- 最终 APK md5 `69cdf01ec80396479822b68e912ebcd2`（32,126,767 B）；**未 push / 未发版**，随下次发版生效。

**2026-11-22 续五十八（未发版）：曲目铭牌与音质按钮分行，长歌名不再被遮住**
- 用户反馈：长歌名（如「你来一程我念一生 (深情版)」）被同行右侧的音质徽章挤占宽度而截断；要求「音质选择按钮单独放在最下面」「歌名外框居中和磁带对齐」。
- 实现（仅原生 `CarPlayerActivity.kt`）：
  1. `buildTrackInfoBar()` 由「水平卡片（歌名 | 音质徽章）」改为**垂直 stack**：歌名铭牌 `infoCard` 独占第一行（歌名 21sp 跑马灯 + 歌手·专辑），`infoQualityBox` 拆出为第二行、单独居中放在信息区最下面，两者间距 10dp。原 `textCol` 的 `weight=1f` 与徽章 `minimumWidth 66dp` 抢宽度的问题随之消失。
  2. 歌名框宽度不再用固定左右 margin，改为在 `buildDisc(sizePx)` 里同步为盘面 `sizePx`：同一数值直接赋给 `infoCard.layoutParams.width`，配合 `CENTER_HORIZONTAL` 与磁带同心、左右边界严格对齐；只在宽度变化时赋值，避免 relayout 循环。`leftFrame` 的 addView 去掉左右 38dp margin，只保留 `bottomMargin=48dp`，窄屏不溢出。
  3. 音质按钮功能不变（点击 → `showQualitySheet()` 三档），`applyTrackQuality()` 配色逻辑不变；`showMoreSheet()` 入口未动。
- **验证**（MuMu 1280×720 @160dpi）：`dumpsys activity top` 实测 `CarCassetteView` 与 `infoCard` bounds 同为 `53..446`（宽 393），中心一致；音质按钮 `207..292` 独立居中一行，未被底部裁切。12 字歌名「你是我曾经拼了命爱过的人」完整显示；超长歌名「后来我遇见的人都不如你 (对唱版)」跑马灯滚动显示完整（两帧文字位移实证），不再被按钮遮挡。超宽 1920×720 下两者 bounds 同为 `154..620`（宽 466）动态同步、长歌名完整显示，已 `wm size reset` 恢复。
- 音质三档联动复测（FLAC 金 → 128K 灰白 → 恢复 FLAC 金，徽章区 RGB `[68.6,60.9,46.6]` / `[65.4,68.5,73.8]` / 恢复一致）；长按切黑胶再切回磁带、`infoCard` bounds 保持；「更多 → 音质」面板正常；零崩溃。`flutter test -j 1` 195 全绿、`flutter analyze` 14 项既有无新增、`git diff --check` 干净。
- 最终 APK md5 `27f61692d3bb14f52462e71ad86f69c3`（32,126,511 B）；**未 push / 未发版**，随下次发版生效。

**2026-11-22 续五十七（未发版）：车机全屏音质徽章改成可直接点的选择按钮**
- 用户要求：「车机全屏点音质按钮可以选择不同音质」。此前铭牌上的音质徽章只是显示，切换必须绕「更多 → 音质」磁贴。
- 实现（仅原生 `CarPlayerActivity.kt`）：
  1. `infoQualityBox` 设为可点击 / 可聚焦，加 `contentDescription="切换音质"`，`setOnClickListener { showQualitySheet() }`；徽章与 `discWrap` 是同层兄弟 View，点击命中徽章不会传到盘面手势，长按切换 / 滑动切歌不受影响（实机已验证）。
  2. 视觉上明确「这是按钮」：规格行右侧加下拉箭头（`ic_kg_chevron_left` 旋转 -90°，11dp，随档位着色）；背景改为 `RippleDrawable`（圆角底色 + 提亮描边 + mask 限定水波纹范围），档位配色逻辑不变。新增字段 `infoQualityArrow`。
  3. 把原内联在 `showMoreSheet()` 音质磁贴里的三档 `openSheet(...)` 抽成 `showQualitySheet()`（标准 128K / 高品 320K / 无损 FLAC，选中态取 `qualityIndex`）；徽章与「更多」磁贴都调用它，避免两套逻辑。行点击仍走 `closeSheet() → sendEvent("setQuality")`，Flutter 重载后回推 meta，`onMeta → applyTrackQuality()` 刷新徽章。
- **验证**（MuMu 1280×720 @160dpi）：点徽章直接弹出「切换音质」面板，三档齐全、无损带勾选、副标题正确；逐档切换徽章即时变色（`FLAC` 金 → `128K` 灰白 → `320K` 蓝 → 恢复 `FLAC` 金），像素量化徽章区 RGB 分别约 `[71,60,45]` / `[68,68,74]` / `[45,58,85]`，恢复帧与初始帧 md5 完全一致；再次打开面板勾选态跟着变为标准 → 选中态实时正确；从「更多 → 音质」弹出的面板与直接点徽章的截图 md5 完全相同（`fc22d898…`），两入口一致；长按切黑胶再切回磁带正常、徽章带箭头始终显示；零崩溃。`flutter test -j 1` 195 全绿、`flutter analyze` 14 项既有无新增、`git diff --check` 干净。
- 最终 APK md5 `4134fc8f3b2d682326e039609911c479`（32,126,343 B）；**未 push / 未发版**，随下次发版生效。update.md 已补记。
- 注：全量 `flutter test` 默认并发仍会偶发随机 `did not complete`（复审时已定位为并发资源争抢），统一用 `-j 1` 复验即可。

**2026-11-22 续五十六（未发版）：曲目铭牌排版调整 + 顶栏测量问题修复**
- 用户要求：「上方的歌曲信息可以不用重复显示了；同时把下面的歌名框连同磁盘显示区都往上放一点，现在看起来放太下面了，歌名的字体可以再大一些，整个框的宽度再减短一些」。
- 实现（仅原生 `CarPlayerActivity.kt`）：
  1. 顶栏删掉 `headerTitle/headerArtist` 两行歌名/歌手，只留返回 / 收藏 / 更多；右栏那两个从未 addView 的 `titleText/artistText` 一并清理。曲目文字改存 `currentTitle/currentArtist` 字段，供「更多」面板标题复用（面板标题仍显示歌名+歌手，实机已验证正常）。
  2. 磁带与铭牌同步上移（**复审后修正，见下方复审段**）：给 `buildDisc()` 里盘面子 View 的 `FrameLayout.LayoutParams` 和铭牌 LP 都加 `bottomMargin = 48dp`，**左栏容器尺寸完全不变**。`FrameLayout` 的 `CENTER_VERTICAL` 居中计算会减去 `bottomMargin`，盘面整体上移该值（不是 margin/2），与铭牌同量、两者间距保持不变。实机：磁带 y 253→200、铭牌 y 605→545。
  3. 铭牌宽度缩短并居中：`FrameLayout` 参数由 `MATCH_PARENT + Gravity.BOTTOM` 改为 `MATCH_PARENT + BOTTOM|CENTER_HORIZONTAL`，左右各 `38dp` margin。实机宽度 502→414px，中心与磁带对齐。
  4. 歌名字号 17→21sp（副标题 12sp、音质徽章不变）。
- **踩坑（重要）：去掉顶栏歌名后，用带 weight 的空 View 撑开左右按钮，导致整个 bodyRow 被挤成 0 高**。
  - 现象：截图只剩顶栏三个按钮且垂直居中，磁带 / 歌词 / 进度条 / 控制行全部消失；`dumpsys activity top` 显示 header `27,11-1246,679`（高 668）、bodyRow `27,690-1246,690`（高 0）、`CarCassetteView` 节点不存在。
  - 根因：header 原本是 `lpMatchWrap()`（MATCH_PARENT × WRAP_CONTENT），高度靠内部 44dp 按钮撑出来；换成「空 View + weight=1f / WRAP_CONTENT 高」后，该占位在 LinearLayout 测量中被拉伸到父容器可用高度，header 吃掉几乎整屏，weight=1 的 bodyRow 只剩 0。
  - 修复：`content.addView(header, LinearLayout.LayoutParams(MATCH_PARENT, dp(44f)))` 把顶栏高度钉死为按钮高度。改用固定高度后顶栏仍 50px、bodyRow 恢复 607px、磁带与歌词全部回来。**结论：横向 LinearLayout 里用「空 View + weight」占位时，父容器高度必须显式钉死。**
- **复审（同日）发现并修掉一个真实回归风险**：初版用「`leftFrame` 加 `bottomMargin=48dp` 缩小容器高度」实现上移，隐含假设「左栏宽度是短边」。但 `applyUiScale()` 会按「短边逻辑尺寸/720dp」自动归一，**超宽车机屏（1920×720 等）经归一后左栏高度会成为短边**；此时缩小容器高度会连带把 `min(w,h)` 变小，磁带被算小约 9%。
  - 修正：移除容器 bottomMargin，改为只给盘面子 View（`cassette` / `discGroup` / `conicSheen` 三处 `FrameLayout.LayoutParams`）和铭牌 LP 各加 `bottomMargin=48dp`。容器尺寸完全不动，盘面尺寸在任何屏幕比例下都不变；且盘面与铭牌同量上移、间距保持不变，比初版（盘面只上移一半、间隙被压缩）更稳。
  - 另修正初版注释的事实错误：`FrameLayout` 的 `CENTER_VERTICAL` 居中计算是 `center + topMargin - bottomMargin`，上移量为 **bottomMargin 全额**，不是 `margin/2`。
  - 超宽屏实测（`wm size 1920x720`，验完 `wm size reset` 恢复）：`dumpsys activity top` 显示 leftFrame / discWrap 均为完整 `780×607`（未被压缩）、`CarCassetteView 477×477` 未被算小；铭牌 `43,472-737,552` 与盘面贴图不重叠、无溢出、磁带完整。旧方案在此分辨率下盘面会缩到约 434px。
  - 复测其它形态：长按切黑胶→圆盘完整上移、铭牌仍在且无遮挡，再长按切回磁带正常；点下一曲→铭牌文字即时刷新为「算了吧 放过你放过我 / 小何」，音质徽章保持；`flutter test -j 1` 195 全绿、`flutter analyze` 14 项既有无新增、`git diff --check` 干净。
  - 测试环境note：全量 `flutter test`（默认并发）在本次复审中连续 3 次随机报不同文件的 `loading ... / did not complete`（`scroll_to_top_button_test.dart`、`search_suggest_test.dart`），单独跑该文件全绿、`-j 1` 单并发跑全量 195 全绿 → 是本机 MuMu/Gradle 守护进程占用下的并发资源争抢，**不是代码回归**。以后遇此先 `-j 1` 复验，别误判为改动破坏。
  - **通用教训**：凡是「上移/留白」需求，不要通过缩小承载自适应尺寸计算的容器来实现；只改子 View 的 margin/gravity，容器测量尺寸保持恒定，才能兼容不同屏幕比例与密度归一。
- **验证**（MuMu 1280×720 @160dpi 基准）：顶栏已无重复歌名；磁带 396×396 完整、上移约 48px 且尺寸未变；铭牌 x 74..488 / y 545..620，歌名 21sp 清晰，与磁带间隙约 105px、无遮挡无裁切；「更多」面板标题「独角戏 / 许茹芸」正常；音质三档联动复测（FLAC 金 → 128K 灰白 → 恢复 FLAC 金）通过；零崩溃。
- 最终 APK md5 `6f96812f43efb26afeee50011f8bbc10`（32,126,131 B）；**未 push / 未发版**，随下次发版生效。update.md 已补记复审修正。
- 备注：歌词区首行「独角戏 - 许茹芸 (Valen Hsu)」是 LRC 文件自带的曲目元数据行，属于歌词数据而非 UI 歌曲信息控件，本次未改动；若也要隐藏需改 `CarLyricView` 的歌词过滤逻辑。

**2026-11-22 续五十五（未发版）：磁带机下方新增曲目铭牌（歌名/歌手·专辑/当前音质）**
- 用户要求：「尝试在磁带机下方显示歌曲名等信息，还有当前的音质」。
- 实现（原生 `CarPlayerActivity.kt` + Dart `car_player_service.dart`）：
  1. 左栏改为 `leftFrame`(FrameLayout)：`discWrap` 仍是全宽全高（尺寸语义与旧版完全一致，0.786 黄金比例不变），曲目铭牌作为同层 `Gravity.BOTTOM` 叠层贴底叠加，**不参与 discWrap 测量**。
  2. 铭牌 = 半透明深色圆角卡片，左侧歌名 17sp 粗体跑马灯 + 歌手·专辑 12sp（专辑名与歌名相同时省略、避免重复），右侧音质徽章两行（规格大字 + 中文名小字）；按档位配色：标准 128K 灰白 / 高品 320K 蓝 / 无损 FLAC 金。
  3. Dart `_metaMap` 补 `'audioQualityBadge': p.audioQuality.badge`；原生 `onMeta` 读 album/badge 后 `applyTrackQuality()` 刷新徽章文字与配色。`audioQuality.index` 本就在 `_metaSig` 内，切歌/切音质即时重推。
- **顺带修复一个此前潜藏的严重问题：冷启动直接进车机全屏时磁带盘面全空白**。
  - 排查链：截图量化左侧 std 仅 14（纯渐变）→ `buildDisc` 日志确认执行、`child=1` → `dumpsys activity top` 显示 `CarCassetteView 0,0-0,0` → `onDraw` 日志一条都没有 → aapt2 证实 45 张贴图资源与资源名都在（R8 只是把文件名混淆成 `res/Av.png` 等，不是资源被裁）。
  - 根因：`OnLayoutChangeListener` 回调发生在**布局遍历内部**，此时 `buildDisc()` 里 `addView` 的新子 View 不会被本轮 measure/layout，尺寸停在 0，`onDraw` 永不执行；而 `lastDiscSize` 守卫让后续调用直接跳过，再无补救机会。我最初加铭牌时改用「垂直 LinearLayout + weight」放大了时序差异，才让这个老问题稳定复现。
  - 修复：把 listener 里的构建改为 `discWrap.post { ensureDiscBuilt() }`（排到遍历之后），抽出 `ensureDiscBuilt()` 复用；另外加 `root.post` 首帧兜底 + `onWindowFocusChanged(hasFocus)` 焦点兜底（该时机 View 宽高可靠），三处统一 post。
- **验证**（MuMu 1280×720 @160dpi）：磁带完整显示（396×396）、铭牌贴底不遮挡不裁切、歌名「独角戏」/「许茹芸 · 好歌茹芸」/ FLAC 金色徽章正确；「更多→音质」切标准→徽章变 `128K 标准音质` 灰白、切高品→`320K 高品音质` 蓝、恢复无损→`FLAC` 金，三档实时联动通过；零崩溃。`flutter test` 195 全绿、`flutter analyze` 14 项既有提示无新增、`git diff --check` 干净。
- 最终 APK md5 `90ad496a63606033994886a917a080ac`（32,125,851 B）；提交 `1d9f111`（**未 push / 未发版**，随下次发版生效）。update.md 已补记。
- 坑：① `minWidth` 在 Kotlin 里是 `minimumWidth`，写错会编译失败；② `adb shell uiautomator dump /sdcard/x.xml` 在 Git Bash 会被 MSYS 路径转换成 Windows 路径，须加 `MSYS_NO_PATHCONV=1`；③ 冷启动后 `user_rotation` 会回到 0，需重新强制横屏；④ 连续两次 `input tap` 间隔太短时第二次会打在转场中间态，须分两次执行；⑤ `dumpsys activity top` 会同时 dump 其它 App（酷我车机版）的层级，要按 `DecorView ... [CarPlayerActivity]` 定位段；⑥ R8 资源名混淆后按 `cassette6` 在 APK 文件名里 grep 不到是正常的，要用 `aapt2 dump resources` 查资源名。

**2026-11-22 续五十四（未发版）：修复设置里两个外观开关在车机全屏无效**
- 用户反馈：「歌词非高亮行高斯模糊」「液态玻璃动效」两个设置项，在车机全屏上开关没起作用。
- 根因：车机全屏是独立原生 Activity。`lyricBlurEnabled` 已在 `_metaMap` 下发，但原生 `onMeta` 完全没读；`liquidGlassEnabled` 连下发都没有；原生也没有任何对应渲染 → 两个开关只在 Flutter 侧生效。
- 链路打通（三层）：
  1. Dart `car_player_service.dart`：补 `'liquidGlassEnabled'`；两个开关纳入 `_metaSig`；`open()` 加 `ThemeController.instance.addListener(_onThemeChanged)`、`close()` 移除，车机全屏活跃时切开关即时 `_pushMeta()`（ThemeController 不走 PlayerController listener）。
  2. 原生 `onMeta` 读两值 → `applyLyricBlur` / `applyLiquidGlass` 落 `car_player_prefs` 并即时应用；`onCreate` 先读落盘值建 UI，首帧不闪。
  3. 渲染：`CarLyricView.setLyricBlurEnabled()` 按 `abs(i-activeIndex)` 递增 `BlurMaskFilter`（1.4dp/行、上限 6dp，对齐 Dart blurred_lyric_view），高亮行不模糊；开启时 `LAYER_TYPE_SOFTWARE` 保证 MaskFilter 生效，关闭回 `LAYER_TYPE_NONE`。`CarPlayerActivity.AuroraDrawable` 双 RadialGradient 极光（顶部 0x2E4A90FF / 右下 0x1E8A63FF），静态 Drawable 不占 vsync，关闭 `GONE`。
- 验证（MuMu 1280×720 @160dpi 真实 720P）：双开→非高亮行虚化+蓝紫极光；仅关模糊→歌词锐利、极光仍在；双关→极光消失；双开回归通过。背景量化：A/B（极光开）像素完全一致，C（关）左上蓝通道 79.0→50.1、右中 50.2→35.2，证明两开关独立可控。flutter test 195 全绿。
- 取舍：歌词模糊开启需软件渲染层，弱车机可能掉帧——与设置副标题「若卡顿建议关闭」一致；关闭态零额外开销。
- APK md5 `20b2b099f3d15e64b469f8a61f031ede`，提交 `ae153dd` push master（未发版，随下次发版生效）。
- 坑：720P 设置页两个开关坐标随滚动变化，Flutter 语义树把整页合并成一个 content-desc，uiautomator 无法精确定位 Switch，须按截图实测定（模糊开关约 (1208,275)，液态玻璃约 (1208,414)）。

**2026-11-22 续五十三（未发版）：720P 车机歌词字号微调加大**
- 用户反馈 v2026.11.22 调小过头，720P 上车机全屏歌词偏小，要求"稍微加大一点"。
- 方案：**只动基准字号，不动档位体系**。`applyLyricScale` 与 `CarPlayerService._styles()` 基准 48/34/20/20 → 52/37/22/21（约 +8%）；LYRIC_SCALES=[0.58,0.68,0.78,0.88,1.02]、STD=0.68、v3 迁移标志、百分比显示 85/100/114/129/150 全部不变 → 用户已落盘档位零影响，无需新迁移。
- 标准档高亮行 48×0.68=32.6sp → 52×0.68=35.4sp；非当前行 23.1→25.2sp，译文 13.6→15.0sp，行距 13.6→14.3dp。
- 验证（MuMu 1280×720 @160dpi 真实 720P 环境）：调整前/后同条件截歌词区，高亮行近白文字像素高度 51→56px（+10%），无重叠、无裁切、留白收敛协调；标准档面板语义不变。
- APK md5 `3cc734435372c9f2c625524449625363`，提交 `53331af` push master（未发版，随下次发版生效；20285 Release 不含此调整）。
- 坑：720P 下左侧车机面板入口坐标变为 (190,300)，旧 (196,427) 是 1920×1080 坐标；Flutter 自绘面板无 uiautomator 语义节点，须按截图实测定。

**2026-11-22 续五十二（发版）：仓库历史版本全清重发 v2026.11.22+20285**
- 应用户要求删除仓库全部 10 个旧 Release（v2026.10.10~v2026.11.22）与全部远端/本地 tags，单版本重开。
- 新 Release id 453901935，tag v2026.11.22（轻量 tag，3904689），资产 `jiujiu-music-2026.11.22-20285.apk` 32,120,575B，md5 `6854a2be080107213e618fe36afaceb3`。flutter test 195 全绿；MuMu 冒烟（versionCode 20285 / 磁带默认形态 / 歌词按钮正常）通过。
- update.md 补录「默认磁带」条目；关于页日志保留 2026.11.21+（上轮清理随本版生效）。

**2026-11-22 续四十九（发版）：删除今日旧版重发 v2026.11.22（versionCode 20284）+ 车机自动识别**
- 删除旧 Release（id 453846578）与远端 tag，重发并入今日全部修复（滑块光晕/横屏底部裁切/歌词 v3 组/按钮缩小）。
- 车机自动识别：`isAutomotiveDevice()` 三重判据（FEATURE_AUTOMOTIVE / android.hardware.type.car / uiMode==UI_MODE_TYPE_CAR），首次安装检测到车机自动勾选车机模式，手动选择永不覆盖；模拟器（非车机）默认关闭验证通过。
- Release id 453894009，资产 `jiujiu-music-2026.11.22-20284.apk` 32,125,767B，md5 `91139720d434abcaeb1c586da2d532aa`；flutter test 195 全绿；提交 `4987e00`。
- 坑：验证 first-install 用了 pm clear，MuMu 登录态丢失需重登。

**2026-11-22 续四十八（未发版）：车机歌词字号二次调小（新标准 0.68）+ 控制按钮组缩小**
- 用户反馈标准字号仍偏大，按整体设计再调小；界面上几个按钮也偏大。
- 歌词 v3 组：`LYRIC_SCALES=[0.58,0.68,0.78,0.88,1.02]`、`LYRIC_SCALE_STD=0.68`（active 48×0.68=32.6sp / inactive 23.1sp / 译文 13.6sp / 行距 13.6dp），档位百分比显示相对新标准（85/100/114/129/150%）。一次性迁移 v3：已存档位 ×0.85 吸附（旧 0.80→0.68 标准）；**全新安装直接落标准档**（用 `prefs.contains()` 判定，不能沿用"默认 1.0 再乘系数"逻辑，否则新装会吸附到 0.88）。
- 控制行按钮缩小约 15%：播放 96→80dp（pad 12→10）、前/后曲 72→60dp（icon 54→44）、循环/队列 56→48dp（icon 34→28）、键间距 24→20dp；头部 44dp 圆钮为标准触控尺寸，未动。
- 验证（MuMu 1920×1080）：车机全屏歌词收敛协调、按钮比例合适；更多面板"歌词字号"磁贴自动迁移显示 100%，档位弹窗五档（小85/标准100✓/较大114/大129/超大150）正确；无 FATAL。
- APK 30.6MB md5 `0e4806d6d700cfd224629280c3706248`。提交 `6a70708` push master，未发版。

**2026-11-22 续四十七（未发版）：车机滑块残裁+按压光晕、横屏播放页底部控制行被裁**
- 用户三反馈：① 车机全屏进度条两端圆仍被裁一部分（上轮 4dp padding 不足）；② 点击滑块要像普通横屏进度条一样有光晕；③ 普通全屏播放器横屏时底部按键被裁（截图：播放大按钮下半被切、圆点残缺）。
- ①② 修复：`kg_seek_thumb.xml` 由纯白 oval 改 **RippleDrawable**（8dp 白圆核心 + 8dp inset → 24dp 光晕域 + oval mask）；`CarPlayerActivity` thumbOffset 与 padding 统一为 12dp（=光晕域半径）。根因：旧 offset 5dp > padding 4dp → 0% 时滑块左缘越界 1dp 仍被裁；且 24dp 域让低进度进度条圆角端帽完全藏于滑块下（frac<3% 不可见），消除"半圆残块"观感。按压时 Ripple 从触点扩散出 24dp 圆形光晕（#4DFFFFFF），观感对齐 Flutter 滑块。高潮圆点定位基准 paddingLeft 自动跟随（12dp）。
- ③ 修复：`player_page.dart` `_PosterPlayerPageState` compact 分支（视口高 460~620dp，横屏常见）原用固定尺寸封面（Spacer+AspectRatio）→ Column 溢出 → PageView 把底部 `_Progress`/`_Controls` 裁掉。改为 **Expanded+Center+FittedBox(scaleDown)** 弹性封面（与 tiny<460 分支同策略），竖屏 ≥620dp 外观不变。
- 验证（MuMu 1920×1080）：车机全屏 0% 滑块完整无残块 ✓、99.5% 完整 ✓、按住滑块出现圆形光晕 ✓；横屏播放页控制行五键 + 页面圆点完整 ✓、封面弹性缩放协调 ✓；竖屏播放页回归正常 ✓。无 FATAL。
- APK 30.6MB md5 `edd2aa3e130f6926378c71c9374cdf66`。提交 `7c721ce` push master，未发版。
- 坑：MuMu 上酷我车机版会抢前台，验证前先 `dumpsys activity activities` 确认前台包名；横屏播放页入口 = 竖屏迷你球 (590,1868) → user_rotation 1。

**2026-11-22 续四十六（v2026.11.22 发版后追加，未发版）：车机全屏进度条两端滑块被裁一半修复**
- 用户截图反馈进度条 0% 与 100% 时白色圆形滑块各被裁掉一半。
- 根因：SeekBar 左右 padding=0，8dp 圆滑块在两端时圆心正好落在视图边缘，半圆被父容器裁掉。
- 修复（CarPlayerActivity）：seek 初始化 `setPadding(4dp, 8dp, 4dp, 8dp)`（左右 = 滑块半径，轨道随内缩、两端与滑块圆心对齐）；`positionClimaxDot` 高潮圆点定位基准由 `thumbOffset`（竖直向偏移，本就不对）改为 `seek.paddingLeft`，与滑块行程一致。
- 验证（MuMu 1920×1080）：车机模式 → 播放球进原生全屏，拖滑块至 0%（00:00）与 100%（05:01）两端圆均完整显示✓；无 FATAL。
- APK 30.6MB md5 `29b2ca79f6a23e4fc05f51baeabef6f4`。提交 `893f694` push master，未发版。

**2026-11-22 续四十五（v2026.11.22 发版后追加，未发版）：车机歌词字号整体调小——旧 80% 成为新标准**
- 用户反馈车机全屏歌词标准字号太大，要求以现在 80% 为标准、前后选项比例相应调整。
- 改动（CarPlayerActivity）：LYRIC_SCALES 整组 ×0.8 → `[0.68, 0.80, 0.92, 1.04, 1.20]`，新标准 0.80（活动行 48→38.4sp），比例结构 85/100/115/130/150 保留；面板/磁贴百分比改为相对新标准显示（标准=100%）；新增一次性迁移标志 `lyric_scale_v2_migrated`——旧偏好（含默认 1.0）×0.8 后吸附落盘，用户旧选择意图按比例保留；onOpen 叠加档位去掉 `==1.0` 跳过判据（新标准非 1.0，恒应用）。
- 验证（1920×1080）：迁移后磁贴副标题 85%（旧「小」0.85→0.68）；档位面板五档 85/100/115/130/150、选中高亮正确；切「标准」后当前行字号 38.4sp 协调适中；无 FATAL；MuMu 旋转设置已还原。
- APK 30.6MB md5 `2123ed8849ed764bf44e82e84271372b`。未提交、未发版。

**2026-11-22 续四十三（实验功能迭代，未发版）：磁带盘面黄金尺寸放大**
- 用户要求左侧磁带稍大并计算黄金尺寸。推导：盘面面积 : 周围留白面积 = φ : 1（面积域黄金分割）⇒ S = min(w,h)·√(φ/(1+φ)) = √0.618 ≈ **0.786**（原 0.72，+9%）；上限 352→400dp 同步放宽防横屏钳制（CarPlayerActivity discWrap 布局监听）。
- 验证（1920×1080）：磁带宽 528px(27.5% 屏宽) → 576px(30.0%)，放大比 1.091 与理论 1.092 吻合；盘面留白协调、无溢出重叠；无 FATAL。
- APK 30.6MB md5 `74068e434cc5647d9a2d61405be6ef1d`，install -r Success。未提交、未发版。

**2026-11-22 续四十二（实验功能迭代，未发版）：盘面形态切换改为长按触发**
- 用户反馈单击磁带/黑胶盘面即切换形态易误触。改动：`CarPlayerActivity.buildDisc()` 的 `discGesture` 由 `onSingleTapUp` 改为 `onLongPress`（GestureDetector 默认 ~500ms 阈值），单击不再切换、左右滑动切歌逻辑不变；持久化与重建逻辑原样保留。
- 验证（MuMu 1080×1920 竖屏，《他真的对你好吗》）：短按盘面形态不变✓；长按 900ms 磁带→黑胶✓；再长按黑胶→磁带✓；无 FATAL。
- APK 30.6MB md5 `3b1f464f96e624a31764b8b518231c9b`，`adb install -r` Success。未提交、未发版。

**2026-11-22 续四十一（实验功能迭代，未发版）：真实感统一修复——左盘白线 / 右盘花瓣纹 / 刻度还原原图**

- 触发：用户「左边磁带里还是有轻微的白线混在磁带里，右边磁带还是不平整越往后越明显（99% 非常明显）；中间视窗塑料上原本有的刻度，参考原图修复」。
- 根因（对照 ref4.jpg 原图实测）：
  1. 左盘"白线"、右盘满卷"花瓣纹" = reel 贴图照片风纹的**方位向亮瓣**过强（续四十的 +18 钳制只砍了极端点，中频亮纹仍在）；
  2. 窗内**两套刻度重影**：body 底图窗内烤着原图刻度痕（x400-572），marks 层又画了一套错位的（x395-481）；
  3. 层序认知纠正：原图中刻度**叠在磁带之上**（照片里两条刻度直接落在带包上——刻度印在窗面前侧塑料），续四十把 marks 移到磁带下层违背了原图。
- 修复（`fix_realness.py` 新脚本）：
  1. reel_l/reel_r 方位向低通平滑：极坐标展开沿角度 σ≈24° 高斯，blend 0.85，保留低频宽弧带 + 径向渐变 + σ1.5 细颗粒——白线/花瓣纹消除，质感贴近原图柔和风纹；
  2. body 窗内残留刻度清除（局部中值背景替换，y262-308 带）；
  3. marks 重生成：6 条按原图实测 x414/442/485/512/535/560、y276-299、宽2-5、高12-22，白灰 (212,208,198)，alpha 比例于原图亮度超出（115~235），画在卷盘**上层**（onDraw 层序还原：body→卷盘→月牙环→齿轮→**marks**→frame）。
- 实机验证（MuMu 1920×1080）：中段左盘柔和弧纹无白线、6 条刻度 2 条叠带上与原图一致、无重影 ✓；p≈82%（rr≈176，此前坑洼区）右盘平整无花瓣纹 ✓；无 FATAL。
- 构建：APK 30.6MB **md5 `eedb00a75d015611c79327190c1bc5fe`**，install -r Success。
- 状态：**未提交 / 未 push / 未打 tag / 未发版**。

**2026-11-22 续四十（实验功能迭代，未发版）：左盘白点消除 + 右盘满卷坑洼修复**

- 触发：用户「视窗中左边磁带里有多余的白点处理一下，右边的磁带在快满的时候变得坑坑洼洼不整齐」。
- 根因一（左盘白点）：`onDraw` 把 marks 刻度层画在卷盘**之上**，而真实磁带刻度片印在带窗后侧、磁带之下——左盘带包盖住刻度区（p 小时 rl≈188，盖住 368-472 设计区）时白刻度浮在棕带上。修复：marks 层移到 clipRect 内、`drawReels` 之前（物理层序：刻度→带包→月牙环→齿轮→窗框）。
- 根因二（右盘满卷坑洼）：`cassette6_reel_r.png` 照片里棕色带卷实际只到 ~172 设计半径，**180-188 是纯黑底（lum≈3）+ 撕裂毛边**，裁剪圆接近 R_FULL=188 时全部露出。左盘外带也有 alpha 羽化不齐。
- 修复（`gen_reels.py` 新脚本，reel_l/reel_r 同治）：① r≥174d 按同方位角取 r≈171d 棕色风纹向外延展，径向压暗 20%，alpha 填实 255（纹理连续、任何裁剪半径都是整齐圆边）；② 168-174d 线性过渡；③ r 80-168d 亮斑钳制（逐半径逐通道中位数+18 上限，只砍异常亮点保留风纹）。之后 `gen_ladder.py` 重生成 t1-t4。
- 实机验证（MuMu 1920×1080）：p≈10% 左盘棕带上无白刻度（刻度只在中间空隙可见）✓；p≈98% 右盘满卷边缘为平滑圆弧，无黑斑/毛边/缺口 ✓；无 FATAL。
- 构建：APK 30.3MB **md5 `628acd6cf2379fd5c2a6596a4e85b831`**，install -r Success。
- 状态：**未提交 / 未 push / 未打 tag / 未发版**。

**2026-11-21 续三十九（实验功能迭代，未发版）：卷盘旋转方向修正——顺时针改逆时针**

- 触发：用户「磁盘转轴的方向反了，磁带从左边到右边，现实中转轴应该是逆时针方向才对」。
- 物理：真实磁带走带沿窗口底部从左卷（供带）到右卷（收带），两轴带面在底部均随磁带向右移动 ⇒ **两轴同向、均为逆时针**（俯视正反面观察）。
- 修复（`CarCassetteView.kt`）：旋转角 `angle = (positionMs/1000f)·45f` 取负——Android Canvas 正角度=屏幕顺时针，取负即逆时针；带包纹理、白月牙环、齿轮共用同一角度，一次取反全部翻转。
- 实机验证（MuMu 1920×1080 横屏，连拍 6 帧毫秒时间戳 + 齿轮齿槽环带（径向 24-52 设计px，黑白高对比无静态干扰）逐帧圆周互相关，φ 约定经「视觉 CCW+20°⇒shift=−20°」自校准）：
  - 5 组帧对中 3 组干净测得 **shift −12°/−14°/−12°（Δt≈0.28s）**，与理论 45°/s×0.28s=12.6° 吻合，符号=逆时针 ✓（另 2 组为 mod-60 对称周期的别名噪声，±10° 附近，不影响判读）；
  - 此前用大环带（含静态边框）与长间隔（90°>6 齿对称周期 60°）的两次测量均不可判读，最终方案见 `v12_seq_*.png` 序列分析流程。
- 附注：验证期间 MuMu 被切到竖屏 1080×1920（adb 无法强转横屏），已 `wm size reset` + 恢复自动旋转，横屏回来后完成验证；Override density 160 保持原状。
- 构建：`flutter build apk --release --no-pub` 成功；install -r Success。APK 30.3MB **md5 `1da477ef1402922a60acdece3df78fc6`**。
- 状态：**未提交 / 未 push / 未打 tag / 未发版**。

**2026-11-21 续三十八（实验功能迭代，未发版）：车机界面缩放打通原生全屏 + 高分屏自动密度归一**

- 触发：用户「车机界面缩放对当前的车机全屏界面没有起到效果，在高分辨率屏幕下，内容会显得很小」。
- 根因：设置页「车机界面缩放」（`theme.car_mode_scale`，档位 0.85/1.0/1.15/1.3/1.5，默认 1.15）此前只作用于 Flutter 渲染的分栏页（`app_shell.dart` 的 textScaler multiplier + `car_left_player_panel` scaleRatio），而车机全屏播放页是全原生 `CarPlayerActivity`，全部尺寸硬编码 sp/dp，档位完全不生效；车机屏常是「高物理分辨率 + 低系统密度」（如 2560×1440@160dpi），同 dp 内容占比只有 720p 基准的一半。
- 修复：
  1. **档位下发**（`car_player_service.dart`）：`_metaMap` 增加 `'uiScale': ThemeController.instance.carModeScale`，随 open/meta 通道进原生。
  2. **原生全局缩放**（`CarPlayerActivity.kt`）：新增 `PREF_UI_SCALE`、`applyUiScale()`——onCreate 在 `buildUi` **之前**把 Activity Resources 的 `density/scaledDensity/densityDpi` 按档位放大（dp()/textSize(sp) 全部随之缩放；磁带视图按 View 尺寸自适应不受影响）；档位即时持久化，onMeta 收到新档位也持久化（会话内不重建，下次进入全屏生效——改档位必然经 Flutter 设置页，原生页必已 dismiss）。
  3. **自动密度归一**：`applyUiScale` 内按「短边逻辑尺寸 / 720dp」计算 auto（0.75~2.0 钳制），总缩放 = 用户档位 × auto（0.6~3.0 钳制）——任何分辨率下内容占比自动恢复到基准 1280×720@1x 的比例，用户档位在其上微调；720p@1x 屏 auto=1.0 行为不变。
- 实机验证（MuMu 恰好切到 2560×1440 + Override density 160——正是用户说的高分低密度场景）：修复前磁带占屏宽 20.8%、标题/歌词/按钮偏小；修复后（默认 1.15 档 × auto 2.0 = 总 2.3）磁带占比 26.9%（与 720p 基准一致）、标题/歌词/底部按钮等比充满画面，logcat 无 FATAL。截图 `v11_scaled115.png`（修复前）/ `v11_scaled_auto.png`（修复后）。
- 构建：`flutter build apk --release --no-pub` 成功；MuMu install -r Success。APK 30.3MB **md5 `b9102586bf42235ab02d2b17f4d130de`**。
- 状态：**未提交 / 未 push / 未打 tag / 未发版**；真车机观感待用户评估（档位可在设置页继续微调）。

**2026-11-21 续三十七（实验功能迭代，未发版）：带包可见下限抬到月牙环外缘——修复"开头棕色迟迟不出现 / 结尾提前消失"**

- 触发：用户「实测 44 秒了右边棕色磁带还没有出现，明显不正确，结尾也提前就没有磁带了」。
- 几何根因（上一版面积律下限取隐藏卷芯 r70 所致）：窗口只露出每盘的内侧弧段——左盘可见区从径向 84 起、右盘 81 起，而白月牙环带盖住 r92-104（左）/ r81-100（右）。带缘要爬出环外缘（右 >100）需 p>16.7%（4 分钟歌约 42 秒）棕色才开始可见，再加贴图暗边环吃 5-7px，实际 ~53 秒前右边全空；左盘棕色外带 p>80.6% 缩进环内、p>92.9% 完全消失——正是"开头不出现 + 结尾提前没了"。
- 修复（`CarCassetteView.kt`）：
  - 带缘下限从 r70 抬到 `REEL_FLOOR_L/R = 白月牙环外缘 + 8`（左 112 / 右 108）——卷芯永远留一线残留磁带（真实磁带到结尾卷芯也留着一线），棕色从第 0 秒起就贴着环外缘可见；
  - 可见棕色面积（环外缘→带缘）仍随播放时间线性增减：`R_l² = FLOOR_L² + (R_FULL²−FLOOR_L²)(1−p)`、`R_r² = FLOOR_R² + (R_FULL²−FLOOR_R²)p`；删除 `R_EMPTY/TAPE_DAREA`；
  - 白月牙环仍为固定半径齿轮塑料层，不参与时间计量。
- 实机验证（MuMu 1280×720，《盛夏的果实》4:10，模板匹配+扇区射线实测，设计坐标；暗边环系统内缩 -5~-8）：
  | 进度 | 左盘 实测/理论 | 右盘 实测/理论 | 右盘环外可见宽 |
  |---|---|---|---|
  | ~5s（p≈0.02） | 182 / 188 | 102 / 110 | 2（刚冒头，符合物理） |
  | **44s（p≈0.176）** | 172 / 177 | 124 / 126 | **24 ≈ 8.5 屏幕px（此前 0）** |
  | 98%（4:05） | 109 / 116（残留带圈贴住下限 112） | 173 / 188 | 73（近满） |
  - 用户两大投诉点均消除：44 秒右边棕色清晰可见；结尾左盘保留残留带圈不整卷消失。拼图 `v10_verify_collage.png`，脚本 `verify_v9.py` 流程复用。
- 构建：`flutter build apk --release --no-pub` 成功（Gradle 82.5s）；MuMu（192.168.7.53:5555）install -r Success。APK 30.3MB **md5 `16e2acef204551b3bdaf913e0aeaadd5`**。
- 状态：**未提交 / 未 push / 未打 tag / 未发版**；真车机观感待用户评估。

**2026-11-21 续三十六（实验功能迭代，未发版）：卷盘带包按真实磁带面积律同步（棕色增减=歌曲进度）**

- 触发：用户「卷盘的进度和歌曲的进度还是没有同步开始到结束，卷盘的开始要以棕黑色磁带的增减计算，白色月牙是卷轴齿轮，不算入时间，贴近真实」。
- 根因：`drawReels` 里左盘半径按**半径线性**插值 `rl = R_FULL − (R_FULL−R_EMPTY)·p`。真实磁带带基线速度恒定 ⇒ 消耗的带长（∝带包截面积）与播放时间成正比，即**棕色面积应线性减少、半径按平方根变化**；半径线性导致棕色前半段消耗过快（50% 时间点棕色仅剩 ~39%），视觉上"不同步"。
- 修复（`CarCassetteView.kt`）：
  - `AREA_C` 常量删除，新增 `TAPE_DAREA = R_FULL²−R_EMPTY²`（棕色带包恒定总面积）；
  - 半径改为面积律：`rl = √(R_EMPTY² + TAPE_DAREA·(1−p))`、`rr = √(R_EMPTY² + TAPE_DAREA·p)`，恒满足 `rl²+rr² = R_FULL²+R_EMPTY²`（面积守恒不变）；
  - 白色月牙环（卷轴齿轮塑料）固定半径层完全不参与时间计量，全程形状不变。
- 实机验证（MuMu 1280×720，OpenCV 模板匹配定位 body 后按扇区射线实测棕色带包外缘半径，脚本 `build/cassette_assets/verify_v9.py`；三进度点实测 vs 理论，设计坐标单位，实测普遍 -5~-7 为贴图暗边环+抗锯齿的系统内缩）：
  | 进度 | 左盘实测/理论 | 右盘实测/理论 |
  |---|---|---|
  | 14%（0:36/4:11） | 169 / 176 | 98 / 96 |
  | 65%（3:01/4:38） | 120 / 125 | 152 / 157 |
  | 93%（3:53/4:11） | 94 / 84（仅 1 条有效射线：带包已缩至窗缘外，符合"空卷缩离窗缘"） | 175 / 182 |
  - 中段判别力最强：旧半径线性律在 65% 处左盘应为 111，实测 125 与面积律理论 125 吻合，排除旧律。
  - 开头（左满右近空）与结尾（左缩离窗缘右满）均正确；拼图 `v9_verify_collage.png`。
- 构建：`flutter build apk --release --no-pub` 成功（Gradle 76.1s）；MuMu（192.168.7.53:5555，1280×720 横屏）`adb install -r` Success。APK 30.3MB **md5 `8459405044cace3781da1a73c47cbfa2`**。
- 状态：**未提交 / 未 push / 未打 tag / 未发版**；真车机观感待用户评估。

**2026-11-21 续三十五（实验功能迭代，未发版）：磁带底部四孔透明化 + 白块清除**

- 触发：用户「磁带底下圆孔有两个多余的白块，需要处理成透明，然后磁带下面这块区域，根据真实磁带的效果，这里四个圆孔也应该是透明的，不是黑色」。
- 定位（gen_holes.py 前置像素分析）：底排 4 孔实测几何——左圆孔 c(261.5,581) r(20,23)、左方孔 x330-369.5/y549-588.5、右方孔 x598-630.5/y551.5-588.5、右圆孔 c(707.5,580) r(17,22.5)（ref 1x 坐标）；白块=两个圆孔底部的白色月牙（照片透光烤进素材），打孔后自然消失。
- 实现：`gen_holes.py` 在 body 主档 alpha 上按孔口几何打透明洞（cv2 LINE_AA + sigma1.2 羽化），只挖孔口内部+白月牙、保留孔缘倒角高光环（外壳一部分）；中央头部区圆孔 (482,514) 用户未圈定，保持原样。资源刷新：body 主档 → res → 重跑 gen_ladder.py 全套 t1-t4。
- 实机验证（MuMu 车机页磁带形态）：4 孔全部透出页面背景色、白月牙消失、倒角环自然、螺丝/齿轮/窗口不受影响。APK 30.3MB md5 `0f606f9bf400c0ed87f1a198ca4fa0f7`。未提交未发版。

**2026-11-21 续三十四（实验功能迭代，未发版）：卷盘进度与歌曲结尾同步修复**

- 触发：用户「卷盘的进度和歌曲的进度没有同步结束，修复一下」。
- 排查（MuMu 实机 + 日志插桩逐帧验证）：
  1. **缓冲虚走（主因）**：`player_controller.dart` 的 `_positionClock` 在缓冲期间照走（playerStateStream/positionStream 重锚时只看 `isPlaying` 不看 `isBuffering`），`smoothPosition` 按墙钟虚增；原生端 `CarPlayerActivity.currentMs()` 同样在缓冲期间继续插值，且 tick 无缓冲冻结。结果：卡顿时磁带卷盘/进度条抢先走，恢复后回跳，结尾段常见"歌没完带已到头"。
  2. **完成瞬间位置不到终点**：`completed` 上报的 position 可能略小于 durationMs（末帧/预卷差、`_maybeCompleteFromPosition` 最多提前 ~750ms 触发切歌），卷盘停在差一点的位置。
  3. **墙钟插值越界**：同步间隔期间 `currentMs() = anchorPosMs + 墙钟` 无钳制，可越过 durationMs。
- 修复（四点）：
  1. Dart `player_controller.dart`：两处 `_setPositionBase(..., playing: isPlaying && !isBuffering)` —— 缓冲期间位置时钟停走（歌词卡拉OK同受益）；
  2. Dart `car_player_service.dart`：`_transportMap` 增加 `'isCompleted': p.isCompleted`（新增 getter，读 processingState==completed）；
  3. 原生 `CarPlayerActivity.onSync`：`done=true` 时 `pos = durationMs`（卷盘/进度条精确推到终点）；
  4. 原生：`currentMs()` 钳制到 durationMs；tick 在 `buffering` 时冻结在锚点（`if (buffering) anchorPosMs else currentMs()`），进度条/歌词/卷盘同步冻结。
- 验证（日志插桩实测一个完整结尾序列，临时日志已移除）：
  - `sync pos=293053 dur=293053 done=true` → 卷盘 p=1.000 精确到终点（帧图确认左卷空/右卷满）；
  - 切歌瞬间 `pos=0 buf=true` → 缓冲 300ms 冻结 → 新歌从 p=0 重置（帧图确认左满右空）；
  - 播放中 tick cur 与 sync pos 逐秒锁步（cur≈pos+毫秒级，零漂移）；p=0.44 处卷盘半径与理论值一致（面积守恒映射正确）。
- APK：30.3MB，md5 `26e8160bf8cb826ad51aa0b086ab6011`。零崩溃。
- 状态：**未提交 / 未 push / 未打 tag / 未发版**。

**2026-11-21 续三十三（实验功能迭代，未发版）：磁带清晰度阶梯——消除压采样发糊，大屏保 1080P 主档**

- 触发：用户「提升整个磁带图的清晰度，原图提供的是非常清晰的，至少不能低于1080P分辨率」。
- 排查：源头照片全部只有 960×622（无更高清原图）；body 主档 1920×1244 本已 ≥1080P。真正发糊原因是**渲染路径**：车机屏磁带实际只画 ~320-700px 宽，Canvas 双线性过滤把 2x 主档 3-12 倍压采样（body 1920→323、卷盘贴图 760→128、齿轮 232→39），高频细节被抹掉。
- 方案：**多档清晰度阶梯 + 运行时选档**。
  1. 新脚本 `gen_ladder.py`：9 张贴图（body/frame/marks/reel_l/r/ring_l/r/hub_l/r）各按主档设计宽的 1/8、1/4、1/2、3/4 生成 t1–t4 档（Lanczos 降采样，细节无损），36 个文件共 +3.3MB；命名 `cassette6_<名>_t<1..4>.png`。
  2. `CarCassetteView.kt`：`assetTierIndex()` 按实际绘制宽度（min(w,h)·0.96）选最小能覆盖的档位 → 每张贴图都落在 0.5~1:1 采样区间，降采样 ≤2 倍；`decodeTier()` 经 `resources.getIdentifier` 解码（t 档缺失回落无后缀主档）；换档仅在 View 尺寸变化时发生（回收旧档再解码）。
  3. 全部 `drawBitmap` 改为目标矩形拉伸（body→(0,0,IMG_W,IMG_H)、frame/marks→各自设计尺寸、卷盘/环/齿轮→居中矩形），任意档位像素尺寸都能正确映射到 2x 坐标系；新增 IMG_H/FRAME_W/FRAME_H/MARK_W/MARK_H 常量。
- 验证：MuMu 实机 1:1 原生截图对比——标签文字「Normal Bias 120μs EQ」「A|60」、齿轮齿形、窗缘由软变锐；窗口放大检查月牙/刻度/卷面无错位无拉伸，卷盘随播放正常推进；t2 档（480px body）绘制 323px ≈0.67 采样。
- APK：30.3MB（+3.4MB），md5 `d6d2384e37e33e89dc4f23b9eedea216`。零崩溃。
- **无损移除清单更新**：删 `CarCassetteView.kt` + `res/drawable-nodpi/cassette6_*.png`（**45 张** = 9 主档 + 36 阶梯档）+ `CarPlayerActivity.kt` 中全部 `[CASSETTE_EXPERIMENT]` 块；新增脚本 `gen_ladder.py` 备份在 `build/cassette_assets/`。
- 状态：**未提交 / 未 push / 未打 tag / 未发版**。

**2026-11-21 续三十二（实验功能迭代，未发版）：磁带第八版六修——恢复白色月牙环（卷盘塑料法兰，随齿轮旋转）**

- 触发：用户「不要丢失窗口原来的白色月牙部分，那也是磁带齿轮塑料的一部分，也是要跟着一起旋转的」。v8 把月牙当白色杂质全部烤掉（卷面棕色化 + marks 只留中央刻度），月牙彻底消失，本轮纠偏。
- 像素实测（ref4.jpg，卷心左 (284,288)/右 (677,287)）：月牙是与卷盘**同心**的白色塑料环（透明上法兰里的白色加强环），左环带 r92–104（白芯 94–102，角 ±32°），右环带 r81–100（白芯 83–98，内界被窗缘裁切）。照片里只见窗缘一弧是其余部分被黑框遮住。
- 方案：**新增固定半径旋转环层**（不改带包纯棕、不改刻度层）——环带是齿轮塑料，不随带包缩放；带包缩离窗缘后依然贴在窗缘（空卷露白法兰，符合真实磁带）。
  1. 新脚本 `build/cassette_assets/gen_ring.py`：极坐标采样 + **逐半径镜角平铺** `PHI(r)=min(acos(d_edge/r), asin(win_dy/r))`（左 d_edge=85/右 83，各避开窗缘渗色列 1px），保证全圆平铺不采到窗外壳体像素；移相使 texture θ=0 正对月牙亮白中段（rotation=0 时窗缘所见即原照片）；环带边缘 2.5px alpha 羽化。产出 `cassette6_ring_l/r.png`（380 基础 + Lanczos 2x = 760²）。
  2. `CarCassetteView.kt`：新增 `ringLeft/ringRight` 贴图、`RING_L_IN=92/RING_L_OUT=104/RING_R_IN=81/RING_R_OUT=100`（×HI）、`RING_CLIP_PAD=4`；`drawRings()` 画在卷轴（含投影）之上、齿轮之下，圆环裁剪（EVEN_ODD 双圆）+ `rotate(angle)` 与齿轮严格同角；裁剪外扩 4px 让边缘由贴图 alpha 收口，不露硬边。
- 验证：静态预览 `preview_ring_p0/p50(_zoom)`——月牙恒驻窗缘、与带包/黑底过渡融合、无放射条纹无豁口；MuMu 实机（192.168.7.53:5555，注意本轮分辨率已变 2560×1440，主页迷你播放器热区 ≈(183,645)）磁带形态下左缘白弧贴棕卷、右缘白弧浮黑底均可见，`am start` 直启 CarPlayerActivity 会被 Dart 侧立即收回，必须走迷你播放器入口。
- APK：26.9MB，md5 `d54daefb08f776ace6a7e69998fd642b`。零崩溃。
- **无损移除清单更新**：删 `CarCassetteView.kt` + `res/drawable-nodpi/cassette6_*.png`（**9 张**，新增 ring_l/ring_r）+ `CarPlayerActivity.kt` 中全部 `[CASSETTE_EXPERIMENT]` 块；本轮新增脚本 `gen_ring.py` 与预览图备份在 `build/cassette_assets/`。
- 状态：**未提交 / 未 push / 未打 tag / 未发版**。

**2026-11-21 续三十一（实验功能迭代，未发版）：磁带第八版五修——空卷缩离窗缘，清除窗缘棕色残留**

- 触发：用户「左边卷盘变小后，在视窗边缘残留了多余的棕色」。
- 两层根因：
  1. **几何**：R_EMPTY=131 大于窗缘到轴心的距离（mid 84 / 角 109）→ 磁带卷最小状态仍贴满窗缘，棕色永远贴边。改为 **R_EMPTY=70**（≈真实磁带空卷接近卷芯的半径）：面积守恒改 `R_l²+R_r²=188²+70²`；磁带用完时卷盘缩离窗缘露出黑底（mid 缝 14px / 角缝 37px），符合「卷小=磁带少=不贴缘」的观感物理。
  2. **素材**：marks 层掩码内的左右白月牙区混着**棕色高光像素**（keep 内 r−b≈10–25 占多数——之前误判为暖白刻度）。卷盘贴缘时棕连一片看不出，缩离窗缘后暴露为孤立棕带。`gen_marks_fix.py` 加 x 范围过滤（1x 窗内 27..207 = 原图 x395..575），**只保留 6 条中央刻度，去掉左右月牙**；`gen_body_bg.py` 窗内改**全替换**（原 12px 边缘保留带残留原照片棕色颗粒，接缝由 frame 黑框层盖住）。
- 验证数据：body 窗内棕色 px=0；marks 6 条刻度列完整（x413/440/485/511/535/559）、月牙清零。
- **MuMu 操作坑**：车机页有磁带/CD 双形态（单击盘图切换，prefs `show_cassette` 持久化）——验证前必须确认处于磁带形态（单击盘图中心 ≈(285,380) 切换）；主页设置入口实际坐标 (1326,60)，旧记的 (1049,45) 会点空。车机页进入路径：主页 tap 迷你播放器 → 横屏+车机模式自动 handoff 到原生 CarPlayerActivity。
- MuMu 实机（APK md5 `521381ce3922baf47409a2c32ca5f79d`，26.7MB）：p74 左窗缘全黑底无棕带、卷缘过渡柔和、刻度可见、黑底统一；零崩溃。
- 状态：**未提交 / 未 push / 未打 tag / 未发版**。

**2026-11-21 续三十（实验功能迭代，未发版）：磁带第八版四修——窗内背景纹理统一（仿制右侧黑底）**

- 触发：用户「左边卷盘变小后视窗出现的黑底还是和右边黑底不一样，要仿制右边一样的纹理，不要割裂」。
- 根因：body 窗内背景像素来自原照片**不同区域**——左侧露出区=原棕色卷面颗粒（归一后色调仍偏棕、颗粒粗），中段=此前纯平拉平区（无颗粒），右侧=黑带细颗粒。左卷缩小露出黑底时三段质感割裂。
- 修复（`gen_body_bg.py`）：取原照片黑带纯区（1x x478–542，按行插值修复区内 3 条白色刻度）→ 提取高频纹理（−GaussianBlur(3.5)）→ **镜像平铺**整个窗内（先水平后垂直，无接缝）→ 基线 20 + 12px 羽化边缘写回 body 窗内（2x）。左/中/右三段 RGB 全 (20,20,20)、颗粒 std 3.5–3.9 一致。
- MuMu 实机（APK md5 `51c42910c6647872c64d4d4807ebfa02`，26.7MB）：p90（左卷最小、黑底露出最多）左右黑底质感统一、无偏棕、无割裂；零崩溃。
- 状态：**未提交 / 未 push / 未打 tag / 未发版**。

**2026-11-21 续二十九（实验功能迭代，未发版）：磁带第八版三修——窗内背景一体化，消除中带分割感**

- 触发：用户「视窗中间还是有非常明显的分割区域，太不自然，这里的背景是一个整体」。
- 根因：①上一轮把中带拉平成纯色板 RGB(20,19,20)——无颗粒，与卷盘棕色质感完全脱节，像贴了块黑胶带；②卷缘过渡链（亮环 93→暗边 3→背景 20）多重突变。
- 修复：
  1. body 窗内改**低频亮度归一**：`region − GaussianBlur(7) + 20`（2x 尺度）——低频阴影/亮斑全部抹平到基线 20，高频颗粒保留（std 4.56），背景与卷盘质感衔接成整体；
  2. 卷缘过渡柔化：暗边环 10px 0x6E → 8px 0x4D；外渐变环 12px 0x40 → **24px 长坡** 0x38（stops 0.90/0.94/1，峰值贴卷缘、向外缓慢消失）；新增**内侧渐变**（R 内 0.965→1 处 0x33）柔化棕→缘。
- 效果：窗内是连续一体背景，卷盘像从背景上长出来，边界只剩柔和的卷缘阴影渐变。
- MuMu 实机（APK md5 `1f6ada3ddbfcfa6b7127c25485139f50`，26.7MB）：当前进度/p20/p90 过渡均连续自然，零崩溃。
- 状态：**未提交 / 未 push / 未打 tag / 未发版**。

**2026-11-21 续二十八（实验功能迭代，未发版）：磁带第八版再修——中带黑影随卷盘推移 + 窗缘棕色残留清除**

- 触发：①「中带那块黑影应跟随左边卷盘慢慢推移才符合光影」；②「视窗边缘随卷盘变化还有棕色残留」。
- 根因①：body 窗内烤着照片状态的带基阴影块（1x x468–500 亮度 8–16，周围 20–24）——静态不随卷缘动；动态月牙投影早随缘动，但被烤死块压住观感。修复：body 窗内 x468–556 区域（2x 936–1112）拉平到基线 RGB(20,19,20)，12px 羽化过渡。⇒ 中带阴影只剩动态月牙，自动跟随卷缘（p20 左卷大黑带窄靠右、p90 向左扩展）。
- 根因②：marks 层生成时 `MaxFilter(3)` **外扩** + 羽化，把掩码外 1–2px 的棕色原图像素带上了半透明 alpha（~1.4k px，均值 108），叠在动态卷面上即窗缘棕色晕。修复（`gen_marks_fix.py`）：去掉外扩，`GaussianBlur(0.8)` 后**乘回 keep 硬掩码**（羽化只在掩码内 2px），再 2x 缩放改用**预乘 alpha**（LANCZOS 对 RGB/alpha 独立插值会把掩码外棕色混入边缘）。验证：掩码外(+2px 容差) alpha=0。注意：掩码内刻度像素 r−b≈10–25 是暖白原色，勿用 r−b>10 当"棕色残留"误判清掉（首版补丁把刻度清到只剩 651px，已回退重生成）。
- 卷缘毛边压边：pEdge 6px 0x59 → 10px 0x6E；新增 `pEdgeOuter` 外渐变环（R→R+12 @2x，0x40→0），盖住 clipPath 抗锯齿棕色毛边。`render8.py` 同步。
- MuMu 实机（APK md5 `86647938b6bcb94c4960725f3a1c015d`，26.7MB）：p20/p90 中带干净、边界随左卷缘位移、卷缘交界利落、零崩溃。
- 状态：**未提交 / 未 push / 未打 tag / 未发版**。

**2026-11-21 续二十七（实验功能迭代，未发版）：磁带第八版追加——卷盘投影随卷径动态变化（真实光照）**

- 触发：用户要求「视窗内底部阴影随卷盘大小变化，遵循真实光线角度的光影」。
- 校准：原图带基亮度剖面——接触阴影紧贴卷缘（亮度骤降至 3–10），向外 ~20px 渐隐恢复到 20–35，底部行更暗 ⇒ 光从上方来。
- 实现（`CarCassetteView.kt`，无新素材、纯绘制）：`drawReelShadow` 画在卷盘**之下**——以各自轴心为原点、半径 = 卷盘 R 的软圆盘，中心向下偏移 `off = R×0.12`（俯角系数 SHADOW_DROP），RadialGradient 四段（0.80R 透明 → 0.94R 峰值 0x4D000000 → 1.0R 0x33000000）。卷盘本体盖住投影盘内部，露出的卷缘外侧下弯月牙即投影；off ∝ R ⇒ 盘越大月牙越厚，自动随面积守恒联动。层序：投影 → 卷盘 → 齿轮 → 刻度 → frame；阴影在窗内 clipRect 内绘制。
- 预览 `render8.py` 同步加同款月牙（numpy 径向 alpha）。修正后素材 `cassette6_body.png` 黑带残留修复延续有效。
- MuMu 实机（APK md5 `2542210ea0376b4accadf3d322296abf`，26.7MB）：p20 左卷大→左缘投影厚/右薄，p90 相反，月牙柔和渐隐、不覆盖卷面本体；零崩溃。
- 状态：**未提交 / 未 push / 未打 tag / 未发版**。

**2026-11-21 续二十六（实验功能迭代，未发版）：磁带第八版修正——中央黑带残留棕色清除**

- 触发：用户反馈「视窗中间黑色区域出现多余的棕色内容」。根因：`cassette6_body.png` 底图窗内烤进了原照片拍摄状态（p≈0.6）的两条卷面边缘棕带（1x 坐标 x470–475 / x545–551，共 ~2.1k px）。动态卷盘按面积守恒缩放后，中段黑带比照片状态宽，烤死的棕色边缘就露在黑带两侧。
- 修复：检测窗内棕色（`r-b>10 & r>35`）→ MaxFilter(5) 膨胀吃过渡边 → 按行用左右最近非棕像素线性插值 → 1.2 羽化混合防接缝，残留清零。窗内其余深色（均值 RGB≈21/19/20）保持原样，黑带阴影质感不变。
- 同坑复现：bash cwd 漂移导致 heredoc 操作的其实是 `代可行/` 下的副本——本例恰好是正确的 2x 源文件，修复有效，但再次验证 **cp/脚本必须绝对路径**（v8 续二十五同坑）。
- MuMu 实机（APK md5 `c016b68a4895d51da2614b5c6554f829`，26.7MB）：中段 / p20 / p90 中央黑带均干净无棕色，卷面-黑带过渡自然，刻度全程固定可见，零崩溃。
- 状态：**未提交 / 未 push / 未打 tag / 未发版**。

**2026-11-21 续二十五（实验功能迭代，未发版）：磁带第八版——刻度固定层 + 卷面纯棕黑 + 全套 2x 高清**

- 触发：用户三点反馈——①「窗口中间的小竖条是刻度，固定在塑料上，只有里面的磁带会动」；②「磁带是棕黑色这部分，没有白边，可以复制这种纹理做动态效果」；③「整体的清晰度要保持高清」。
- **刻度检测**（`measure_marks.py`）：窗口内 `lum>78 且 max-min<55`（灰白）+ 竖向连续 ≥5px，检出 8 组——左右窗缘白月牙（x369-386 / x580-595）+ 6 条刻度（x413/440/485/511/535/559），无棕色误检。首版阈值 lum>100 漏了 2 条偏暗刻度，放宽后齐全。
- **素材**（`gen_assets8.py`）：
  1. `cassette6_marks.png`（228×131，贴图原点 368,221）：掩码 MaxFilter(3) 膨胀 + 0.6 羽化的原像素刻度层——**固定在塑料上**，画在卷盘之上、frame 之下，任何进度纹丝不动；
  2. 卷面棕色化：卷盘贴图采样前，把窗口内**全部**白色成分（完整 white 掩码膨胀 1px ∪ 刻度掩码，不限竖向——月牙弧形上下端竖向段不足也会被覆盖）按行用左右最近棕色像素插值修复 → 卷面**纯棕黑无白边**；首版只用竖向掩码，右月牙弧端残留白斑，已修；
  3. **全套素材 Lanczos 2x**：body 1920×1244 / frame 1158×378 / hub 232² / reel 760² / marks 456×262。车机宽屏（MuMu 1366px）上磁带被放大 1.37 倍，2x 素材让绘制回落到 ≤1:1 采样恢复锐利。
- **View**（`CarCassetteView.kt`）：companion 常量统一 `×HI(2)`（IMG_W=1920 等），新增 marks 层绘制（`drawBitmap(marks, MARK_L, MARK_T)`，层序：卷盘 → 齿轮 → **刻度** → frame），标签圆角 6→12、暗边环 strokeWidth 3→6（2x）。
- **坑（重要）**：bash cwd 会漂移——「从 res 恢复 1x」的 `cp res/... .` 曾静默落到 `~/WorkBuddy/代可行/`，导致 gen_assets8 把 build 目录已是 2x 的 body/frame/hub 又 ×2 成 **4x**，4x 素材打进 APK 后实机渲染整体放大 2 倍错位。修复后一切素材坐标一致；**所有 cp/脚本必须用绝对路径**。另：APK 内资源名被混淆（res/Av.png 等），按图片尺寸反查确认。
- **MuMu 实机验证**（APK md5 `3549151669aed37ea9b2d044ab5f7df7`，26.7MB）：
  - 刻度固定：两帧 diff 热图——双齿轮与卷面亮（在转）、中央刻度带与窗框全黑（静止）；
  - 卷面纯棕黑：4x 放大无白色残留 / 白月牙已归刻度层；
  - 直径联动：p20 左大右小 / p90 左小右大，中央刻度全程可见；
  - 清晰度：4x 放大下齿形 / 刻度 / 纹理边缘锐利（对比 v7 明显提升）；
  - logcat 零崩溃。
- **无损移除清单**：删 `CarCassetteView.kt` + `res/drawable-nodpi/cassette6_*.png`（7 张）+ `CarPlayerActivity.kt` 中全部 `[CASSETTE_EXPERIMENT]` 块；v3–v7 素材与脚本备份在 `build/cassette_assets/`（本轮新增 `measure_marks.py`/`gen_assets8.py`/`render8.py`）。
- 状态：**未提交 / 未 push / 未打 tag / 未发版**。

**2026-11-21 续二十四（实验功能迭代，未发版）：磁带第七版——卷轴改真圆形，直径随进度联动、与齿轮同步转动**

- 触发：用户反馈——「卷轴部分应该是一个圆形的一部分，直径随着歌曲联动变化，同时要跟齿轮同步转动」。第六版的卷盘是矩形切片水平缩放，边缘是竖线不是圆弧，且纹理不旋转。
- **几何实测**（`measure_reels.py`，修正棕色判据为 `r−b>8 && r>25` 后圆拟合）：
  - 左卷面 = 以左齿轮轴心 (284,288) 为圆心的圆，**R≈188**（31 行扫描中位 188.2，全行一致 → 完美正圆）；
  - 右卷面 = 以右齿轮轴心 (677,287) 为圆心的圆，**R≈131**（最小二乘拟合圆心偏差仅 2.6px）；
  - 即原图窗口里看到的左右棕色区域本来就是两个带包的圆弧段。
- **半径联动**（磁带面积守恒）：`R_l² + R_r² = 188² + 131²`（常数 52505），`R_l = 188 − 57p` 线性、`R_r = √(52505 − R_l²)` 导出。p=0 与 p=1 状态正好左右互换（左 188/右 131 ↔ 左 131/右 188），棕色从左往右输送的观感与物理一致。
- **贴图**（`gen_assets7.py` → `cassette6_reel_l/r.png`，380×380，圆心 (190,190)）：100% 原图卷面像素，以轴心为原点极坐标采样——可见扇区 ±17°（左径向 94..185 / 右 86..129），角向 4φ 周期**镜像铺满整圈**（无缝），径向越界镜像回棕色区（左 <94 → 188−r、>185 → 370−r；右 <86 → 172−r、>129 → 压缩映射回 87..129）。不凭空生成任何纹理；采样扇区特意避开中央带基与白刻线（左采样 x≤461、右 x≥553）。
- **View**（`CarCassetteView.kt`）：删除三张切片（l_reel/r_body/r_rim）改两张圆盘贴图。`drawReel` = translate(轴心) → `clipPath` 半径 R(p) 圆形裁剪 → `rotate(angle)`（与齿轮共用同一角度变量，严格同步同向）→ drawBitmap(−190,−190)；圆外再画一圈 3px `0x59000000` 暗边环软化裁剪锯齿（模仿照片卷缘阴影）。卷盘仍被外层 `clipRect` 严格裁在窗口内开口，不会盖住齿轮孔；frame 层照旧压最上层。
- **MuMu 实机验证**（`192.168.7.53:5555`，APK md5 `57fbfbb6119a9804637bb8b5a8937435`，25.0MB）：
  - 圆弧：p≈0.5 放大截图左卷圆弧凸右、右卷圆弧凸左，纹理自然无拼接裂缝；
  - 直径联动：seek 20% → 左大右小；90% → 左小右大（接近互换），方向与幅度符合守恒式；
  - 旋转：间隔 2.2s 两帧分区域 diff——左齿轮 **30.27** / 右齿轮 **12.91**（都在转）、玻璃卷面 5.49–8.55（卷面纹理转动，与齿轮同角度源）；
  - 窗口静止：窗口胶囊顶/左边框 diff **0.00 / 0.01**（frame 层不变，依旧纹丝不动）；
  - logcat 零崩溃，进程存活，播放/seek 正常。
- 注意：MuMu 帧缓冲为 **1366×768**（不是 1080），adb tap 坐标需按实际分辨率换算。
- **无损移除清单**：删 `CarCassetteView.kt` + `res/drawable-nodpi/cassette6_*.png`（6 张）+ `CarPlayerActivity.kt` 中全部 `[CASSETTE_EXPERIMENT]` 块；v3–v6 素材与源码备份在 `build/cassette_assets/`（本轮新增 `measure_reels.py`/`gen_assets7.py`/`render7.py` 与 `v7_p0/p50/p100(_win)` 预览图）。
- 状态：**未提交 / 未 push / 未打 tag / 未发版**。

**2026-11-21 续二十三（实验功能迭代，未发版）：磁带第六版——去掉塑料外侧白边 + 窗口彻底固定（只有磁带在动）**

- 触发：用户两点反馈——①「磁带塑料周围一圈白色要处理干净」；②「磁带中间的窗口是固定不动的，动的是磁带」。
- 根因定位：
  1. 白边 = 第五版 `base` 直接沿用整张照片，照片自带的纯白背景（与图像四边连通的白区约 2 万像素）原样被画了出来；缩放采样时还会吸到白色，形成毛边。
  2. 窗口「在动」= 齿轮抠图半径取了 80，把窗口黑框连同其高光一起抠进齿轮图里，齿轮旋转时黑框高光跟着转；同时卷盘贴边方向反了（左卷钉右内沿 → 磁带变少时左侧悬空出现黑缝），且卷盘会溢出黑框盖住齿轮。
- 素材六件套（`gen_assets6.py`）：
  1. `cassette6_body.png`：白背景用「亮度>200 且低饱和 + 从四边 floodFill 连通」的判据整圈抠掉，再外扩 2px 吃掉白毛边、0.7px 羽化，并用 `cv2.inpaint` 把不透明像素颜色往外渗（缩放时不再吸白）；米色纸底透明；窗口内开口 `x368–596, y221–352` 换成长条带基色（逐行取带基中位数 + 上下轻微压暗），中央带基与 3 条白刻线保留原像素。
  2. `cassette6_frame.png`（579×189，贴图原点 188,193）：窗口黑色胶囊 + 窗内 2px 边缘，齿轮孔 r55 与窗内开口透明；**画在最上层**，窗口因此永久静止。
  3. `cassette6_hub_l/r.png`：齿轮只抠可见孔半径 58（径向亮度实测齿冠止于 r54，r56–85 是黑框），旋转不再带动黑框。
  4. `cassette6_l_reel.png`(108×131)：左卷整段，钉住窗口左内沿。
  5. `cassette6_r_body.png`(39×131) + `cassette6_r_rim.png`(12×131)：右卷主体 + 右缘亮弧（定宽），钉住窗口右内沿。
- View（`CarCassetteView.kt`）：层序 = 封面（clip 标签区）→ body → 两齿轮旋转（45°/s）→ 卷盘（`canvas.clipRect` 严格裁到窗口内）→ frame。贴边方向修正为物理方向：左卷 `108 → 40`（左内沿固定，外弧向左收）、右卷 `51 → 108`（右内沿固定，外弧向左扩），两个外弧都向左走 = 棕色磁带从左往右输送。
- **MuMu 实机验证**（`192.168.7.53:5555`，APK md5 `519f9b01bda60b6d9a1ee22c6384848e`，25,914,569 B）：
  - 白边：整张放入深色背景，四角 8 倍放大无任何白描边 / 白毛边；
  - 窗口固定：间隔 7 秒两帧（进度不同）窗口胶囊上边框像素 diff **0.0 / max 0**，完全静止；
  - 磁带在动：同一对比中窗内 diff 6.5；左卷由厚变薄、右卷由薄变厚，均贴住窗口内壁无黑缝、无溢出黑框；
  - 齿轮：左 45.49 / 右 44.75（同向旋转）；logcat 零崩溃。
- 坑：`frame` 层不加会把齿轮/卷盘的高光洇到窗口框上；`body` 若不做颜色外扩，缩小后外轮廓必出一圈白。
- **无损移除清单**：删 `CarCassetteView.kt` + `res/drawable-nodpi/cassette6_*.png`（7 张）+ `CarPlayerActivity.kt` 中全部 `[CASSETTE_EXPERIMENT]` 块；v3/v4/v5 素材与源码备份在 `build/cassette_assets/`。
- 状态：**未提交 / 未 push / 未打 tag / 未发版**。

**2026-11-21 续二十二（实验功能迭代，未发版）：磁带第五版——卷盘用原图同一块像素水平缩放，实现棕色磁带从左往右输送**

- 触发：用户在第四版基础上追加要求——「保持原图的样子，但卷盘的月牙纹理也要随着歌曲进度从左往右输送，只是这里要用原图这个位置去生成动态帧，不要凭空生成」。
- 核心洞察：原图（`ref4.jpg` 960×622）本身就是播放中期的状态——左卷宽 108px（磁带多）、右卷宽 44px（磁带少）。所以「输送」= 左卷水平变薄、右卷水平变厚，**纹理直接取原图同一位置的像素做水平缩放**，不做任何极坐标重采样或代码渐变。
- 实测边界（像素扫描）：左卷 x368–476（宽 108，其中 368–378 是卷缘亮弧）、右卷 x551–595（宽 44，其中 589–594 是卷缘亮边）、中央带基 x476–551（含竖直白刻线 x485/x559，不参与缩放）。
- 素材五件套（`gen_assets5.py`）：
  1. `cassette5_base.png`：原图整张，米色纸底透明（垫封面）、左右卷矩形 + 齿轮圆填小窗底色 (4,4,4)，文字 / 红黑条 / 小窗 / 白刻线 100% 原像素；
  2. `cassette5_l_glow.png`(11×128) / `cassette5_l_body.png`(97×128)：左卷亮弧与棕色主体，**亮弧定宽跟随**避免压缩时高光被压没；
  3. `cassette5_r_body.png`(38×128) / `cassette5_r_rim.png`(6×128)：右卷主体与亮边，亮边定宽跟随；
  4. `cassette5_hub_l/r.png`：齿轮中心 (284,288)/(677,287)、半径 80（径向亮度实测：r48–54 银齿、r56–86 黑盘），圆形蒙版抠原图。
- **View 重写**（`CarCassetteView.kt`）：层序 = 封面（clip 标签区 + 0x50 米白提亮）→ base → 两齿轮旋转 → 左右卷盘。卷盘用 `drawBitmap(bmp, null, RectF(x1,224,x2,352), paint)` 指定目标矩形做水平缩放：
  - 左卷：宽度 `108 → 48`，**右边缘钉死 476**，左边缘随进度右移；
  - 右卷：宽度 `44 → 104`，**左边缘钉死 551**，右边缘随进度右移；
  - 齿轮先画、卷盘后画 → 磁带变多时自然遮挡齿轮内侧一半（真实缠绕关系）。
- **验证**：`flutter analyze` 14 项既有提示无新增；release APK 24.7MB。
- **MuMu 实机**（`192.168.7.53:5555`）：APK md5 `bde5b3d90c76825908d649309e6ddc18`（25,848,905 B），覆盖安装成功；像素统计实证输送——y=370 行棕色段 45% 时左 18px/右 18px，98% 时左 11px/右 25px（左缩 7px、右增 7px）；间隔 6 秒两帧齿轮变化 30.63 / 26.71（同向旋转）；放大截图确认封面填满标签且 B/HD/POSITION NORMAL/90/Normal Bias 120μs EQ/A|60 全保留、小窗月牙纹理为原图质感、无白墙 / 无矩形硬边 / 无断层；logcat 零崩溃。
- 坑：右卷若整体拉伸会把 589–594 的卷缘亮边拉成「白墙」；左卷整体压缩会把 368–378 的亮弧压没——必须把亮弧 / 亮边拆成独立定宽切片。
- **无损移除清单**：删 `CarCassetteView.kt` + `res/drawable-nodpi/cassette5_*.png`（7 张）+ `CarPlayerActivity.kt` 中全部 `[CASSETTE_EXPERIMENT]` 块；旧版（v3/v4）素材与源码备份在 `build/cassette_assets/`。
- 状态：**未提交 / 未 push / 未打 tag / 未发版**。

**2026-11-21 续二十一（实验功能迭代，未发版）：磁带第四版——保持原图原汁原味 + 封面填标签纸但保留原文字 + 小窗齿轮动态帧**

- 触发：用户再提供磁带正视高清图 `clipboard-2026-11-21T07-22-42-935Z-21c033f6.jpg`（960×622），要求：①重新用这张图；②加入动效；③**保持图片原汁原味，特别是中心小窗的样子，用原图来制作动态帧**；④**标签纸用歌曲封面填满，但保留标签纸原始的文字和布局**。
- 关键设计转变：放弃第三版的极坐标重采样圆盘（改变了小窗月牙原样），改为**完全保留原图像素**：
  1. `cassette4_base.png`：原图整张，仅把米色纸底（颜色判定 r>175,g>160,b>145 暖色）与小窗胶囊 `[195,200,760,375] r85` 挖空；外壳 / 螺丝 / 红条 / 黑条 / 边框 / **全部标签文字** 100% 原像素保留；
  2. 专辑封面只填进米色标签区 `[66,90,900,440] r6`（位于 base 之下），叠 0x50 米白提亮层让黑字可读——文字天然覆盖在封面上，实现「封面填满 + 文字保留」；
  3. `cassette4_window.png`：原图中心小窗完整保留（月牙棕色卷盘 / 黑带基 / 白刻线 / 圆角边框），仅两个齿轮圆孔挖空；
  4. `cassette4_hub_l/r.png`：齿轮中心 (284,288)/(677,287)（霍夫圆实测），圆形蒙版抠原图，覆盖在小窗孔上同向旋转 `pos×45°/s`。
- **View 重写**（`CarCassetteView.kt`，坐标 960×622）：层序 = 封面（clip 标签区 + 米白提亮）→ base 原图 → 小窗原图层 → 两齿轮旋转。卷盘保持静态原图不动，动效只有齿轮，seek / 暂停 / 重建自动对齐。
- **无损移除清单更新**：删 `cassette4_*.png` 四张 + `CarCassetteView.kt` + `CarPlayerActivity.kt` 全部 `[CASSETTE_EXPERIMENT]` 块；第三版 `cassette3_*.png` 已从资源目录移除，备份在 `build/cassette_assets/`（`CarCassetteView.v3_backup.kt`）。
- **验证**：`flutter analyze`/`test` 无新增问题；release APK 编译成功；静态合成预览确认封面填标签、文字完整、小窗原样、齿轮同向。
- **MuMu 实机**（`192.168.7.53:5555`）：APK md5 `7c9bd7008e19013834fc3e6a7bbac9c5`（25,857,613 B / 24.7MB），覆盖安装成功；放大截图确认专辑封面填满米色标签（可见封面手写文字）且 B/HD/POSITION NORMAL/90/A|60/Normal Bias 全保留、小窗月牙卷盘与白刻线 100% 原图、齿轮清晰；间隔 8 秒两帧左齿轮变化 18.56 / 右齿轮 20.08（同向旋转实证）、卷盘区变化 0.0（原样保留实证）；logcat 零崩溃。
- 状态：**未提交 / 未 push / 未打 tag / 未发版**；真车机观感待用户评估。

**2026-11-21 续二十（实验功能迭代，未发版）：磁带第三版——换用户新图 + 动效部件全部照片抠图（细节不丢）**

- 触发：用户再提供磁带图 `clipboard-2026-11-21T06-34-17-694Z-6b1a9c08.jpg`（1909×1235，写实 A60/90 磁带，窗口内有真实棕色同心纹理卷盘），要求「用这个磁带图片重新替换，注意需要做动效的部分抠图细节不要丢失」。
- **素材重做**（脚本 `build/cassette_assets/gen_assets3.py`，源图 `ref3.jpg`）：
  1. `cassette3_body.png`：圆角矩形 x14~1895 / y2~1233 / r40 + 1.6px 羽化，白底透明，挖空凹槽胶囊 `[390,398,1520,718] r158`；红条 B·HD、米色标签文字、黑条 A|60、外壳螺丝全部照片原像素保留；
  2. `cassette3_hub_l/r.png`：卷轴中心 (563,565)/(1346,566) 各裁 228×228，**几何圆形蒙版直接裁原图**（不再用颜色阈值，银环/黑齿/中心轴细节完整保留）+ 1.4px 羽化；
  3. `cassette3_tape_l/r.png`：动效卷盘也用照片纹理——取观察窗内可见的真实棕色同心弧，极坐标沿单一高质量角度方向采样为 780×780 完整环（中心内孔 r118），纯径向采样避免色差楔形，棕色纹路来自照片非代码渐变。
- **View 重写**（`CarCassetteView.kt`，坐标改 1909×1235）：层序 = 外壳底图（凹槽挖空）→ 凹槽深色带基 → 中间棕色带+随进度输送的刻线 → 两卷真实纹理环 clip 在凹槽内（外半径 `390→150` / `150→390`，同向旋转）→ 两轮齿轮照片抠图**同向**旋转 `positionMs × 45°/s` → 专辑图 clip 到米色标签减凹槽。用 `BitmapShader` + `Matrix.setScale/postRotate/postTranslate` 实现卷盘缩放与旋转。
- **无损移除清单更新**：删除 `cassette3_*.png` 五张（整 `drawable-nodpi/` 目录可删）+ `CarCassetteView.kt` + `CarPlayerActivity.kt` 全部 `[CASSETTE_EXPERIMENT]` 块；上一版 `cassette2_*.png` 已从资源目录移除，备份留在 `build/cassette_assets/`。
- **验证**：`flutter analyze` 14 项既有提示无新增；`flutter test` 单独重跑全绿（并发跑 build 时 2 条 widget test 超时，串行后通过，非代码问题）；release APK 编译成功；静态三帧合成预览确认进度 0%/50%/100% 左右卷盘大小反转。
- **MuMu 实机**：adb 地址已变更为 **`192.168.7.53:5555`**（旧 `192.168.7.74:5555` 失效，配置显示 guest .189 亦非，扫描网段得出；本机 IP 192.168.7.127）。APK md5 `759d5de6bed8344a119edbcb3fc39e8a`（27,859,957 B / 26.6MB，versionCode 20282 / versionName 2026.11.21），覆盖安装成功。放大截图确认：新图外壳/螺丝/红条/A60/黑条完整、专辑图填入米色标签、两齿轮照片抠图细节清晰（银环+黑齿+中心轴）、卷盘棕色同心纹可见；间隔 8 秒两帧齿轮区变化 19.01/16.25（同向旋转实证）；seek 到 3:00/3:12 后左卷明显缩小、右卷明显扩大，棕色磁带左→右输送联动实证。logcat 无应用崩溃（唯一 Exception 来自 MuMu 自身 TaskTab）。
- 状态：**未提交 / 未 push / 未打 tag / 未发版**；真车机观感待用户评估。

**2026-11-21 续十七：发版 v2026.11.21（versionCode 20282，十一轮累计修复一次收口）**

- 触发：用户「发版」，并在流程中纠正「版本号应是 2026.11.21，之前的版本号变化规则改错了」——按 §6 `versionName = 发版日期`，今天是 11-21 且为当日首发，故 `versionName=2026.11.21`、tag `v2026.11.21`（不加 `.3` 后缀）；`versionCode` 20281→20282。
- **误建纠正**：起初沿用 `2026.11.20+20282` / tag `v2026.11.20.3` 并已 push 功能提交、建好 annotated tag；用户纠正后通过 GitHub API 删除该 tag（尚未建 Release、未上传资产，无外部引用，删除安全），改 `pubspec.yaml` 为 `2026.11.21+20282`、`app_config.dart` 的 `appVersion` 为 `2026.11.21`、`update.md` 头为 `## v2026.11.21`，重建 APK。按 §7.3 不改写已 push 历史，版本号变更以独立提交 `41a63db` 承载，tag 锚在该提交。
- **发版内容**：续六~续十六共十一轮累计修复——音量均衡由开场测定重构为音源整曲响度预置 + 双向归一化 + `volume=0` 哨兵修正 + 三档 +4dB + 实时增益元数据展示 + 端上整曲实测标定 + 删除旧开场测定路径；品牌更名「九九音乐」+ 全平台高清图标 + 关于页精简；车机歌词译文重叠 / 打断后无法播放 / 推荐歌单标题缺字三处 UI 修复；关于页删服务地址行。`update.md` 同步清理为仅最新 5 版（v2026.11.21 / .20.2 / .20.1 / .20 / .19）。
- **版本与产物**：`pubspec.yaml` `version: 2026.11.21+20282`，`app_config.dart` `appVersion='2026.11.21'` / `appVersionCode='20282'`；APK **25,318,297 B / md5 `c6f7376e71d32496a92463b8bea2e381`**，`aapt` 实证 `versionCode=20282 / versionName=2026.11.21 / application-label='九九音乐'`，`apksigner` 实证 `CN=KA Music Release` / SHA-256 `76a87e47…`（与线上同证书可覆盖安装）。
- **验证**：`flutter analyze` 14 项既有提示无新增；`flutter test` 195 全绿（含 1 条打断回归测试）；`git diff --check` 干净；MuMu 覆盖安装 md5 与本地一致、冷启动渲染正常（应用名「九九音乐」、设置页与播放器面板均正常）。
- **流程与结果**：功能提交 `1c1c360` → push master → （误建/删 tag）→ 版本号修正提交 `41a63db` → push master → Git Data API 建 annotated tag `v2026.11.21`（object `08d1029b`）→ Release API（id `452981983`，正文 1781 字符 markdown，`make_latest=true`）→ `uploads.github.com` 上传 `app-release.apk`（asset `772685350`，`state=uploaded`）→ `GET /releases/latest` 返回 `v2026.11.21` ✅。
- 状态：**已发版**。真车机逐曲听感仍未实测（MuMu 已验证功能链）。

**2026-11-21 续十六：关于页删服务地址 + 推荐歌单标题字缺失（未发版，工作区未提交）**

- 触发：用户先要求「把关于里的服务地址这行也删掉」，随后追加「推荐里的推荐歌单字体有点不和谐，导致有的字缺失」。
- **关于页**：`lib/ui/pages/about_page.dart` 信息区删掉 `_InfoRow(label: '服务地址', ...)`（原引用 `AppConfig.hasCustomBaseUrl / customBaseUrl / apiBaseUrl`），仅保留应用名称 / 当前版本 / 作者三行。
- **推荐歌单字缺失根因**：`lib/ui/pages/home_page.dart` 的 `_PlaylistCard` 标题是全站唯一用 `titleSmall.copyWith(fontWeight: w800, height: 1.16)` 且套在固定 `SizedBox(height: 40)` 里的两行文本——字重比同页其它卡片（w700）突兀不和谐；`16×1.16×2≈37px` 勉强塞进 40px，系统/车机字体一旦放大（`TextScaler` 或 `carModeFontScaleFactor=1.12`）第二行下半截即被卡片 `ClipRRect` 裁掉，表现为「字缺失」。
- **修复**：去掉固定高度 `SizedBox`，标题自适应两行；删掉 `height: 1.16` 回到主题默认 `1.4`；`w800 → w700` 与同页新歌速递/新碟/推荐歌曲卡片统一。
- **验证**：`flutter analyze` 14 项既有提示无新增；`git diff --check` OK；release APK 重建 + 正式签名校验通过。MuMu 实机：推荐歌单 6 张卡标题两行完整无裁切、字重与其它卡片统一；关于页信息卡片仅剩三行、服务地址消失、作者为「小埋-XiaoMai，小康，其他Github开发者」。

**2026-11-21 续十五：车机歌词译文重叠 + 打断后无法点播放（未发版，工作区未提交）**

- 触发：用户反馈「车机全屏版歌词有翻译时译文和歌词重叠；播放器被别的应用打断停止后切回来无法点播放」。
- **问题 1 根因**：`CarLyricView.kt` 里 `invalidateLayout()` 把带译文行块算成 `主行高 + 译行高 + 6dp`，但 `onDraw()` 仍用 `baselineIn()` 把主行**垂直居中**到整个行块，主行字形下沿下移约半个译行块；而 `drawTranslation()` 仍按「主行贴顶 + 主行高 + descent + 4dp」定位译文基线，两套坐标系冲突，译文上沿反超主行下沿约 38px，必然重叠。
- **修复**：①新增 `mainBaseline()`：带译文的行主行贴顶（`top - ascent`），无译文行保持原居中视觉；②译文基线改为 `lineTop + 主行高 + translationGapPx() - transFm.ascent`，使译文字形顶部恰为「主行下沿 + 6dp」；③把行高计算改用 `transActivePaint.fontMetrics` 的真实字高，间距统一走 `translationGapPx()`，布局与绘制共用一套度量，杜绝再次漂移。
- **问题 2 根因**：`audio_session` 打断事件只收到 `begin`、没有 `end` 时（对方 App 抢焦点后未 abandon / 切后台期间 end 丢失），`_isAudioInterrupted` 与 `_interruptionRequiresPause` 永久为真；用户点播放时 `togglePlay → _handleManualPlay()` 不清这两个标志，`_startPlayback()` 守卫静默 return，表现为「切回来点播放没反应」。按钮本身 `onPressed` 恒为 `togglePlay`，并非被禁用。
- **修复**：①`_handleManualPlay()` 清掉残留 `_isAudioInterrupted` / `_interruptionRequiresPause`（用户主动播放 = 明确重新夺焦点；加载中的旧请求若遇新打断，begin 会再次置位，不影响原保护）；②`togglePlay()` 起播传 `allowDuringInterruption: true`，给手动意图逃生通道；③`_startPlayback()` 被守卫拦截时打 debug 日志，不再静默失败。
- **验证**：`flutter analyze` 14 项既有提示无新增；`flutter test` 195 全绿（新增 1 条「打断只收到 begin 无 end 后手动播放仍成功」回归测试）；`git diff --check` OK；release APK 构建 + 正式签名校验通过。MuMu 实机：带译文歌词截图确认大小字分离无重叠；用网易云音乐抢焦点使本 App 暂停后切回点播放，日志 `start-attempt=1 stable`、MediaSession 由 PAUSED→PLAYING，恢复成功。

**2026-11-21 续十四：残留排查 + 全平台旧 LOGO 图标统一换新（未发版，工作区未提交）**

- 触发：用户要求「检查应用名改九九音乐后是否还有 KA Music 名称和 LOGO 残留；用新提供的透明底 LOGO，要高清」。
- **名称残留排查结论**：`git grep -i "KA Music"` 全仓仅 `HANDOVER.md` 命中 8 处，且全部是**历史发版记录 / 刻意保留的技术身份说明**（签名证书 `CN=KA Music Release`、日志前缀替换说明、旧产物 md5 段落），**App 代码 / 资源 / 多平台工程零残留**；`application-label` 已实证为「九九音乐」。`kgka` 系列（包名 / MethodChannel / Deep Link / `KA_MUSIC_*` 环境变量 / 仓库名 / artifact 名）是有意不动的技术标识，与品牌名无关，改了会断升级与车机联动。
- **LOGO 残留排查结论**：续十三只换了 Android mipmap 与关于页 `logo.png`；以下 8 类资源仍是旧 LOGO（蓝色二次元女孩 / 蓝色 K 形几何图），本轮全部替换：
  | 资源 | 旧内容 | 处理 |
  |---|---|---|
  | `ic_launcher-playstore.png` | 蓝色二次元女孩 | 换新圆角透明高清 |
  | `ic_launcher_monochrome.png` | 灰底音符（无任何代码引用，两个 adaptive XML 已去掉 `<monochrome>`） | **删除**，不留旧残件 |
  | iOS `AppIcon.appiconset` 15 张 | 蓝色 K 形 | 换新不透明渐变填满（系统自行圆角） |
  | macOS `AppIcon.appiconset` 7 张 | 蓝色 K 形 | 换新圆角透明 |
  | Web `favicon` + `Icon-192/512` + `Icon-maskable-192/512` | 蓝色 K 形 | 换新（maskable 主体收安全区） |
  | Windows `app_icon.ico` | 蓝色 K 形 | 换新 6 尺寸 ICO |
- **新源图实证**：用户提供的「透明底」文件实际是 **1920×1920 JPEG / RGB / 无 alpha 通道、四角纯白**，与上一轮源图逐像素差异仅 0.14%（0.96/0.90/1.00 平均通道差）——是同图重导出。透明底由本轮几何 mask 生成，而非源文件自带。
- **图标工艺（本轮重做）**：4× 超采样圆角 mask + 腐蚀 + 二值化切白底；9 点精确渐变 stops 拟合源图，消除自适应前景的方块边界；**色差主体提取（阈值 46）+ 内缩圆角区**把源图自身圆角白弧剔除，再叠到纯渐变底上——解决「白弧 / 淡黄横带 / 误判紫斑」三种伪影；主体收进中心 72% 保证数字「9」不被圆形遮罩裁掉。全部输出无损 WebP / 优化 PNG / 6 尺寸 ICO。
- **关于 MuMu 窗口标签仍显示「KA Music」+ 旧图标**：用户截图里的「车机 / 浏览器 / KA Music」是 **MuMu 宿主（nx_main）自己的多窗口标签栏**，不是 Android 系统层。APK 侧已用 `aapt dump badging` 实证 `application-label:'九九音乐'`，桌面图标、抽屉标签、关于页全是新图新名；MuMu 宿主在应用首次安装时把 label/icon 缓存进自己的窗口标签数据库，覆盖安装同包名同签名不会刷新这份缓存，所以旧标签持续显示。属**模拟器宿主缓存**，非 App 代码问题；根治需在 MuMu 里关闭该窗口标签后从桌面重新打开，或卸载应用（会丢数据）后重装。**注意**：尝试 `MuMuManager control restart -v 1` 触发了宿主自动更新（V6.8.14→V6.8.17），更新期间 `mainnx connect failed`、实例无法启动，待宿主更新完成再验证。
- **更新日志清理**：按用户要求 `update.md` 只保留最新 5 个版本（待发布 + `v2026.11.20.2` / `.1` / `v2026.11.20` / `v2026.11.19` / `v2026.10.31`），删掉 `v2026.10.29` 及更早全部历史（原 433 行 → 141 行，删除 9452 字符）。`ChangelogVersion.parse` 按 `## vX.X.X` 切块，关于页现在只显示这 5 张版本卡。
- 验证：`flutter analyze --no-pub` 14 项既有 info/warning 无新增；`flutter test --no-pub` 194 项全绿（测试日志已显示 `[九九音乐]` 前缀）；`git diff --check` OK；`git grep -i "KA Music"` 在 App 代码 / 资源 / 多平台工程零命中；`flutter build apk --release --no-pub` 成功（Gradle 68.6s / 48.4s，Kotlin 编译通过）；`aapt dump badging` 实证 `application-label:'九九音乐'` / `versionCode=20281` / `versionName=2026.11.20`；`apksigner verify` 实证 `CN=KA Music Release` / SHA-256 `76a87e47…`（刻意不改，与线上同证书可覆盖安装）。
- **MuMu 标签缓存实证解决**：`control restart -v 1` 触发宿主 6.8.14→6.8.17 + Android 15 镜像 15.8.17 更新，期间 `mainnx connect failed`；等待宿主自动更新完成后重新启动实例、覆盖安装、`app close` 关旧任务、`app launch` 重开，宿主窗口截图（PowerShell `CopyFromScreen` 抓 `MuMuNxDevice` 主窗口）实证标签栏已由「KA Music + 旧图标」变为「九九音乐 + 橙粉紫耳机小孩新图标」。结论：旧标签是 MuMu 宿主窗口元数据缓存，与 APK 无关，重启宿主 / 重开任务即刷新。
- **关于页日志实证**：MuMu 关于页截图确认 5 张版本卡（v2026.11.20.2 / .1 / v2026.11.20 / v2026.11.19 / v2026.10.31；因 Dart 正则只匹配到三段版本号，界面上前三张显示为 `v2026.11.20`），最后一张为 `v2026.10.31`，无更早版本；静态分析解析器输出亦为 5 张卡。logcat 零 `FATAL` / `EXCEPTION CAUGHT` / `FlutterError` / `RenderFlex` / `AndroidRuntime` / `XmlPullParserException`。
- MuMu 车机实例实跑（截图取证）：覆盖安装 + 冷启动正常；桌面图标为橙粉紫渐变耳机小孩（含音符与数字「9」），标签「九九音乐」，清晰锐利、无白边无旧蓝色 K 残留；关于页 Logo 同款新图、无「检查更新」按钮、作者「小埋-XiaoMai，小康，其他Github开发者」、无 GitHub 行、应用名「九九音乐」；logcat 零 `FATAL` / `EXCEPTION CAUGHT` / `FlutterError` / `RenderFlex` / `AndroidRuntime` / `XmlPullParserException`。

**2026-11-20 续十三：品牌更名「九九音乐」+ 全新高清图标 + 关于页精简（未发版，工作区未提交）**

- 触发：用户要求「应用名称全局改为九九音乐 / 去除检查更新按钮 / 关于页小康前置、去掉 GitHub 行 / 换成提供的新图标且要高清」。
- **名称**：`AndroidManifest.xml` `android:label`、`AppConfig.appName` / `downloadDirName`、通知渠道名、默认昵称、提示文案、原生通知标题、日志前缀 `[KA Music]`→`[九九音乐]`，共 19 个 Dart/Kotlin 源文件 76 处（字节级替换，行尾不变）。另同步 `README.md`、`.github/workflows/*`（含 iOS PlistBuddy 显示名与 artifact 名）、`ios/Runner/Info.plist`、`macos/Runner/Configs/AppInfo.xcconfig`、`web/index.html` / `manifest.json`、`windows/runner/Runner.rc` / `main.cpp`（后者用 `\u` 转义规避 MSVC ANSI 代码页乱码）、`test/log_service_test.dart` 断言、`scripts/build-android.bat`。
- **刻意不改**：`applicationId=com.hoilai.mm.music`、MethodChannel `kgka_music_hl/*`、Deep Link `kgka://`、编译期环境变量 `KA_MUSIC_*`、Git 仓库名与 `origin`/`upstream`、签名证书 `CN=KA Music Release`（历史文档里的证书描述保持原样）。改名不能触碰升级身份与原生通道，否则覆盖安装 / 车机联动会断。
- **关于页**：删除「检查更新 / 暂不支持检查更新」按钮整块及 `AppUpdateService` / `app_update_widgets` / `url_launcher` / `toast` / `music_api` 五个 import、`_repositoryUri` / `_openRepository` / `_InfoLinkRow`；`AboutPage` 改为无参构造（`settings_page.dart` 调用改 `const AboutPage()`），设置页「关于」副标题固定为「版本与更新日志」。作者改为 `小埋-XiaoMai，小康，其他Github开发者`；删 GitHub 行。首页 `home_page.dart` 的自动更新检查**保留**，用户仍能收到新版本提醒。
- **图标**：以用户提供的 1920×1920 JPG 为源，几何圆角 mask（4× 超采样 + 5px 腐蚀 + 二值化）切掉白底，边缘环带近白像素替换为渐变色；生成 5 个密度 `ic_launcher.webp`（48/72/96/144/192，无损 WebP）与 `ic_launcher_foreground.webp`（108/162/216/324/432，无损）；`ic_launcher_round.webp` 同步。adaptive 前景用**纯数学三段渐变**（避免采到源图黄色音符造成横带）+ 主体收进中心 72% + 边缘像素复制延伸，消除白边与拼接色带，并保证数字「9」落在系统安全区。`mipmap-anydpi-v26` 两个 XML 统一为 background+foreground、去掉 monochrome；`ic_launcher_background.xml` 绿色网格改为暖橙纯色。`lib/assets/logo.png` 换 1024px 高清圆角透明版。
- 行为零变化：AGC / 三档 / 双向归一化 / 播放链路全部不动。
- 验证：`flutter analyze --no-pub` 14 项既有 info/warning 无新增；`flutter test --no-pub` 194 项全绿（日志前缀断言已同步）；`git diff --check` OK；`flutter build apk --release --no-pub` 成功（Gradle 51.7s，Kotlin 编译通过）；`aapt dump badging` 实证 `application-label:'九九音乐'`、`versionCode=20281 / versionName=2026.11.20`；`apksigner verify` 实证 `CN=KA Music Release` / SHA-256 `76a87e47…`，与线上同证书可覆盖安装。
- MuMu 车机实例实跑（截图取证）：覆盖安装 + 冷启动正常；首页左上角与应用内均显示「九九音乐」；桌面图标为全新圆角橙粉紫渐变的耳机小孩（含音符与数字「9」），标签「九九音乐」，清晰锐利无白边；设置页「关于」副标题为「版本与更新日志」；关于页无「检查更新」按钮、无 GitHub 行、作者为「小埋-XiaoMai，小康，其他Github开发者」、Logo 为新图标；logcat 零 `FATAL` / `EXCEPTION CAUGHT` / `FlutterError` / `RenderFlex` / `XmlPullParserException`；模拟器内 MediaSession 正常播放（FLAC 解码日志与播放状态均正常）。

**2026-11-20 续十二：删除开场 4.8 秒测定回退路径（未发版，工作区未提交）**

- 触发：用户指出「还保留但已不走的回退路径如果不再需要可以清理掉」。
- **先核实可达性再动手**：把 `agcLocked` 清成 false 的入口只有 `configureVolumeNormalization`（`!preserveLockedGain`）、`setAgcActive`、`stopLoudnessAgc`、`applyPresetGain` 内部。逐条核对调用点：

| 场景 | 清锁后是否立即重新预置 |
|---|---|
| `playSong` 切歌 | 是：`await _applyPresetGainForCurrentSong()` 在 `_startPlayback` 之前 |
| 冷启动 `prepareRestoredSong` | 是：同一串行队列内 `await` 预置 |
| 开音量均衡开关 | 是：`_applyVolumeNormalization()` 后 `await` 预置 |
| fixed → auto | 是：`setAgcActive` 后 `await` 预置 |
| 改目标响度档位 | 直接走预置重算，不经 configure |
| 蓝牙/USB 会话重建 | `agcLocked=true` 时 configure 保留已锁定增益，不清锁 |
| `setVolumeGainDb` / 冷启早期 configure | 可能清锁 → 中间态为中性 0dB，等下一次预置 |

  又因 `_presetGainForVolume` 永不返回 null（`validLoudnessDb` 判空后回退曲库先验 -10.7），`resetAgcForTrackChange` 的 `presetGainDb` 恒有值 → **开场测定分支不可达**，删除不影响任何播放路径。
- 原生（`MainActivity.kt`）删除：`agcLoudnessWindow` / `agcWindowCount` / `agcWindowIndex` / `agcMeasureCycles` / `agcRepresentativeDb` / `agcPresetLocked`；常量 `AGC_DECIDE_CYCLES=12` / `AGC_PERCENTILE=0.80f` / `AGC_MIN_GAIN_DB=0` / `AGC_MAX_GAIN_DB=18`（后两者仅服务于「只补不减」回退）；函数 `currentLoudnessPercentile()`；`onAgcMeasuredRms` 里整段 `if (!agcLocked) { P80 上包络 → desired → 冻结 }` 与日志中的 `p80=` / `cycles=` / `track locked`；`resetAgcForTrackChange` 的 `presetGainDb == null` 分支与 `gainDb` 参数，签名简化为 `(presetGainDb: Float, targetRmsDb: Float?)`。
- `resetAgcTrackEstimate()` 改名 **`resetAgcGainState()`**，只重置 `decision / desired / locked / targetAdjusting`；不再有窗口、上包络、测量计数。`setAgcTarget` 的 clamp 下限统一 `AGC_PRESET_MIN_GAIN_DB=-24`（不再按锁定来源区分）；`getAgcStatus` 不再返回 `preset`。所有调用点与注释同步。
- **保留**：整曲 RMS 累积（续十一，独立于 `agcActive`/`agcLocked`）、`consumeTrackRms`、改档平滑逼近（`AGC_FAST_RISE_DB` / `AGC_MAX_STEP_DB` / `agcTargetAdjusting`）、`setAgcTarget` 轻量通道、MBC 透明增益级 + Limiter、configure 会话重建保留已锁定增益、Visualizer 常驻生命周期。
- Dart（`audio_effects_service.dart`）：`resetAgcForTrackChange` 的 `presetGainDb` 改为 `required`、删 `gainDb`；`AgcStatus` 删 `preset` 字段（构造 / `copyWith` / `fromMap`）。`player_controller.dart` 调用点删 `gainDb: 0`，相关注释统一改为「续十二已删除开场测定路径」。
- UI（`settings_page.dart`）：四态改三态 + 一个中性态——「已按整曲响度锁定 / 已按端上整曲实测锁定 / 已按曲库均值预估锁定 / 等待预置增益」；删「开场快速测定中」「已锁定本曲增益」；`status == null` 时改「自动增益状态未就绪…」。
- **行为变化：增益算法与所有数值零变化**（-16/-12/-8、`[-24,+15]`、`-10.7` 先验、`gain = T − L`、双向归一化、`agcDecisionDb = target − preset`）。唯一差异是「未锁定的中间态」：从「开场 4.8 秒 P80 测定、只补不减推到 +15dB」变成中性 0dB 等预置——更短、更保守，且不再有长前奏误判。
- 验证：`flutter analyze --no-pub` 14 项既有 info/warning、无新增；`git diff --check` 干净；`flutter build apk --release --no-pub` 成功（Gradle assembleRelease 97.4s，Kotlin 编译通过；仅 Gradle 8.14 / AGP 8.11.1 / Kotlin 2.2.20 即将不再受支持的既有 warning），产物 `build/app/outputs/flutter-apk/app-release.apk` **26,505,573 B / md5 `0feac023a7ca4cf983293ec605de6e9a`**（23:35 以最终源码重建，versionCode 仍 20281）。
  - MuMu 车机实例（index 1 / Android 15）覆盖安装成功（`{"package":"com.hoilai.mm.music"}`）、冷启动正常（`flutterEngine warmed up`、Impeller Vulkan、SuperLyric 注册），零 `FATAL` / `EXCEPTION CAUGHT` / `RenderFlex` / `FlutterError` / `XmlPullParserException`。
  - **未取证**：AGC 运行期日志（`configure` / `resetAgcForTrackChange` / `loudness preset`）。本次模拟器未恢复出可播放歌曲、deep link 也未能让 MediaSession 离开 `state=NONE`；`audioSessionId` 未建立时 `configureVolumeNormalization` 按设计直接 `return false`（不打日志），故没拿到运行期增益链路日志。与被删分支无关（该分支本就不可达），装车正常播放时按需复核。
  - 备注：为在模拟器里开启均衡曾手工注入 prefs，第一次 `sed` 破坏了 XML，已用 base64 重写为最小合法 XML 修复（含 `enabled=true` / `mode=auto` / `level=standard`）；副作用是清空了该**测试实例**的歌词/队列缓存，不影响代码与真机数据。
- 状态：7 文件未提交 / 未 push / 未打 tag / 未发 Release，versionCode 20281。

**2026-11-20 续十一：无整曲响度元数据的歌改用「端上整曲实测 + 自适应口径标定」（未发版，工作区未提交）**

- 触发：用户问「对于没有整曲响度元数据的歌曲，如何得到最准确的响度」，选择路线 B+C。
- 三条实证（20:56 复查）：
  1. 抽样中 7 首 `volume=0` 的新歌 `volume_peak` **也是 0** → 用 peak − 峰均比 11.1 dB 反推 volume 的路被堵死；
  2. 19:5x → 20:56 复查，7 首仍全部返回 0 → 音源补齐是小时~天级批处理，不是分钟级，只能当后台慢补；
  3. `MainActivity.kt:1247` 已实测 **Visualizer 读数不含 postGain** → 现有每 400ms 的 `getMeasurementPeakRms` 采样就是原始素材电平，无需反算增益、无需额外解码器。
- 核心判断：「首次播放就准 / 整曲增益不变 / 不额外解码」三者不可兼得。所以**不改进开场测定**，而是把测量时机挪出开播瞬间：整首歌播完累计真值写缓存，让「无元数据」只是一次性冷启动状态。
- **MuMu 实证修正（21:2x）**：初版 18 秒短窗口下，三首不同响度歌的 `volume − 端上 rms` 分别为 +6.27 / +14.04 / +3.46 dB（发如雪两次 +12.54 / +14.04），**离散达 10 dB**，比曲库先验 ±2.67 dB 还差。根因与「长前奏开场测定误判」相同：短片段不代表整曲。因此：
  - 结算门槛从「≥60s 且 ≥50% 曲长」收紧为「**曲长已知且 ≥85% 曲长**」，曲长未知一律不结算；
  - 新增 `calibrationReady`（样本 ≥3 且 delta 的 MAD ≤ 2.5 dB），**未就绪时不写端上实测缓存**——否则 offset=0 会把估算值带偏十几 dB，下次播放反而被推高，比继续用先验更糟；
  - UI 显示「已就绪 / 未就绪，仍用先验」。
  - **长窗口实证（21:27）**：「今天」（volume -17.5）播 150 秒、376 个有效样本后 `rms=-20.75`，delta 收敛到 **+3.25 dB**（同曲 18 秒窗口为 +6.27 dB），初步支持「偏置近似常数」。但只有单点，多曲稳定性仍待实车验证；短窗口误差达 10dB，**门槛不可放宽**。
- 原生（`MainActivity.kt`）：
  - 新增 `trackRmsPowerSum` / `trackRmsSamples`，在 `onAgcMeasuredRms` 中**独立于 `agcActive` 与 `agcLocked`** 累积（fixed 模式与锁定后仍采），静音沿用 `AGC_SILENCE_RMS_DB=-55dBFS` 门限；**线性功率域**累加 `Σ10^(dB/10)`，避免对 dB 取算术平均系统性偏低 1~3 dB。
  - 新增通道方法 `consumeTrackRms()`：返回 `{rmsDb = 10·log10(sum/samples), samples}` 并清空；`getAgcStatus` 加 `trackRmsSamples` 便于诊断。
  - `resetAgcTrackEstimate` / `resetAgcForTrackChange` **不清空**整曲累积（改档、切模式仍属同一首歌），只由 consume 结算。
- Dart 服务层（`audio_effects_service.dart`）：`TrackRmsResult`（`effectiveSeconds = samples × 0.4`）与 `consumeTrackRms()`。
- 控制器（`player_controller.dart`）：
  - `playSong` **最开头**（`currentSong` / `duration` 仍是旧歌）`await _settlePreviousTrackRms()` 结算上一曲：**曲长已知且 `effectiveSec ≥ 60s` 且 `≥ 85% 曲长`** 才落盘。门槛从初版 50% 收紧，依据见上方实证。
  - **自适应口径标定**：上一曲电平来自音源官方（本次 `url` 实测，或缓存里标注 `url` 的值）时记 `delta = volume − 端上整曲 RMS`，保存最近 20 个样本取**滑动中位数**作为全局偏置 `calibrationOffsetDb`（样本 <3 时为 0）。实测多数重播走 `cache`，只认本次实测会长期攒不够样本；端上实测缓存则**不参与**标定（delta≈0 会稀释中位数）。音源口径未公开且可能调整，自适应比写死常量可靠。
  - 上一曲无任何元数据时用 `rms + offset` 估算并写缓存，来源 `measured`；**第二次播放即按端上整曲实测预置**，不再依赖曲库先验或开场测定。
  - 缓存新增来源表 `settings.song_loudness_sources`（hash→`url`/`measured`），旧数据缺失一律按 `url` 兼容；`_rememberSongLoudness` 按 `_sourceRank`（url 3 > measured 2）决定覆盖，**音源官方值可覆盖端上实测值，反之不行**。
  - `_warmLoudnessMetadata`（路线 C）去掉 `containsKey` 早退，改为「仅非 url 来源 + 30 分钟退避」补拉：音源补齐后自动升级为官方值；`_resolvePlayUrl` 成功时记一次尝试时间，避免刚请求过又重复打接口。播放路径对所有无实测曲都 `unawaited` 触发一次。
  - `SongLoudnessSource` 增加 `measured`；`SongLoudnessMeta.isEstimate` 改按来源判断；`currentSongLoudnessMeta` 带出标定偏置与样本数。
- UI（`settings_page.dart`）：状态四态区分「已按整曲响度锁定 / 已按端上整曲实测锁定 / 已按曲库均值预估锁定 / 开场测定」（续十二已改为「等待预置增益」，见上节）；详情卡加「口径标定偏置（全局）」与 `n`；底部说明按 url / measured / cache / fallback 四种来源分别措辞，**不把端上估算说成音源官方实测**。
- 不变：增益算法、三档 -16/-12/-8、`[-24,+15]`、`_fallbackSongVolumeDb=-10.7`、双向归一化、`agcDecisionDb = target − preset`、开场测定路径（**续十二已删除**，见上节）、原生 Visualizer / DynamicsProcessing 生命周期。
- 局限：首次播放仍用先验（物理上无法既准又不动增益）；`volume` 口径未公开，标定偏置只能事后逼近；**只有基本播完整首的歌才结算**，切歌频繁的曲目可能长期不收敛；音源补齐时间不可控。实测短窗口误差可达 10dB，**切勿放宽门槛回到 50% 或更短**。
- 验证（MuMu 车机实例，Android 15，21:29 覆盖安装）：
  - 冷启 `consumeTrackRms: rmsDb=null samples=0`；`volume=0` 新歌「孤星」`preset=-1.3 source=fallback:-10.7`；`AGC preserved locked gain across configure: gain=-1.3 preset=true`；切歌 `consumeTrackRms: rmsDb=-16.36 samples=36`（18 秒短窗口，被 85% 门槛挡住，未写缓存）。
  - **完整播放闭环前半段**（21:30~21:34，播「今天」222 秒有效 / 555 样本）：`consumeTrackRms rms=-20.05 samples=555` → `loudness calibration delta=2.55 url=-17.5 deviceRms=-20.1 offset=0.00`，证明 85% 门槛、cache(url) 参与标定、delta 落盘均工作；与旧 APK 另一次长窗口 +3.25 dB 相差 **0.7 dB**，初步支持「偏置近似常数」。`offset=0.00` 是因为样本数 1 < 3，`calibrationReady=false`，符合设计。
  - 零 `EXCEPTION CAUGHT / RenderFlex / FlutterError / FATAL`、零 `AGC pulse`、零 `track locked`、进程存活。
  - **未实跑留证**：写端上实测缓存 → 下次播放 `source=measured` 的完整闭环，需攒够 ≥3 个标定样本且 MAD ≤ 2.5 dB（约 3 首完整播放）。逻辑已审查、`calibrationReady` 守卫已挡住 offset=0 污染，等实车自然收敛。
- `flutter analyze --no-pub` 14 项既有 info/warning、无新增；`flutter build apk --release --no-pub` 成功（Gradle 72.4s）；`git diff --check` 干净、`pubspec.lock` 未改写。
- 状态：7 文件未提交 / 未 push / 未打 tag / 未发 Release，versionCode 20281。

**2026-11-20 续十：「实时增益」增加显示当前歌曲响度元数据（未发版，工作区未提交）**

- 触发：用户要求「实时增益里增加显示当前歌曲的元数据」。此前设置页只显示一行「当前增益 / 瞬时电平 / 锁定来源」，想确认某首歌到底用没用音源 `volume`、用了多少增益，只能抓 logcat；车上无法直接自查。
- 原则：**只读展示，不碰增益链路**。`_presetGainForVolume`、原生 `applyPresetGain`、三档目标值、`[-24,+15]`、缓存键、`agcDecisionDb` 反推全部不动；新增的 getter 只把已有状态组装成快照。UI 上的「预置增益」直接调用 `_presetGainForVolume`，保证显示值与真正下发值恒一致（改档后也即时反映）。
- 数据层（`player_controller.dart`）：
  - 新增 `SongLoudnessSource { url, cache, fallback }` 与只读快照类 `SongLoudnessMeta`（歌名 / 歌手 / hash / 平台 / 来源 / `volume` / `volume_peak` / `crest` / 实际采用电平 / 先验值 / 目标响度 / 预置增益），附 `sourceLabel`、`songSourceLabel`、`crestDb`、`isEstimate`。
  - 新增 `_currentSongVolumePeakDb`、`_currentSongLoudnessSource`；此前 controller 只留 `volume`，`volume_peak` 在 `PlayUrl` 里未留存，本次补齐（仅展示，基准未公开，不用于削波保护）。
  - 新增 `_captureSongLoudnessMeta(song, playUrl)` 统一在**两处切歌点**（`playSong` / `prepareRestoredSong`）采集，优先级与 `_songVolumeDb` 一致：本次音源实测 > 历史缓存 > 无元数据；同时打印 `loudness meta source=… volume=… peak=…` 便于实跑核对。
  - public getter `currentSongLoudnessMeta` 供设置页读取。
- UI（`settings_page.dart` 的 `_AgcLiveTile`）：
  - subtitle 固定第二行给出**元数据摘要**：`歌名 · -14.3 dBFS（音源实测） · 点按查看详情`；无元数据时显示 `无元数据 · 用先验 -10.7 dBFS`。
  - 点按 tile 展开 / 收起完整卡片，三组键值对齐：**当前歌曲**（曲目 / 来源 / hash）、**响度元数据**（`volume` / `volume_peak` / `crest`）、**增益推导**（目标 T / 实际采用电平 / 预置增益 = T − 电平 / 会话增益与瞬时电平）；底部一句说明实测或先验兜底，绝不把估算说成实测。
  - 原 2 秒 AGC 轮询在展开时额外 `setState`，保证切歌或响度补拉（不一定伴随 `notifyListeners`）时详情不会停在上一首；收起时不额外重建。
- 验证（MuMu 车机实例，Android 15，20:39 覆盖安装后 `am start -a VIEW -d kgka://play?keyword=孤星` 冷启）：
  - 有元数据歌 `Lonestar`：`loudness meta source=url volume=-14.8 peak=-0.2 hash=DE3318FB…` → `loudness preset=2.8 source=measured:-14.8 target=-12.0`（峰均比 14.6 dB）；
  - `volume=0` 新歌「孤星」：`loudness meta source=fallback volume=none peak=none` → `loudness preset=-1.3 source=fallback:-10.7 target=-12.0`；
  - 两条路径都 `resetAgcForTrackChange: preset=… (source=precomputed gain) target=-12.0 agcActive=true`，`configure ... targetRmsDb=-12.0`；零 `AGC pulse`、零 `track locked`、零 `EXCEPTION CAUGHT / RenderFlex / FlutterError / FATAL`，进程存活。
  - UI 展开面板未能截图留证：模拟器有强制更新弹窗，`input keyevent 4` 与 `input tap` 均无法穿透，MuMu 无 uiautomator。已用 `screencap` + `base64` 成功导出屏幕（确认 App 前台渲染正常），但无法自动点到设置页；`Container(width: double.infinity)` 位于 tight-width 的 `_SettingsSection` 列表内（与现有 `_SettingsTile` 的 `Row + Expanded` 同约束），无 unbounded 风险。建议装车后手动点一次「实时增益」确认展开。
- `flutter analyze --no-pub` 14 项既有 info/warning、无新增；`flutter build apk --release --no-pub` 成功（Gradle assembleRelease 69.0s）；`pubspec.lock` 未改写。
- 状态：仍为 7 文件未提交 / 未 push / 未打 tag / 未发 Release，versionCode 20281。

**2026-11-20 续九：三档目标响度整体 +4 dB，按实车听感对齐网易云（未发版，工作区未提交）**

- 触发：用户实车反馈「标准选 -16 就感觉声音比网易云小，只有选 -12 那档才感觉和网易云靠近」。这推翻了续八「三档不调整」的前提——续八只依据曲库统计与理论峰值余量，缺实车听感这一最终判据。
- 决策：三档整体 +4 dB → 轻柔 **-16** / 标准 **-12** / 响亮 **-8** dBFS（等效 ≈ -14 / -10 / -6 LUFS），保持 4 dB 等间距。用户日常实际使用的 -12 电平**完全不变**，只是从「响亮」改名为「标准」，因此本次调整不引入任何新的听感风险；多出的 -8 是可选档。
- 峰值实算（143 首有效样本，`volume_peak − volume` 中位 11.1 dB、范围 5.4–16.2）：

  | T | 输出峰值 > 0 dBFS | 触发 limiter（> −1 dBTP） | 最大输出峰值 | `[−24,+15]` clamp |
  |---|---|---|---|---|
  | −16（原标准 / 新轻柔） | 1% | 5% | +0.2 | 0 |
  | −12（新标准） | 36% | 50% | +4.2 | 0 |
  | −11 | 50% | 76% | +5.2 | 0 |
  | −8（新响亮） | 99% | 99% | +8.2 | 1 |

  说明：`volume_peak` 口径未公开（存在正值），以上按两字段同口径相减估算。MBC 在 limiter **之前**（`MainActivity.kt:1203`），越过的峰值由 limiter（threshold −1 dBFS / attack 0.3ms / release 50ms）兜住，是动态压缩而非硬削波；车机噪音环境下实车听感可接受。上一轮把削波风险说得过重，此处按实车证据更正。
- 关键认知：把整体输出推高 4 dB，无论改 `targetRmsDb` 还是在后级另加「车机音量补偿」，**物理上完全等价**，都一样吃峰值余量；不存在「保留 -16 的动态 + -12 的响度」的无损方案。因此直接改档位实现，不引入新参数链路（不过度设计）。
- 为何网易云比 −14 LUFS 响：Spotify / YouTube / Tidal / Amazon 回放参考 −14 LUFS、Apple Music −16 LUFS；网易云 / QQ 音乐**未公开**归一化目标且实测行为不统一（不少曲目不做全量归一化或目标更响）。以实车为准，−12 dBFS ≈ −10 LUFS 对齐它合理。
- 改动点：
  - `player_controller.dart`：`AutoLoudnessLevelX.targetRmsDb` 三值 + 默认档注释；枚举上方补完整决策依据。
  - `audio_effects_service.dart`：`configureAudioEffects` 默认参数 `-16.0 → -12.0`、`AgcStatus.fromMap` 兜底 `-16.0 → -12.0`。
  - `MainActivity.kt`：`DEFAULT_TARGET_RMS_DB = -12.0f` 及注释。原生 `AGC_MAX_TARGET_DBFS = -3.0f`，−8 档不会被 `coerceIn` 截断。
  - `settings_page.dart`：档位说明改为「轻柔 -16 更安静 / 标准 -12 按实车听感对齐网易云 / 响亮 -8 多数曲目触及限幅」。
  - **保持不变**：`_fallbackSongVolumeDb = -10.7`（曲库中位电平，不是目标）、增益区间 `[-24,+15]`、双向归一化语义、`agcDecisionDb = target − preset` 反推逻辑、响度缓存键与 800 首容量。先验值与新标准档几乎重合（默认增益 −1.3 dB），无需调整。
- 遗留：−8 档对极轻曲目（如 `volume=-25.2`）会触发 `+15` clamp，该曲比其他歌轻约 2.2 dB；标准档实测 0 首触发。若后续要进一步降限幅，可考虑按 `volume_peak` 给预置增益加峰值上限，但会牺牲「所有歌绝对同响」，暂不做（peak 口径未公开）。
- **升级注意（档位持久化迁移）**：档位按 `level.name`（字符串 `gentle/standard/loud`）持久化，改数值后旧设置直接映射到新电平。旧「标准」(-16) → 新「标准」(-12) 是本次期望行为；但**旧「响亮」(-12) → 新「响亮」(-8)，会比原来响 4 dB**——若车机上原本停在响亮档，升级后手动切到「标准」(-12) 即恢复原有电平。MuMu 实例存的是 `standard`，已验证。为避免引入迁移标记与版本判断（车机手动切一次档即可），本次不加自动迁移。
- 验证：`flutter analyze --no-pub` 14 项既有 info/warning、无新增；`flutter build apk --release --no-pub` 成功（Gradle assembleRelease 107.6s）。MuMu 车机实例（Android 15，20:18 覆盖安装后 `am start -a VIEW -d kgka://play?...` 冷启）：
  - `VolumeNormalization: configure: enabled=true autoGain=true gainDb=0.0 targetRmsDb=-12.0 session=153`——Dart 下发与原生默认值均为 -12；
  - 有元数据歌：`[九九音乐][playback] loudness preset=2.3 source=measured:-14.3 target=-12.0`（−12 − (−14.3) = +2.3）；
  - `volume=0` 新歌：`loudness preset=-1.3 source=fallback:-10.7 target=-12.0` → `resetAgcForTrackChange: preset=-1.3 (source=precomputed gain) target=-12.0`；
  - `AGC preserved locked gain across configure: gain=-1.3 preset=true`；两条路径均**零 `AGC pulse`、零 `track locked`、零崩溃**。
  - −8 档未通过 UI 实跑切档（MuMu 无 uiautomator），但原生 `setAgcTarget` 的 `coerceIn(AGC_MIN_TARGET_DBFS=-40, AGC_MAX_TARGET_DBFS=-3)` 确认 -8 不会被截断；Dart 侧 `_presetGainForVolume` 只 clamp 增益到 `[-24,+15]`，不 clamp 目标。

**2026-11-20 续八：`volume=0` 哨兵值修正 + 无元数据改用曲库统计先验（未发版，工作区未提交）**

- 触发：对在线曲库做 100 首随机抽样统计响度（中文歌为主）。脚本与产物在 `C:\Users\XXK\WorkBuddy\代可行\`：`loudness_survey.py` / `loudness_pool.json`（1745 首曲池）/ `loudness_samples.csv`（150 首明细）/ `loudness_report.html`，随机种子 20261120，可复现。
- 统计结论：100 首有效样本 `volume` 均值 **-11.15 dBFS**、中位 **-10.70**、sd 2.67、范围 -25.2 ~ -7.1；估算 ≈ **-9.2 LUFS**（LUFS ≈ volume + 2）。`volume_peak − volume` 中位数 11.1 dB，说明音源全曲库口径统一。按标准档 -16 需平均 -4.85 dB，97% 的歌要衰减，**0 首触发 `[-24,+15]` clamp**。
- **三档目标响度当时决定不调整（此结论已被下方续九的实车听感推翻）**：轻柔 -20 / 标准 -16 / 响亮 -12 dBFS（等效 ≈ -18 / -14 / -10 LUFS）。归一化目标是回放参考电平的绝对刻度，与曲库平均值无关；改成均值 -11.15 只会让平均增益归零，不改善歌间一致性（sd 2.67、跨度 18 dB 仍要逐首补偿），还会解掉偏响歌的衰减、回到忽大忽小。若实车确实整体偏轻，可整体 +2 dB 至 -18/-14/-10，需听感确认，本次不动。
- **P0 根因（更正续六/续七及此前回复的说法）**：150 首里 7 首返回 `volume: 0`，全部是 2026-11-18 之后发行的新歌。0 是「音源尚未测出响度」的哨兵值，**不是 0 dBFS 的真实电平**；此前 `PlayUrl.fromJson` 的 `asDouble(0)` 得到 `0.0`，`hasLoudness` / `_songVolumeDb` 都判为有效，`_presetGainForVolume(0)` 算出 `target − 0`（标准档 **-16 dB**）并锁定跳过开场测定，导致新歌被压低 16 dB 几乎听不见，`_rememberSongLoudness` 还会把 0 写进缓存。**不会回退开场测定**——此前「回退 4.8 秒快测」的判断是错的。
- 修复：
  - `music_models.dart`：新增顶层 `validLoudnessDb()`（null / 0 / |v|>30 → null），`PlayUrl.fromJson` 用它过滤；`volumeDb` 文档改列两种「无元数据」来源。
  - `player_controller.dart`：`_rememberSongLoudness` / `_songVolumeDb` / `_warmLoudnessMetadata` / SharedPreferences 缓存读取四处加守卫（旧缓存里的 0 读取时一并剔除）；新增 `_fallbackSongVolumeDb = -10.7`（本次中文曲库抽样中位数，取中位数而非均值避免 -25.2 极值拉偏）；`_presetGainForVolume()` 改为**永不返回 null**，无元数据用先验反推（当时标准档 -16 − (-10.7) = **-5.3 dB**；续九后为 -12 − (-10.7) = **-1.3 dB**）并直接锁定，不再走只补不减、会打满 +15 的开场测定；`setAutoLoudnessLevel` / `setVolumeGainMode` / `setVolumeNormalizationEnabled` 三处去掉 `_currentSongVolumeDb != null` 条件，改档 / 切回 auto / 播放中开开关都重新预置；新增 `presetGainIsEstimate` getter。
  - `settings_page.dart`：状态如实三态区分「已按整曲响度锁定」/「已按曲库均值预估锁定」/「已锁定本曲增益」，不把估算说成实测。
  - `audio_effects_service.dart` / `MainActivity.kt`：注释与日志同步，preset 来源不再写死 `song/url volume`，改为 `precomputed gain`；`agcDecisionDb = target − preset` 反推出 -10.7，改档重算仍正确。
- 验证：`flutter analyze --no-pub` 14 项既有 info/warning，无新增；release APK 26,503,089 B / md5 `775006a1e878a3477a20f3ffea838a50`（19:16 重建，versionCode 仍 20281）。MuMu 车机实例（Android 15）实跑：
  - 冷启动恢复有元数据的歌：`loudness preset=-2.5 source=measured:-13.5 target=-16.0`；
  - `am start -a android.intent.action.VIEW -d "kgka://play?keyword=%E5%AD%A4%E6%98%9F"` 冷启播放一首 `volume=0` 新歌：`loudness preset=-5.3 source=fallback:-10.7 target=-16.0` → `resetAgcForTrackChange: preset=-5.3 (source=precomputed gain)` → `configure` 后 `AGC preserved locked gain across configure: gain=-5.3 preset=true`；
  - 两条路径均**零 `AGC pulse`、零 `track locked`、零崩溃**，证明跳过开场测定、且锁定增益不被 configure 打回。
- 遗留：先验对个别极轻曲目（如 -25.2）仍会偏轻约 9 dB，音源补上 `volume` 后下次播放自动改用实测值；`volume` 口径未公开，与 BS.1770 LUFS 有 ±1~2 dB 偏差。

**2026-11-20 续七：音量均衡改为双向归一化，所有歌统一到同一响度（未发版，工作区未提交）**

- 触发：用户「能否做到和网易云音乐一样，所有歌都一样的响度，我要达到这种效果」。续六的预置链路已经把「整曲响度」拿准了，但增益区间仍是续二遗留的「只补不减 `[0,+15]`」，偏响的歌一律不动作：实测多数歌 `volume` 在 -11dBFS 左右，比标准档 -16 高 5dB 却被原样放过，而 -16.4 的《别怕我伤心》只补 0.4dB——听感上就是「有的歌小一截」，这正是与网易云的差距来源。
- 语义变更（`MainActivity.kt`）：
  - 新增 `AGC_PRESET_MIN_GAIN_DB = -24f`；`applyPresetGain()` 的 clamp 由 `[0,+15]` 改为 `[-24,+15]`。偏轻的歌补、偏响的歌压，每首歌的输出响度都等于目标档位。
  - 负增益只走 MBC 退化成的透明增益级 `postGain`（1:1、无压缩），不引入音染、不会削波；正增益上限仍 `+15`（保峰值余量，避免推过 0dBFS 让 limiter 持续限幅）。
  - `AGC_MIN_GAIN_DB=0` 保留，但只用于**无元数据的开场测定回退路径**：4.8 秒样本误差可达十几 dB，误降比误升更伤听感，宁可不减。pulse 里 `agcCurrentGainDb` 的 clamp 下限改为 `AGC_PRESET_MIN_GAIN_DB`（测量路径的 desired 自带 0 下限，不会被误降）。
  - `setAgcTarget()` 的 clamp 下限按锁定来源区分：`agcPresetLocked` 为 true 时允许衰减到 -24，开场测定锁定仍限 0。
- **顺带修复一个真实 bug**：`applyPresetGain()` 里 `agcDecisionDb` 曾被赋成「预置增益」本身，而 `setAgcTarget()` 用 `新目标 − agcDecisionDb` 重算 desired。于是偏轻歌预置 +5.4dB 后把档位改到「响亮」，算出 `-12 − 5.4 = -17.4 → clamp 0`，改档后增益反而归零（正确应为 `-12 − (-21.4) = +9.4`）。现在 `agcDecisionDb = 目标响度 − 预置增益`（即反推出的整曲响度），并向 Dart 侧新增 `targetRmsDb` 随预置值一起下发，保证冷启动/改档后基准不错位。
- Dart 侧（`player_controller.dart` / `audio_effects_service.dart`）：`_agcPresetMinGainDb = 24.0`；`_presetGainForVolume()` 的 `clamp` 改为 `(-24, +15)`；`resetAgcForTrackChange()` 新增 `targetRmsDb` 参数并透传原生。
- UI（`settings_page.dart`）：开关副标题「所有歌曲统一到同一响度，切换不再忽大忽小」、策略「自动适配 · 按整曲响度增减，所有歌同一响度」、目标响度「所有歌统一到该响度，数值越大越响」、档位说明改为双向描述（当时：轻柔 -20 更安静、标准 -16 接近流媒体、响亮 -12 最响；续九后三值整体 +4 dB）。
- 红线复核：开环前馈无积分律、MBC 透明增益级、limiter 只兜峰、PEAK_RMS/scalingMode=1、切歌 `await` 预置、锁定后零估计零调整、权限前置与降级，全部保持。
- **验证（17:00~17:02，MuMu 车机实例 index 1 / Android 15，覆盖安装）**：
  - `flutter analyze --no-pub` 仍为 14 项既有 info/warning、无新增；`pubspec.lock` 未改。`flutter build apk --release --no-pub` 成功（Gradle assembleRelease 96.1s，Kotlin 编译通过）。
  - **双向换算逐一吻合**（target 标准 -16，日志 `preset=` 与 `-16 − volume` 全部相等）：

    | volume | preset | -16 − volume |
    |---|---|---|
    | -14.5 | **-1.5** | -1.5 ✅ |
    | -9.7 | **-6.3** | -6.3 ✅ |
    | -13.6 | **-2.4** | -2.4 ✅ |
    | -10.6 | **-5.4** | -5.4 ✅ |
    | -16.1 | **+0.1** | +0.1 ✅ |
    | -10.1 | **-5.9** | -5.9 ✅ |
    | -13.5 | **-2.5** | -2.5 ✅ |
    | -19.4 | **+3.4** | +3.4 ✅ |

    8/8 覆盖正负两侧：偏响的歌被压（最响 -6.3dB）、偏轻的歌被补（+3.4dB），这正是「所有歌同一响度」。
  - **歌内零变化**：`AGC pulse` 计数 **0**、`track locked` 计数 **0** —— 预置路径直接锁定，全程不估计、不调整。
  - **configure 保留负增益**：`AGC preserved locked gain across configure: gain=-6.3 preset=true`，说明负值不会被二次 configure 打回 0。
  - **档位联动**：临时把 prefs 的 `auto_loudness_level` 由 `standard` 改 `loud` 重启，同一首歌（volume=-19.4）preset 由 `+3.4` 变为 **`+7.4`（target=-12）**，改档基准正确；测毕已改回 `standard` 并复核 preset 回到 `+3.4`。⚠️ 期间曾用 `sed` 插入同名键产生一条缺引号的非法 XML（`<string name=flutter...>`），已即时删除并核对 `</map>` 闭合、`ka_music_token` 等键完好、应用启动正常；后续不要再手工改这份 XML。
  - **验证边界**：设置页 UI 自动化（`uiautomator`）在 MuMu 不可用，故负增益在 UI 上的显示格式未截图取证（`signedGainLabel` 已在续五修过 `+-8` 问题，负数带 `-`）。
- 产物：`build/app/outputs/flutter-apk/app-release.apk`，**26,502,477 B / md5 `1ec951612ffabb8ce858c85b2c9e688e`**（16:58:19 构建，晚于本轮源码改动）；`versionCode=20281` / `versionName=2026.11.20`（**版本号未递增**），正式签名 `CN=KA Music Release` 未变，可直接覆盖安装。
- 状态：**未提交、未 push、未打 tag、未发 Release**；发版需递增到 `+20282` 并重建（按 §7.3 应新建 `v2026.11.20.3`）。真车机逐曲听感未实测。

**2026-11-20 续六：改用音源整曲响度预置增益，根治长低音前奏误判（未发版，工作区未提交）**

- 触发：用户反馈「《是否我真的一无所有》前面有较长的低音量，导致误判断加满了增益，所以现在的方案还是无法准确判断整首歌的音量水平」。这是架构层面的缺陷，不是参数问题：续三~续五都建立在「开场几秒能代表整首歌」这个前提上，长前奏直接把它打穿；上一轮还把同类日志（`p80=-43.73 desired=15.0 cycles=1`）误当成「快测给足成功」的证据。
- 取证：`/search` 返回酷狗原始结构，全字段无任何响度字段；`/song/url` 的原始响应带 `volume`（整曲平均电平）、`volume_peak`、`volume_gain`，而 `PlayUrl.fromJson` 只取 `url`/`hash`，全部丢弃。批量实测 12 首：`volume` **12/12 有值**，范围 -16.4 ~ -4.7dBFS，`volume_peak - volume` 恰为 10~16dB 峰均比，`volume_gain` 恒为 0。目标歌 `volume=-11.8`（按目标 -16 应补 0dB），开场样本 `p80=-40.96`（算出打满 +15dB），**差 15dB，误判坐实**。
- 方案（续六初版为用户选的「只补不减 + 预置」，续七已改为双向归一化，见上节）：
  - `PlayUrl` 新增 `volumeDb` / `volumePeakDb`，`fromJson` 兼容 number/string，并兼容字段挂在顶层或 `data/info/song/result` 内；新增通用 `asDouble()`。
  - `player_controller`：`_rememberSongLoudness()` 按 `song.hash` 落盘 `settings.song_loudness_cache`（上限 800 首，超出淘汰最早一半）；`_songVolumeDb()` 优先本次音源、其次缓存；`_presetGainForVolume()` = `clamp(targetRms − volume, 0, +15)`；`_applyPresetGainForCurrentSong()` 统一下发。`_resolvePlayUrl` 拆成包装器 + `_resolvePlayUrlInner`，包装器负责写缓存与日志。
  - 应用点：`playSong` 切歌（`play()` 之前 await）、`prepareRestoredSong` 冷启动恢复、`setAutoLoudnessLevel` 改档（有元数据时直接按新档重算而非慢降）、`setVolumeGainMode` 切回 auto、`setVolumeNormalizationEnabled` 播放中开开关。本地命中（已下载/已缓存）额外 `_warmLoudnessMetadata()` 补拉一次 `volume`（不换播放地址、不改歌内增益），下次播放即可预置。
  - 原生 `MainActivity.kt`：`resetAgcForTrackChange(gainDb, presetGainDb)` 新增预置分支 → `applyPresetGain()` 直接写 postGain、设 `agcLocked=true`、`agcMeasureCycles=AGC_DECIDE_CYCLES`，**完全跳过开场测定**；`configure` 的保留条件由「仅 session 变化」放宽为 `autoGain && agcLocked`（切歌重测由调用方先清锁保证），并新增 `agcPresetLocked` 随锁定状态一起保存/恢复。
  - UI：总开关副标题改「按整曲响度一次给足增益」，策略副标题改「按音源整曲响度给足，同一首歌内不再变化」；实时状态按来源显示「已按整曲响度锁定」（`preset=true`）或「已锁定本曲增益」（开场测定），不再把两种来源混为一谈。
- 验证（MuMu 车机实例 index 1 / Android 15，`MuMuManager control -v 1 -ver 15 app install` 覆盖安装）：
  - 日志实证 `/song/url` 的 `volume` 被正确解析：`loudness hash=5D7FA37… source=url:-21.4`。
  - 预置换算逐首吻合：`volume -21.4 → preset +5.4`、`-14.5 / -13.4 / -11.1 / -8.8 / -8.5 → 0`（与 `clamp(-16 − volume, 0, 15)` 完全一致）。
  - 有元数据的歌**零 `AGC pulse`、零重测**；随后 `configure` 打出 `AGC preserved locked gain across configure: gain=0.0 preset=true`，证明锁定与预置标记都被正确保留。
  - 缓存落盘实证：`flutter.settings.song_loudness_cache` = `{"5D7FA370…":-21.4,"E027DA70…":-8.5,…}`，5 首与日志一一对应。
  - 回退路径仍有效：无元数据（本地缓存命中、首次播放前）的歌日志为 `resetAgcForTrackChange: baseGain=0.0`，仍走开场 4.8 秒快测并正常锁定。
  - 未能自动验证：UI 文案切换（`uiautomator` 在 MuMu 不可用）、`_warmLoudnessMetadata` 的补拉日志（需要先命中已下载文件）。真车机听感未实测。
- 不确定项（如实标注）：`volume` 的统计口径（均值/中位）未知，允许 ±1~2dB 偏差；`volume_peak` 有正值（最高 +5.8），基准不是 0dBFS，**不用于削波保护**，仅记录备查；按 `song.hash` 缓存，若同一首歌切换音质理论上响度略有差异，实际影响 <1dB。
- 产物：`build/app/outputs/flutter-apk/app-release.apk`，**26,500,897 B / md5 `5c5c4c47197de98f8fdaf0a949f1d86a`**（16:43 构建），`versionCode` 仍为 20281、正式签名不变。`flutter analyze --no-pub` 仍为 14 项既有 info/warning、无新增。
- 状态：**未提交、未 push、未打 tag、未发 Release**；发版需递增到 `+20282` 并新建 `v2026.11.20.3`（§7.3 不改写历史）。

**2026-11-20 续五：发版 v2026.11.20.2（同日修订版二，versionCode 20281）**

- 触发：用户「发版」。续一~续四共四轮 AGC 修复与复审一次性收口全部随本版发布；按 §7.3 不改写已发布历史，因 `v2026.11.20`、`v2026.11.20.1` 的 tag/Release 均已占用，新建 `v2026.11.20.2`，上两版保持不动。
- 版本：`pubspec.yaml` `version: 2026.11.20+20281`、`lib/config/app_config.dart` `appVersionCode='20281'`；`versionName` 仍为 `2026.11.20`（应用内检查更新为纯数值比较，只递增 versionCode）。
- 产物：`build/app/outputs/flutter-apk/app-release.apk`，**26,500,897 B / md5 `c4d60dbf5b550a7f68d487b7c210cd8e`**（15:20:28 构建，晚于版本号改动）；`aapt dump badging` 实证 `versionCode=20281 / versionName=2026.11.20`；`apksigner verify --print-certs` 实证 `CN=KA Music Release` / SHA-256 `76a87e47…`，与线上同证书、可直接覆盖安装。
- 构建：`flutter build apk --release --no-pub` 成功（Gradle assembleRelease 87.0s，Kotlin 编译通过；仅 Gradle 8.14 / AGP 8.11.1 / Kotlin 2.2.20 即将不再受 Flutter 支持的既有 warning）；`pubspec.lock` 未被改写。
- 发版素材：`build/commit_msg.txt`（提交说明）与 `build/release_body.md`（Release 正文，markdown：四轮修复表格 + 复审三处缺陷 + 红线 + 验证 + 版本说明，如实标注「真车机逐曲听感仍未实测」）；两者在 `/build/` 忽略目录，不入库。
- 流程（§6）：先 push master → Git Data API 两步建 annotated tag `v2026.11.20.2`（tag object + ref）→ Release API 建 Release 并带 markdown 正文 → `uploads.github.com` 上传 `app-release.apk` → 核对 latest 与资产 md5。tag 锚在功能提交，文档收尾另起一个提交（与 `v2026.11.20.1` 同）。
- 历史节标题中的「未发版，工作区未提交」是当时状态的如实记录，不逐一改写；统一以本节为准。
- **发布结果**：annotated tag object `a3e2ff4ec5b20c770e6503ca2accf790edec702c` → `refs/tags/v2026.11.20.2`（指向 `dff23b3`）；Release **id `452385977`**，https://github.com/xuexiaokang/kgka_Music_hl/releases/tag/v2026.11.20.2 ，正文 1712 字符 markdown、`draft=false` / `prerelease=false` / `make_latest=true`；资产 id `770882549`，`app-release.apk` 26,500,897 B、`state=uploaded`、服务端 `digest=sha256:68d93616aca4e8033e99f1abbe8d1c769767ad72a9f0f700ace6b67db0fe47ce`；`GET /releases/latest` 返回 `v2026.11.20.2` ✅。本地 md5 `c4d60dbf…` 与字节数一致。
- 状态：**已发版**（功能提交 `dff23b3` + 文档收尾提交；tag 锚在 `dff23b3`，与 v2026.11.20.1 同构）。真车机逐曲听感仍未实测。

**2026-11-20 续四：复审发现的真实缺陷与文档失真一次修正（未发版，工作区未提交）**

- 触发：用户「问题全部一起修正」，把 13:55 复审列出的 P1/P2/P3 全部落地，不打补丁、统一收口。
- **逻辑修复（`MainActivity.kt`）**：
  - **P1-1 fixed→auto 起点未归零**：`setAgcActive(true)` 只翻 `agcActive` + `resetAgcTrackEstimate()`，不经过 configure，导致从固定档位（默认 +3、最高 +18）切到 auto 时沿用旧 postGain；偏响歌 desired≈0 需 0.6dB/步慢降十几秒仍被放大并触发 limiter。现 active 分支同步写 `applyMbcAndLimiter(..., 0f)` + `agcCurrentGainDb=0f`，与 configure「auto 起点固定 0dB」纪律一致；仍零 binder 重建（只写参数），不卡顿。
  - **P1-2 音频会话重建重置锁定增益**：`androidAudioSessionIdStream` 每次变化都走 `_applyVolumeNormalization()` → configure()，原无条件归零 + 清估计，车机蓝牙/USB 切换会把已冻结的 +15dB 瞬间归零再花 3~5 秒升回。现 configure 在 `ensureDynamicsProcessing` 之前判定 `sessionChanged && autoGain && agcLocked`，保存 `preservedGain/preservedDecisionDb`，末尾（因 `releaseDynamicsProcessing`/`startLoudnessAgc` 都会 reset 估计）统一恢复 `agcLocked=true` / desired=current=preservedGain 并显式写回 postGain，新增日志 `AGC preserved across session change`。切歌路径天然安全：`resetAgcForTrackChange` 在 `play()` 前同步 await 清锁归零，即便 session 回调抢先，随后归位与 configure 仍把新歌重置到 0dB。
  - **P2 改档响应慢**：`setAgcTarget` 锁定时重算 desired，但下降恒 0.6dB/步，+15→0 需约 10 秒而 UI 已显示「已锁定」。新增 `agcTargetAdjusting`：用户改档后临时把下降步长放开到 2dB/步，追平即清；`resetAgcTrackEstimate()` 统一复位。
  - **P3 clamp 统一**：`agcCurrentGainDb` 的 clamp 由 `[0,18]` 改为 `[0,+15]`（与 `agcDesiredGainDb` 一致）；`AGC_MAX_GAIN_DB=18` 仅保留给 fixed 档位与 `resetAgcForTrackChange` 归位 clamp。
  - **窗口常量与实现对齐**：删除 `AGC_WINDOW_SAMPLES=75`（从未填满，12 个样本即锁定），窗口数组、`%` 取模、`currentLoudnessPercentile()` 一律改用 `AGC_DECIDE_CYCLES=12`。行为不变，消除「最近 30 秒 / 75 样本」的失真。
- **注释订正（`MainActivity.kt`，不动逻辑）**：顶部大注释明确「12 个样本即锁定、无 30 秒滚动窗口」「极轻歌 desired 直接打满 +15，稳定性来自上限保护而非 P80 与增益自然相交」；`agcDecisionDb` 注释去掉已删除的「单向下调」；`resetAgcTrackEstimate()` 调用点去掉「目标档位变更」（实际不调）；configure 的 `[0,+18]` 改 fixed/auto 两档；归位「约 3 秒」改 4.8 秒；分位数注释「75 个 float」改「最多 12 个」；「整曲代表性响度」改「本曲开场代表性响度」。
- **UI 文案（`settings_page.dart`）**：锁定状态由「已按整曲响度锁定」改「已锁定本曲增益」——依据仅开场 4.8 秒 P80，不是整曲扫描；副标题「开场快速测定后锁定增益」「开场几秒给足后整曲不变」保持不变。
- **文档订正**：本文件续三节「保留 30 秒窗口 P80」「自然相交」「已按整曲响度锁定」三处、`update.md` 第 2 条「最近 30 秒有效样本的 P80 分位」均按最终实现改写；续二/续一历史节中「75 样本 / 30 秒」是当时实现的如实记录，不改写历史，仅在本节统一说明。
- **红线复核**：只补不减 `[0,+15]`（auto）、开环前馈无积分律、MBC 透明增益级 + Nyquist cutoff、variant 0、limiter 只兜峰、PEAK_RMS/scalingMode=1、权限前置与降级、切歌 `await` 归位、锁定后零估计零调整，全部保持。
- **验证（14:40~15:05，MuMu 车机实例 index 1 / Android 15）**：
  - `flutter analyze --no-pub` 14 项均为项目既有 info/warning，无新增；`pubspec.lock` 未改。`flutter build apk --release --no-pub` 成功（Gradle assembleRelease 178.7s，Kotlin 编译通过；仅 Gradle/AGP/Kotlin 版本即将不再受 Flutter 支持的既有 warning）。
  - 覆盖安装：MuMu adb 直连（`127.0.0.1:16416` / `192.168.7.188:5555`）均失败、`uiautomator` 因缺 `libnativeloader.so` 不可用，改用 `MuMuManager control -v 1 app close -pkg ...` + `control -v 1 -ver 15 app install -apk ...`，返回 `{"package":"com.hoilai.mm.music"}`，**安装成功，无 -502/7001**。
  - 冷启动实证（`sh -v 1 -c 'logcat -d -v time -s VolumeNormalization:V'`；流式 `-f` 后台在本机不落盘，改用短窗口 dump 避开 Vulkan/MESA 刷屏）：`configure: enabled=true autoGain=true gainDb=0.0 targetRmsDb=-16.0 session=57` → `AGC started: mode=PEAK_RMS` → 2/4/6/8/10/12/14/15dB 每 400ms 一步（3.2s 给足）→ `AGC track locked: desired=15.0 p80=-36.096 samples=12`（4.8s）。**desired 全程恒为 +15（上限保护），实测再次印证续四订正后的注释**。
  - 自动切到下一首（15:04:38）：`resetAgcForTrackChange: baseGain=0.0 agcActive=true` → `configure: ... session=57`（session 未变）→ 从 0 重新快测 → 4.8 秒重新 `track locked: desired=15.0 p80=-40.96 samples=12`。**session 未变故 `AGC preserved across session change` 未误触发（日志 0 次）**，切歌归位与「不误保留上一首增益」成立；锁定后日志尾部无 `AGC pulse`（整曲冻结保持）。
  - **验证边界（如实标注）**：`uiautomator` 不可用、adb 直连失败，无法自动操作设置页 UI，故「运行中 fixed→auto 归零」「运行中改档快速对齐」未能在 MuMu 复现；蓝牙/USB 音频切换导致的 session 重建也未能模拟。P1-1 / P1-2 / P2 的正向日志（如 `setAgcActive: AUTO gain=0.0`、`AGC preserved across session change`）**尚未取得实跑证据**，仅由 Kotlin 编译、代码路径审查与主路径实跑（含切歌不误触发）保证。真车机可手动复验：① 策略从固定（+12dB）切回自动，看增益是否立刻回 0 再 3~5 秒给足，而非从 +12 慢降；② 锁定后把目标响度由响亮改轻柔，看是否 1~2 秒内快速降回 0（而非十几秒）；③ 播放中切蓝牙/USB 音频，听是否还有 +15→0 的音量骤降。
- 产物：`build/app/outputs/flutter-apk/app-release.apk`，**26,500,905 B / md5 `44ca4ef84fb3b7ccc1178d2590c2d62a`**（14:59:27 构建，晚于本轮源码改动）；`versionCode=20280` / `versionName=2026.11.20`（**版本号未递增**），正式签名 `CN=KA Music Release` / SHA-256 `76a87e47…`（`aapt dump badging` + `apksigner verify --print-certs` 实证，与线上一致，可覆盖安装）。
- 状态：**未提交、未 push、未打 tag、未发 Release**；发版需先递增到 `+20281` 并重建（`v2026.11.20`、`v2026.11.20.1` 已占用，按 §7.3 应新建 `v2026.11.20.2`）。真车机逐曲听感仍未实测。

**2026-11-20 续三：修复「切歌后偏小声歌曲反而比之前更小声」（未发版，工作区未提交）**

- 触发：用户实测反馈「现在实测《别怕我伤心》反而比前面一般还要小声」。
- **实测取证**（MuMu index 1 / Android 15，《别怕我伤心》- 张信哲，PAUSED 在 1:43，档位 `loud` -12dBFS / auto）：12:34:48 切歌后 4.8 秒内增益仅 **+1.04dB**，而按 p80=-26.61dBFS 应补 **+14.61dB**（缺口 13.57dB）；中位段落输出 -31.47dBFS，离目标 -12 差 19.47dB；渐入速率 0.2dB/秒 ⇒ 补到 +14.6 需 **68 秒**，全程 `locked=false`。相对「前面一般歌曲」：偏响歌源 -13.88+0 ≈ -13.9dBFS，这首 -26.6+1.04 ≈ -25.6dBFS，实际小约 12dB。`audio_flinger` 确认 session 33 上 Visualizer(75) / Dynamics Processing(67) 均 Enabled ⇒ **不是功能失效，是增益给得太慢太少**。
- 根因：上一版 `ceiling = 有效样本数 × 0.08dB`（0.2dB/秒）为防开场打满，把增益放开拖到约 90 秒，等于让偏小声歌曲前半首乃至大半首几乎无补偿；日志还显示 `10:30:50→10:32:06` 花 76 秒才锁定、`12:27:54→12:34:43` **6 分 49 秒都没锁定**（增益只爬到 +12），即 ceiling 与 P80 上包络竞速导致锁不定。上一节把「172 帧/约 69 秒单调渐入」当成优点，其实是本次回归元凶；所谓「最终 +9.16dB」是播到 3:38 才达到，用户在 1:43 暂停根本没等到。旧版虽过补+回落，但 17 秒就冲到 +18，听感至少是「响」。
- 用户选择「快速测定一次给足（推荐）」后实施（`MainActivity.kt`，收口 `onAgcMeasuredRms`，整体替换模型，不打补丁）：
  - 删除 `AGC_RAMP_DB_PER_SAMPLE` / `agcRampCycles` / `ceiling` / `AGC_REESTIMATE_MARGIN_DB` / 锁定后单向下调整套机制；新增 `agcMeasureCycles`、`AGC_DECIDE_CYCLES=12`（4.8 秒）、`AGC_FAST_RISE_DB=2.0`（上升 5dB/s）、`AGC_AUTO_MAX_GAIN_DB=15.0`。
  - 开场测量期**边测边写**：P80 上包络只升不降 ⇒ desired 只降不升；增益以 2dB/步快升去追，窗口结束（`samples=12`）即 `agcLocked=true`、冻结 `agcDesiredGainDb`，**锁定后完全不做响度估计、不随段落调整**，仅用户改档 `setAgcTarget` 时重算。上升快（2dB/步）、下降慢（0.6dB/步）。
    **订正（续四）**：旧描述「P80 上升更快、两者自然相交、不再用轻前奏打满 +18 再回落」与实测 `desired=15.0 p80=-40.022` 不符——极轻歌曲开场 p80 低至 -40dBFS 时 rawDesired 远超上限，desired 直接打满 `AGC_AUTO_MAX_GAIN_DB=15dB`，稳定性来自**上限保护**，不是分位数与增益相交。
  - **+15 上限的由来**：首次实测（无上限版）发现开场 4.8 秒常只采到轻前奏（p80 低至 -38~-40dBFS），desired 直接打满 +18 并冻结整曲；而该曲人声峰值约 -17.7dBFS，+18 会推到 0dBFS 以上让 limiter 持续限幅（音质劣化，用户明确要求避免）。+15 留约 3dB 峰值余量，且无论开场采到前奏还是人声都稳定收敛到 +14.6~15dB，消除「有时 +14.6 / 有时 +18」的随机。`AGC_MAX_GAIN_DB=18` 仍用于 fixed 档位与归位 clamp。
  - 保留：**开场 12 个有效样本（4.8 秒）的 P80**、只补不减、开环前馈、MBC 透明增益级、PEAK_RMS、切歌先归位再播放、权限主动申请、`getAgcStatus().locked`。（续四订正：旧写「30 秒窗口 P80」失真——`AGC_DECIDE_CYCLES=12` 即锁定，窗口从未填满 75 个样本；最终实现已把窗口大小直接收敛为 12。**续六再订正：P80 开场测定已降级为「无音源响度元数据时的回退路径」，首选改为按 `/song/url` 的 `volume` 预置并锁定。**）
- UI（`settings_page.dart`）：总开关副标题「开场快速测定后锁定增益」、auto 策略「开场几秒给足后整曲不变」、tile 状态「已锁定本曲增益 / 开场快速测定中」。（续四订正：旧写「已按整曲响度锁定」，依据仅开场 4.8 秒 P80，非整曲扫描。）
- **MuMu 实证**（同曲从头播放，档位 `standard` -16dBFS；改用后台流式 logcat 写 `/data/local/tmp/*.log`，避开 Vulkan/MESA 刷屏冲掉日志）：
  - 切歌后增益 0→**+15.0dB 仅用 4.8 秒**（到 +5dB 2.8s / +10dB 3.6s / +14dB 4.4s），**未打满 +18**；`AGC track locked: desired=15.0 p80=-40.022 samples=12`。
  - 锁定后连续播放至 2:26 **零次 `AGC pulse`**（整曲冻结）；measured 波动跨度 29.35dB（-54.49~-25.14dBFS，确有人声与纯音乐段落）而增益不变 ⇒ 歌内不突变保持。
  - 偏响歌（连续切歌段）`AGC track locked: desired=0.274 p80=-16.274` ≈ 0dB，红线保持；`audio_flinger` 确认 Visualizer + Dynamics Processing 仍在链上。
  - 与本次回归对照：切歌后 5 秒增益 **+1.04 → +15.0dB**；给足耗时 **68 秒 → 约 3~5 秒**；中位段落输出 -31.47 → 约 -19dBFS（改善约 12dB）。
- **如实标注**：
  - 档位已从 `loud`(-12) 变为 `standard`(-16)（覆盖安装后 App 重新读取 prefs；上一节曾 sed 改过但未 force-stop，本次生效）。该曲在两档下 rawDesired 均远超 +15、结果相同，不影响结论。
  - 切歌时 `resetAgcForTrackChange` 与紧随的 `configure` 会各调一次 `resetAgcTrackEstimate()`，导致开场第一帧样本被丢弃、日志里 p80 出现一次回退；但增益轨迹仍单调递增（2→4→…→15）、无突降，听感无影响。属已知边缘，本轮未强行改动。
  - P80 达标意味着高位人声/副歌已与别的歌对齐，中位/主歌仍偏低是该曲 16dB 动态范围所致，在「只补不减 + 无动态压缩」约束下无法消除（压缩会削波，用户此前明确要求移除）。若真车机听感仍偏小，可把百分位降到 P70 或给目标加 +3dB 偏置，属参数微调，待用户听感反馈，本轮未擅自改。
- 产物：`build/app/outputs/flutter-apk/app-release.apk`，26,500,625 B，md5 `c659c2f2eb87fe4f5dbe4bdb3d02ad5c`，`versionCode=20280` / `versionName=2026.11.20`（**版本号未递增**），正式签名 `CN=KA Music Release` / SHA-256 `76a87e47…`（`aapt dump badging` + `apksigner verify` 实证）。`flutter analyze` 14 项均为项目既有 info/warning（中途误带一个 `}` 已即时修正并复跑确认）；Kotlin 编译通过；`pubspec.lock` 已还原。
- 状态：**未提交、未 push、未打 tag、未发 Release**；发版需先递增到 `+20281` 并重建（`v2026.11.20`、`v2026.11.20.1` 已占用，按 §7.3 应新建 `v2026.11.20.2`）。真车机逐曲听感仍未实测。

**2026-11-20 续二：重构 AGC 估计模型，适配偏小声歌曲（未发版，工作区未提交）**

- 触发：用户要求复测「现在的参数是否适合声音小的歌曲，比如当前正在播放的《别怕我伤心》」。MuMu 车机实例（index 1 / Android 15）确认当时正播放《别怕我伤心》- 张信哲，档位 `loud`（-12.0dBFS）、模式 `auto`。
- **结论：上一版参数不适合**，三个量化硬伤（同曲播两遍稳定复现）：
  - 开场 `AGC_EVALUATE_CYCLES=8`（3.2s）只采到轻前奏 `-36.52dBFS`，算出的真实需求 +24.52dB 被 `AGC_MAX_GAIN_DB=18` 直接 clamp 打满；17 秒内增益 0→+18。
  - 人声/副歌渐响把峰值上包络从 -36.52 刷到 -17.72（+18.8dB），触发 7 次 `AGC gain revised down`，desired 18→5.72（**-12.28dB**），**过补状态持续约 3 分 27 秒**才稳定，听感是「前奏越放越响、人声进来后越唱越轻」。
  - 最终仍**补不够**：整曲 measured 中位数 -34.04dBFS、峰值 -17.72dBFS（动态 16.32dB），按峰值定增益只补 +5.72dB → 中位段落输出 -28.32dBFS，离目标 -12 差 16dB。这正是用户反复反馈「《别怕我伤心》还是非常小声」的根源。
  - 有效的那一半：歌内 `desired` 上升 0 次，纯音乐段确实不会抬增益（上一轮修复成立）；问题在**代表性响度怎么估**。与档位无关：标准档 -16 开场需求 +20.52 仍被 clamp 到 +18，终值只剩 +1.72dB（按公式推导，未实跑）。
- 根因：`3.2s` 固定窗口 + **峰值 max** 模型与「渐入式、大动态」歌曲结构性不匹配——窗口太短用最轻前奏定增益（过补），峰值只反映少数最响副歌（少补），两个偏差方向相反，造成「先猛补 → 一路撤 → 还是不够」。
- 用户选择「整体重构估计模型」后实施（`MainActivity.kt`，收口到 `onAgcMeasuredRms`，不打补丁）：
  - 代表性响度改为**最近 75 个有效样本（约 30 秒）的 P80 分位**的只升不降上包络 `agcRepresentativeDb`（新增 `currentLoudnessPercentile()`，dB 域线性插值；静音 < -55dBFS 不入窗也不推进计数）。删除 `agcObservedPeakDb` / `agcDecisionPeakDb` / `agcEvaluateCycles` 及 `AGC_EVALUATE_CYCLES` / `track decided` 整套旧机制。
  - 新增**开场缓升上限** `ceiling = 有效样本数 × 0.08dB`（≈0.2dB/s，约 90 秒放开到 +18dB）：由帧数驱动、与音乐段落无关，增益从 0 单调渐入；`ceiling >= rawDesired` 时 `agcLocked=true`、`agcDecisionDb=agcRepresentativeDb`，此后完全由整曲响度决定。
  - 锁定后仅当上包络再升超过 `AGC_REESTIMATE_MARGIN_DB=1.5` 才允许**单向下调**（防过补/削波），日志 `AGC gain revised down`；上包络只升不降保证 desired 只降不升。
  - `resetAgcTrackEstimate()` 扩展为清窗口/上包络/ramp/锁定，覆盖全部 6 个重置点；`setAgcTarget` 在已锁定时用新目标立即重算且不重置 ramp，未锁定时下一帧自然按新目标重算。
  - 保留：只补不减 `[0,+18]dB`、开环前馈、MBC 透明增益级、PEAK_RMS、切歌先归位再播放、权限主动申请、`getAgcStatus().locked` 语义（改为「已按整曲响度锁定」）。
- UI（`settings_page.dart`）：总开关副标题改「开场渐入后按整曲响度锁定」，auto 策略副标题改「开场渐入后锁定」，tile 状态改「已按整曲响度锁定 / 开场渐入中」，避免与缓升行为冲突。
- **MuMu 实证（同曲、同档位 -12dBFS，从头播放 + reset 后完整 3 分 38 秒）**：

  | 指标 | 旧版（峰值 max + 3.2s 窗口） | 新版（P80 + 缓升上限） |
  |---|---|---|
  | 开场峰值增益 | **+18.00 dB（打满）** | **+13.76 dB（未打满）** |
  | 渐入期 | 17 秒冲到上限 | 172 帧 / 约 69 秒单调渐入，gain 与 ceiling 完全同步、单调不降 |
  | 单向下调 | 7 次 / **-12.28 dB** / 3 分 27 秒 | 3 次 / **-4.60 dB** |
  | 最终增益 | +5.72 dB | **+9.16 dB（多补 3.44 dB）** |
  | 中位段落输出 | -28.32 dBFS | -24.88 dBFS（改善 3.44 dB） |
  | 歌内 desired 上升 | 0 | **0（锁定期）**，低电平段最低 -24.75dBFS 期间未上升 |
  | 旧机制残留 | — | `release/unlock/track decided` **0 次** |

  - P80 上包络渐入期 -46.76→-25.78dBFS 只升不降；measured 波动跨度 35.99dB（确有人声与纯音乐强弱段落）。锁定事件 `desired=13.72dB p80=-25.72dB samples=173 ceiling=13.84dB`。
  - 红线复核：偏响歌《怨苍天变了心》p80=-13.88dBFS，响亮档锁定 +1.88dB（标准档 -16 下按公式为 0dB），未被减也未被大幅补。
- **如实标注的物理限制**：P80 达标 -12dBFS 意味着高位人声/副歌段已与别的歌对齐；中位/主歌段仍低约 12.9dB 是这首歌本身 16dB 动态范围所致，在「只补不减 + 无动态压缩」约束下无法消除（压缩会让峰值削波，用户此前明确要求移除压缩）。若真车机听感仍觉得偏小，后续可把百分位降到 P70（预计再多补约 3~5dB，峰值仍不削波）或给目标加 +3dB 偏置——属参数微调，需用户听感反馈后定，本轮未擅自改。
- **档位纠正**：上一节末「测试后已把档位还原 standard」不成立（只改写 prefs 未 force-stop，App 内存态/后续写入覆盖回 `loud`）；本次复核确认实际仍为响亮档，为与旧数据同条件对比**全程保持 -12.0dBFS**。是否还原 standard 待用户决定，未擅自 force-stop 打断播放。
- 产物：`build/app/outputs/flutter-apk/app-release.apk`，26,500,353 B，md5 `e2c81d16f86499805d049f674496ca71`，`versionCode=20280` / `versionName=2026.11.20`（**版本号未递增，与已发布的 v2026.11.20.1 相同**），正式签名 `CN=KA Music Release` / SHA-256 `76a87e47…`（`aapt dump badging` + `apksigner verify` 实证）。`flutter analyze` 14 项均为项目既有 info/warning；Kotlin 编译通过；`pubspec.lock` 已还原。
- 状态：**未提交、未 push、未打 tag、未发 Release**；发版需先递增到 `+20281` 并重建（`v2026.11.20` 与 `v2026.11.20.1` 已占用，按 §7.3 应新建 `v2026.11.20.2`）。真车机逐曲听感仍未实测。

**2026-11-20 续：修复「歌内纯音乐段落突变增益」（未发版，工作区未提交）**

- 现象：自动增益下，每首歌里没有人声、只有伴奏/前奏/间奏的段落增益突然变大，人声进来又变小，反复跳变。
- 根因（**算法模型缺陷，非参数问题**）：`onAgcMeasuredRms()` 每 400ms 拿**瞬时**短窗 RMS 直接算 `desiredGain = target - measured`。有人声的主歌/副歌电平高（-13~-16dBFS），纯音乐段落天生低 6~12dB（-22~-30dBFS），于是人声段 `desiredGain=0` 走「独立归零分支」把增益每步 -0.6dB 拉回 0 **并强制解锁**，间奏段 `desiredGain=+9` 又每步 +0.6dB 爬升，增益在 `0 ↔ +9dB` 间随人声进出反复跳。原「死区 + 锁定」防呼吸效应完全失效：段落电平差 8~12dB 远超 1.6dB 解锁阈值，且归零分支会立即清锁。
- 修复（`MainActivity.kt`，收口到决策模型，不打补丁）：
  - 决策依据改为**整曲代表性响度** `agcObservedPeakDb`（本曲迄今最高 RMS 的上包络，只升不降）；瞬时 `measured` 仅用于 UI 展示与更新上包络，绝不直接换算增益。
  - 新增开场评估窗口 `AGC_EVALUATE_CYCLES=8`（3.2s）：只累积上包络、**不写增益**，避免用一段轻前奏草率定下高增益；窗口结束用 `peakHold` 一次性算出 `agcDesiredGainDb` 并 `agcLocked=true` 锁定整曲。
  - 上包络只升不降 ⇒ `desiredGain` 只降不升 ⇒ 增益在一首歌内单调不增，**纯音乐段落永远无法把增益抬起来**。
  - 已锁定后仅当出现比决策依据高 `1.5dB` 的更响段落（开场窗口只覆盖到轻前奏）才允许重估，且**只允许单向下调**（防过补与削波），日志 `AGC gain revised down`。
  - 删除失效旧机制：0.8dB 死区、12/3 次锁定计数、独立归零分支、`AGC unlock/release`；统一为「按 0.6dB/步平滑逼近 `agcDesiredGainDb`」。
  - 新增 `resetAgcTrackEstimate()` 统一清状态，覆盖 `configure` / `setAgcTarget` / `setAgcActive` / `resetAgcForTrackChange` / `startLoudnessAgc` / `stopLoudnessAgc`；`setAgcTarget` 在已锁定时立即用新目标重算，用户改档即时生效且不重开窗口。
  - 保留全部既有语义：只补不减 `[0,+18]dB`、开环前馈、MBC 透明增益级、PEAK_RMS 测量、切歌先归位再播放、权限主动申请。
- UI（`settings_page.dart`）：总开关副标题改「每首歌自动测定一次增益」，auto 策略副标题加「整曲测定后歌内不变」，实时增益 tile 把「测得」改「瞬时」并把「已稳定/调节中」改「已按整曲锁定/正在测定本曲」，避免用户看到瞬时值跳动却增益不变时误判为失灵。
- **MuMu 车机实例（index 1 / Android 15）实测**：覆盖安装后冷启动自动续播，`configure: autoGain=true` → `AGC started: mode=PEAK_RMS`。标准档下连切 4 首，5 首歌各出现一次 `AGC track decided`，`desired` 均为 0 且锁定后**零 `AGC pulse`**（增益全程 0，无段落调整）。为覆盖偏轻歌，临时把档位改为「响亮」(-12dBFS) 重启再测：5 首歌 / 36 次 pulse，`measured` 波动跨度 **41.74dB**（-54.96~-13.22dBFS，确有人声与纯音乐强弱段落），而每首歌内 `desired` **全部非增、上升次数 0**；旧机制 `AGC release/unlock/locked` 出现 **0 次**，仅 1 次 `AGC gain revised down`（单向下调）。增益只在开场平滑收敛一次（含一首极轻歌 0→+18dB 上限，属既有「只补不减」语义，非歌内突变），歌内不再随段落跳变。**更正：当时「已还原 standard」的说法不成立**——只改写 prefs 未 force-stop，App 内存态/后续写入把档位覆盖回 `loud`；2026-11-20 复核确认实际仍为响亮档，因此后续所有对比测试均在 `-12.0dBFS` 同条件下进行。
- 产物：`build/app/outputs/flutter-apk/app-release.apk`，26,499,833 B，md5 `0ba2156f26ab7a1edee69d3e730b84cf`，`versionCode=20280` / `versionName=2026.11.20`（**版本号未递增，与已发布的 v2026.11.20.1 相同**），正式签名 SHA-256 `76a87e47…` 未变。`flutter analyze` 14 项均为项目既有 info/warning，无新增问题；`pubspec.lock` 已还原。
- 状态：**未提交、未 push、未打 tag、未发 Release**；发版需先递增到 `+20281` 并重建（`v2026.11.20` 与 `v2026.11.20.1` tag/Release 均已占用，按 §7.3 应新建 `v2026.11.20.2`）。真车机逐曲听感仍未实测。

**2026-11-20 发版后修复：打开音量均衡开关未主动申请 RECORD_AUDIO（已发版 v2026.11.20.1）**

- 现象：首次安装 / 从未手动切换过增益策略时，直接打开「音量均衡」总开关不弹录音权限请求；原生 `startLoudnessAgc()` 检查到权限未授予即打印 `AGC skipped: RECORD_AUDIO permission not granted` 并直接返回，Visualizer 不创建、测量线程不跑，**实时增益永远无数据**，而 UI 仍显示「自动适配」，形成开关已开却无效果的假成功。
- 根因：`_ensureRecordAudioPermission()` 只挂在 `setVolumeGainMode(auto)`（手动切策略）一个入口，而 `volumeGainMode` 默认值就是 `auto`。因此「打开总开关」「冷启动恢复设置」「audioSessionId 变化（切歌）」三条路径都绕过权限申请，直接以 `autoGain=true` 下发原生并被静默跳过。
- 修复（`lib/controllers/player_controller.dart` + `lib/ui/pages/settings_page.dart`）：
  - 权限确保下沉到 `_applyVolumeNormalization()` —— 所有 `autoGain=true` 下发的唯一汇合点，且**严格先于** `configureVolumeNormalization`，保证原生启动 Visualizer 时权限已到位。
  - `_applyVolumeNormalization()` 改为返回 `bool`；权限被拒时降级 `fixed`（内存态 + 持久化 + 清 `agcStatus` + `notifyListeners`），以 `autoGain=false` 下发，静态增益补偿照常工作，杜绝「显示自动、实际无 AGC」的假成功。
  - `setVolumeNormalizationEnabled()` 改为 `Future<bool>` 并顺序 await；设置页开关 `onChanged` 拿到 false 时 Toast 提示「未获得录音权限，已回退固定增益模式」。
  - `_ensureRecordAudioPermission()` 增加 in-flight Future 去重：冷启动恢复与首次 `audioSessionId` 上报几乎同时触发下发，合并为一次系统弹窗；已授予时缓存命中，切歌等高频调用零 platform channel 往返。
  - `setVolumeGainMode()` 被拒分支补持久化 `fixed`，避免每次冷启动反复弹权限对话框。
- 原生层未改动：`AndroidManifest.xml` 早已声明 `RECORD_AUDIO`；`startLoudnessAgc()` 的权限检查保留作为最后一道防线。
- **MuMu 车机实例（index 1 / Android 15）实测**：预置 `enabled=true` + `mode=auto` + `pm revoke RECORD_AUDIO` 后冷启动 → `GrantPermissionsActivity` 弹出（证明主动申请）→ 权限变为 `granted=true, USER_SET` → logcat `configure: enabled=true autoGain=true` + `AGC started: session=17 mode=PEAK_RMS`，全程无 `AGC skipped`，`AGC pulse` 持续输出实测电平（-17~-35dBFS，增益收敛 +9~11dB）。`flutter analyze` 无新增问题（14 项为项目既有 info/warning）。
- 产物：`build/app/outputs/flutter-apk/app-release.apk`，26,499,833 B，md5 `9a19172c04c3df7dbfe6b3543bb51713`，`versionCode=20280` / `versionName=2026.11.20`（`aapt dump badging` 实证），正式签名 SHA-256 `76a87e47…`（`apksigner verify --print-certs` 实证，与上一版同证书）。已发布为 **`v2026.11.20.1`**（同日修订版）：`v2026.11.20` 的 tag 与 Release 已占用，按 §7.3 不得改写已发布历史，故新建 tag 与独立 Release，上一版保持不动。
- 未实测：权限被「拒绝」时的降级分支（MuMu 会自动授予权限对话框），代码路径已静态确认。

**2026-11-19 修复：实时增益测得值不准（c1c2cbf）**

- 现象：上一版虽修了无符号基准与目标钳制，但测得值仍不准。根因是 AGC 从 8bit 波形手算 RMS 的方案本身有根本缺陷：
  - **`scalingMode=0` 实为 `SCALING_MODE_NORMALIZED`**（按内容放大到满幅，测不出真实响度）。SDK 中根本没有上一版注释以为存在的 `SCALING_MODE_NONE`，`0` 就是 NORMALIZED。
  - 8bit 波形有量化误差，且 AS_PLAYED 模式受系统音量缩放影响。
- 改用官方 `setMeasurementMode(MEASUREMENT_MODE_PEAK_RMS)` + `getMeasurementPeakRms()`：系统级 16bit 精度、绝对 mB 电平，`dBFS = mRms/100`；`scalingMode` 设 `AS_PLAYED(1)`。
- 后台 `HandlerThread` 每 400ms 轮询（binder 调用不阻塞主线程，根治历史卡顿）；`quit()` 清理延迟消息防 release 后失效句柄。
- 验证：MuMu 实测 `AGC started mode=PEAK_RMS`；pulse 在后台线程；measured 真实动态 `-42.5→-35.9→-45.5dBFS`；误差方向正确（轻歌加增益）；音量 0 时仍测到歌曲电平，证明测量不受系统音量误导。

**2026-11-19 修复：自动增益方向错乱（df0a18e）**

- 现象：响的歌增益比轻歌加得更多，与 AGC 目标相反。MuMu 日志铁证：测得恒为 `0dBFS`、下发 `-16` 却生效 `-8`。两个叠加 bug：
  - **① RMS 漏减无符号基准**：`Visualizer.getWaveForm()` 返回 8bit **无符号** PCM（0~255，静音=128），原按有符号算 → 静音被当满幅 1.0 = 0dBFS，所有歌测得挤在 0dB 附近、响度差异消失，静音冻结(-55)失效。改 `(toInt() and 0xFF)-128` 再归一化。
  - **② 响度目标被增益范围钳制**：`coerceIn(-8,18)` 把 -20/-16/-12 全抬到 -8，三档形同虚设。新增独立范围 `[-40,-3]dBFS`。
  - 验证：数值模拟（静音→-∞、轻-35/中-21.5/响-12.2dBFS）+ MuMu 真机日志（修复前 `measured=0.0 target=-8.0` → 修复后 `measured=-9.01 target=-16.0 err=-7`，响歌正确减增益）。

**2026-11-19 修复：实时增益不刷新（9ea8b4a）**

- 现象：切歌后「实时增益」数值看不出变化。根因：`refreshAgcStatus()` 只在点击/切模式/audioSession 变化时调用，而 just_audio 切歌复用同一 session → 不刷新，一直显示旧快照。AGC 内部其实在收敛，只是界面不更新。
- 修复：新增 `_AgcLiveTile`（StatefulWidget），设置页存活期间每 2 秒轮询，离开自动 cancel，首帧后先拉一次；`refreshAgcStatus()` 加状态比较，值未变不 notifyListeners，避免轮询本身造成重建卡顿。
- 附带诊断（未改代码，用户选择只修轮询）：①《别怕我伤心》偏小是母带电平低 + limiter(-1dB) 削峰 + 增益上限 +18dB 的物理限制，纯在线端上闭环补不动极端安静母带；②"测得 dBFS"是 400ms 窗口、8bit、效果器输出后的瞬时电平，粗估非精密；③dBFS 是振幅单位非响度（LUFS）。

**2026-11-19 优化：音量均衡 auto/fixed 策略切换卡顿（5bec594）**

- 现象：切换「自动适配 / 固定增益」策略时卡顿一会。
- 根因：切模式走完整 `configureVolumeNormalization`，会 stop+release Visualizer 再 new+setDataCaptureListener+enabled=true（主线程 binder 同步调用），音频服务繁忙时阻塞 UI 掉帧；切 auto 前还同步 await 权限查询。
- 修复：Visualizer 改为音效开启期间常驻（两模式共用，`onAgcWaveform` 在 fixed 早退），模式只由 `agcActive` 标志决定；新增轻量通道 `setAgcActive`（只翻开关 + fixed 时写一次 postGain）；控制器切模式不再 `_applyVolumeNormalization`；权限状态进程内缓存，已授权切 auto 零 channel 往返。
- MuMu 实测：AGC 正常启动（`configure autoGain=true` + `AGC started session=105`）、无崩溃；代码路径确认切换不再重建 Visualizer。
- 未验证：真车机连点切换手感（MuMu UI 自动化受限）。

**2026-11-19 修复：音量均衡设置菜单假死（c1b8967）**

- 现象：选择「目标响度」等菜单偶发假死（点击后无响应 / 状态不刷新）。
- 根因：切档走 `_applyVolumeNormalization` → 原生 `configureVolumeNormalization`，重建 DynamicsProcessing + Visualizer（主线程 binder 同步调用），且 Dart 侧 `notifyListeners()` 排在所有串行 await 之后；音频服务繁忙时主线程阻塞、选中态不刷新。
- 修复：
  - 原生新增 `setAgcTarget` 轻量通道，只更新 `agcTargetRmsDb` + 重置锁定，不重建效果器 / Visualizer；`startLoudnessAgc` 幂等化（同 session 且已激活时跳过重建）。
  - 四个 setter（开关 / 固定增益 / 模式 / 目标响度）改为先 `notifyListeners()` 刷新 UI，再 `unawaited` 异步持久化 + 下发；目标响度走轻量 `setAgcTarget`，不再每次重建效果器。
  - `refreshAgcStatus` 补 `notifyListeners`（修「实时增益」点击不刷新）；设置页该 tile 点击不再 await 原生。
- 版本 `2026.11.20+20268` → **`+20269`**；新 APK md5 `2b22a48ac43db2fb6671cf9e611ea577`、versionCode 20269。MuMu 实测 AGC 正常启动、无崩溃、无阻塞日志。真车机菜单连点待实测。

**2026-11-19 新增：实时响度自动增益 AGC（6469f47）**

- 背景：固定增益档（0~+12dB）对所有歌曲加同样的 dB，导致本就响的歌被过度放大触发 limiter、轻的歌又不够。纯在线流播放前拿不到整曲 LUFS，无法做真·逐曲归一化，故改用端上实时 AGC。
- 原生层（`MainActivity.kt`）：`Visualizer` 挂到播放 `audioSessionId` 测波形 RMS（`SCALING_MODE_NONE`），慢速反馈环每 400ms 调一次 `MbcBand.postGain`（每步 ±0.6dB，范围 -8~+18dB）；死区 ±0.8dB 连续 12 次锁定、偏离 2×死区连续 3 次解锁；RMS < -55dBFS 视为静音冻结。MBC 压缩参数与 limiter(-1dB/10:1) 保持不变，preGain 恒 0。
- 权限：新增 `RECORD_AUDIO`（仅读播放混音，不采麦克风）。拒绝时 AGC 优雅跳过，效果器仍以固定 gainDb 工作，音效不失效；Flutter 侧 `setVolumeGainMode(auto)` 也先申请权限，拒绝则保持 fixed 并 Toast 提示。
- Flutter 层：`VolumeGainMode{fixed,auto}` + `AutoLoudnessLevel{gentle,standard,loud}`（-20/-16/-12 dBFS，默认 standard）持久化；`AgcStatus` 快照与 `getAgcStatus` 通道供设置页展示实时增益/测得响度/锁定态。
- 设置页：音量均衡开启后显示「音量增益策略」（自动/固定）；自动模式显示「目标响度」+「实时增益」（点击刷新），固定模式保留原 5 档增益。
- **MuMu 车机实例（index 1 / YOK-AN10）实测**：授予权限后 `configure: autoGain=true` + `AGC started` 正常、无崩溃；撤销权限后 `AGC skipped: RECORD_AUDIO permission not granted` 优雅降级、进程健康。真车机逐曲听感（响/轻歌增益差异）未实测，待过门。

**2026-11-19 版本推进与仓库整理（本轮）**

- 版本：`2026.11.16+20266` → **`2026.11.19+20267`**（`pubspec.yaml` /
  `app_config.dart` / `update.md` 段标题同步）。因 20266 从未打 tag，直接把未发布的
  `v2026.11.16` 日志段升格为 `v2026.11.19`，不新增空段。
- 新 APK：26,495,237 B，md5 `7e5f7b5979330ff0866fbb50ce996c70`（含可调增益版本），
  versionCode 20267 / versionName 2026.11.19，签名 SHA-256 不变。**未打 tag、未发 Release**。
- 仓库整理：删除本地 9 个 `pre-*` 备份 tag + origin 上 2 个；删除 3 个历史重写前旧分支
  （本地 3 + origin 2）。全部 16 个 `v*` 发布 tag 保留。SHA 归档见 §13。
- 在线核对：origin/master `765b866` 与本地一致；Release 5 个（最新 v2026.10.31）；
  本仓库 artifacts/cache 均为 0；账户 33 仓库 Actions 存储 **34.06 MB / 500 MB**，无复发。
- 上游反馈：`umr-xiaomai/kgka_Music_hl#181`（改进建议：postGain 可调 / +3dB 折中，
  引用 #125/#108/#153/`e9dde17`，明确「非 bug、功能未失效」）。需用 classic PAT 提交
  （fine-grained PAT 对第三方仓库 403）。
- **重要更正**：`96b45bd`(+6dB) 与 `e9dde17`(回退 0/0) 都是**上游自己的提交**；
  `bd9adc7` 只是同步上游把 0/0 带进 fork，并非 fork 主动回退。上游 0/0 是针对 #153
  「开均衡首次播放变电流声」的有意修复。

**2026-11-19 新增：可调「音量增益」设置（5e6756d）**

- 触发：用户反馈《别怕我伤心》开启音量均衡后仍很小声。排除法实测：
  `STREAM_MUSIC 100/100` 未静音、开关 `true`、`Effect ID 267 Enabled y`、
  `threadLoop` 持续增长、AudioTrack `G db=0` 无 ducking、logcat 无打断事件
  → 功能正常，根因是 **+3dB 对低电平音源不足**，且 MBC(2:1 / -16dB)
  只压超阈值部分、对低电平信号不抬升。功能定位是「削弱响的歌」，不是放大轻的歌。
- 实现：设置页「音量增益」5 档（0 / +3 / +6 / +9 / +12 dB），**默认 +3dB**
  （不回退现有听感；0dB 对应上游行为）；`settings.volume_gain_db` 持久化；
  Dart → MethodChannel → `MbcBand.postGain`，会话复用时直接重设参数、无需重建 effect。
- MuMu 实测：`VolumeNormalization: configure: ... gainDb=3.0/6.0/9.0 session=41`
  逐档下发、SP 写入 9.0、force-stop 重启后首条即 9.0、effect chain 保持挂载、无 FATAL。
- 局限：MuMu 无法客观测听感/削顶，真车机需按音源自调；+12dB 大概率触发 limiter。
- 车机全屏原生 `CarPlayerActivity` 的「更多」面板**暂未加**此入口（当前仅设置页），
  如需可后续补 bridge 事件接到 `PlayerController.setVolumeGainDb`。

**2026-11-19 新增：音量均衡恢复增益补偿（postGain +3dB）**

- 背景：排查确认音量均衡链路完整且 MuMu 实测生效（开/关/开闭环，`dumpsys media.audio_flinger`
  里 dynamics_processing effect 挂载/卸载联动），但 `bd9adc7`（v2026.10.28）把 `96b45bd`
  的增益补偿（preGain 2 + postGain 4 = +6dB）回退为 0，导致「只压不抬」、主观效果弱。
- 结论：本应用音源为纯在线流，播放前拿不到整曲 LUFS，真正的逐曲响度归一化纯端上不可行；
  用户拍板恢复增益补偿。
- 实施：`MainActivity.kt` MbcBand `postGain 0→+3.0f`，preGain 保持 0（不推高压缩器输入，
  避免增益被 MBC 压回）；limiter(-1dB/10:1) 兜底形成「抬底不削峰」准均衡。
  不恢复 +6dB（那是当初回退的原因）。
- MuMu 验证：新 APK 覆盖安装（开关 true 保留），起播后 `EffectHal::threadLoop`
  646→856→1711 持续增长证明音频流经效果器，无 FATAL；`EffectDP` 初始化瞬间的 5 条日志为
  AOSP 噪声（含 `SET_VOLUME invalid channel 0`），无功能影响。
- 局限：MuMu 无法客观测听感/削顶，真车机听感待实测；若仍嫌弱可升 +4dB，嫌突兀可降 +2dB。

**2026-11-18 新增：车机全屏「更多」面板差集功能（79b6ccc）**

上游 Flutter 车机页与本 fork 原生 `CarPlayerActivity` 的功能差集一次补齐，5 项全部在 MuMu
车机实例（Android 15）实测通过：

1. **歌词字号**：5 档（85/100/115/130/150%），`CarLyricView.setStyles` 缩放 +
   SharedPreferences（`car_player_prefs/lyric_scale`）持久化，仅影响车机全屏。
2. **详细信息**：`openPage(songDetail)` → `SongDetailPage`（专辑/发行/时长/音源/ID/Hash）。
3. **查看评论**：`openPage(comments)` → `CommentPage`（meta 带 `canComment`：酷狗 hash /
   网易 albumAudioId，本地不显示）。
4. **添加到歌单**：`openPage(addToPlaylist)` → `showAddToPlaylistSheet`（meta 带
   `canAddToPlaylist`：仅酷狗）。
5. **歌词设置**：桌面歌词开启时出现磁贴，`openPage(lyricsSettings)` →
   `DesktopLyricsSettingsPage`。首次开启桌面歌词需悬浮窗权限（系统弹授权页，MuMu 里已用
   `appops set … SYSTEM_ALERT_WINDOW allow` 授予；真机首次使用会走系统弹窗）。

跨层生命周期：原生页发 `openPage` → Flutter `player_page._openCarPage`：
`dismissNative()`（close 通道，只 finish 不发 closed）+ `CarPlayerService.close()`（否则
重进时 `_active` 短路）+ 120ms 延迟 → 根 Navigator push 目标页 → 返回后 setState 重置
`_carHandoff/_handoffSuppressed/_handoffScheduled` → 原生全屏自动重进。三条路径均实测重进正常。

MuMu 点击坐标换算（防再次踩坑）：MuMu 窗口 `nemuwin` 为 1366×768（与设备 1:1），
`_cap_pw.ps1` 截图输出 900×506（×1.5178 缩小）。`input tap` 用**设备坐标**，直接拿截图
像素点会偏。验证可用 `uiautomator` 在 `sh` 通道不可用（libnativeloader 链接失败）。

**领先上游提交的结构**（此前 26 个，本轮 2 提交后共 28 个）：

| 类别 | 提交 |
|---|---|
| release 里程碑（带 tag，绝不可改写） | `fdad8bd`(20261) → `2167769`(20262) → `bd9adc7`(20263) → `c159f35`(20264) → `9e63193`(20265) |
| merge 上游 | `25e6903` → `dd05918`(60bd37d) → `5757ff1`(ced8c47) → `330c506`(60a5f04) |
| 功能/性能 | `d02b51d` 渲染节流 → `bec1aa8` 黑胶 v6 + 停跟踪 pkkuwo → `49066eb` 停跟踪旧 APK → `2a49664` 测试适配 → `79b6ccc` 车机差集功能 → `02c8bed` 音量均衡 +3dB → `5e6756d` 可调音量增益 |
| release 准备 | `3773922` 版本号 20266 → 本轮 `2026.11.19+20267` 版本推进 |
| docs/chore | `62121c1`/`ce9b2d3`/`63347d1` 交接文档、`5d5ace6` lock 刷新、`6e2ef74` .gitignore 忽略根目录 apk、`8e76394` 差集快照、`765b866` 增益补偿快照、20267 整理文档、本轮增益功能文档 |

> 这些提交全部已 push 到 origin。**不要再做「领先 N 就压缩」**：squash 必须 force-push，
> 违反 §7.3（改写已发布历史 + 破坏 5 个 release tag + 扰乱与 upstream 的 merge 基准）。
> GitHub 显示「领先 28」无任何实际代价。上游活跃期「落后」提示会反复出现，属正常。

**2026-11-16 上游合并记录（两批，共 21 个上游提交）**：

1. **60bd37d**（10 提交）：收藏按钮含系统媒体通知、排行榜页、播放恢复/队列重建/搜索竞态修复、R8 开启。冲突 2 处：`albumSongs` 双语义并存（`fetchAll:true` 与 `pageSize:5000` 都可用）；`ios-build.yml` 恢复+改手动触发。
2. **60a5f04**（11 提交）：来电打断误恢复（#175）、蓝牙断开防外放、桌面歌词黑屏（#174）、车载蓝牙歌词标题同步（#166）、下载元数据（#176）。冲突仅 update.md；上游 30 个新测试在 fork 挂（Fake 缺 `errorStream` stub、车机黑宿主架构），已适配。

- CI 决策：`ios/windows-build.yml` 仅手动触发（计费 + 配额）；`flutter-ci.yml` 无 push 触发。
- R8 fullMode + shrinkResources 开启：APK **31.4 MB → 25.2 MB**（-20%），原生层静态引用安全。

线上最新 Release：**v2026.11.20.2**（2026-11-20 发布，versionCode 20281），资产 `app-release.apk` 26,500,897 B，正式签名。此前 v2026.11.19（20267）与 v2026.11.20（20273~20278）均未单独发版，全部并入 `v2026.11.20` 累计发布；`v2026.11.20.1`（20280）、`v2026.11.20.2`（20281）为其后的同日修订版。

已发布版本链（每个 tag = 一次发版）：

| tag | versionCode | 主要内容 | 发布方式 |
|---|---|---|---|
| v2026.10.10 | 20261 | 原生车机全屏播放器首版、CI 省额度、8 图标 rounded、版本号规范 | tag→CI |
| v2026.10.14 | 20262 | 网络兜底（等网续播 / 智能降音质）、同步上游本地歌词匹配与歌单导入 | tag→CI |
| v2026.10.28 | 20263 | 同步上游 3.2.0/3.3.0、CI 去 iOS、`await` 编译修复、本地构建脚本 | 本地构建 + 手动发布 |
| v2026.10.29 | 20264 | 专辑详情无歌修复、车机黑胶唱片按网易云样式复刻 | 本地构建 + 手动发布 |
| v2026.10.31 | 20265 | 黑胶重做（深黑盘体+窄叶方向光+极简外缘）、停止跟踪 `pkkuwo/` | 本地构建 + 手动发布 |
| v2026.11.20 | 20279 | 累计发版：实时响度 AGC 全链路、车机全屏差集、上游功能合入、R8 裁剪 | 本地构建 + 手动发布 |
| v2026.11.20.1 | 20280 | 修复打开音量均衡开关未主动申请 `RECORD_AUDIO`（同日修订版） | 本地构建 + 手动发布 |
| v2026.11.20.2 | 20281 | 四轮 AGC 修复（歌内突变 / P80 / 开场快测一次给足 / +15 上限）+ 复审三处逻辑缺陷收口（同日修订版二） | 本地构建 + 手动发布 |

**版本链说明**：`3773922`（20266）→ … → `79b6ccc`（车机差集）→ `02c8bed`（音量均衡 +3dB）
→ 20267 版本推进与仓库整理 → `5e6756d`（可调音量增益）等，最终全部随 `v2026.11.20`
一起发版（versionCode 20279）；`v2026.11.20.1` 为该版之后的同日单项修订，`v2026.11.20.2` 为再之后的累计修订（四轮 AGC 修复 + 复审收口，20281）。

相对上游的私有差异共 83 文件（+7277 / −431），大头是 `android/` 原生播放器与 `third_party/flutter_lyric/`。

---

## 3. 核心架构：全原生车机全屏播放器

### 3.1 为什么这么做

反编译酷我车机版确认它是**纯原生 HWUI/Skia/GLES**（`DrawLyricView extends android.view.View`，无 `libflutter.so`），而 KA 用 Flutter Impeller/Vulkan。KA 全屏播放时会霸占弱车机的 GPU，导致其他 App 掉帧。结论：全屏期间必须让 Flutter 不再产生任何帧，而不是继续在 Flutter 里抠性能。

### 3.2 组成

| 文件 | 规模 | 职责 |
|---|---|---|
| `android/.../CarPlayerActivity.kt` | ~1600 行 | 全屏 UI 全原生绘制：封面取色渐变背景、左侧黑胶转盘、右侧歌词、进度条、控制行、队列/更多底部弹窗 |
| `android/.../CarPlayerBridge.kt` | ~93 行 | 注册两条 MethodChannel + 缓存状态快照 `snapshot` |
| `android/.../CarLyricView.kt` | ~448 行 | 原生歌词滚动渲染 |
| `android/.../CarLyricPlatformView.kt` | ~81 行 | 把 `CarLyricView` 作为 PlatformView 嵌回 Flutter 侧复用 |
| `lib/services/car_player_service.dart` | — | Dart 控制器：`open()` 拉起原生页、每秒 `_pushSync`、接收原生事件 |
| `lib/ui/pages/player_page.dart` | — | 车机横屏时 Flutter 只返回**纯黑宿主 Scaffold**，绝不绘制自己的全屏 |

通道：`ka.car_player/native`（Dart→原生：open / sync / meta / lyrics / close）与 `ka.car_player/flutter`（原生→Dart：playPause / seek / next / prev / closed / requestSync）。

关键时序：open 时读 `CarPlayerBridge.snapshot` 立即建 UI → `onResume` 发 `requestSync` 让 Dart 推权威状态 → 两次 sync 之间用本地 `elapsedRealtime` 平滑推进进度与歌词 → 暂停即停帧让 GPU idle。播放动作仍回传 Dart 的 `PlayerController`，**音频链路完全不变**。

### 3.3 进入条件

`isCarLayout = 横屏 && ThemeController.instance.carModeEnabled`。开关在「设置 → 车机模式」，持久化键 `theme.car_mode_enabled`；检测到 automotive 设备时默认开启。原生页关闭时（`onClosed`）置 `_handoffSuppressed = true` 并直接退出全屏，不回落到会掉帧的 Flutter 横屏界面。

### 3.4 黑胶唱片的渲染参数（2026-10-30 v6 版：深黑盘体+窄叶光+极简外缘，调参基线）

> 演进：v4 被判"不够黑、发灰" → v5 深黑化（底色压深+面光收窄 ±55°）通过；v5 外缘宽暗带（0.925R~R 叠受光弧+暗侧面+硬收边）被判"外圈大边不和谐" → v6b 极简边：暗侧面收窄到 0.99R~R 且强度减半，受光弧峰值减半、带收窄，沟槽带延到 0.955R。

**架构约束（重要）**：盘体 bitmap 随 discGroup 旋转，因此**只有径向对称元素**（底色/沟槽/暗侧面）能画进盘体位图；一切方向相关效果（光感/受光弧）必须放在不旋转的静态 sheen 层。

`makeVinylBitmap(size)` — 盘体（**2x 超采样**后 FILTER_BITMAP 缩回，cap 2048；否则细沟槽与像素网格共振产生摩尔纹）：

- 底色 RadialGradient：`0xFF0E0E11 → 0xFF0A0A0C(0.7) → 0xFF060608`（v4 的 1B/12/0A 偏灰被实测否决）
- 沟槽：**55 条**，`0.645R ~ 0.955R`，线宽 `ss*0.0016`，交替 `0x0EFFFFFF` / `0x14000000`
- 最外暗侧面（v6b）：**`0.99R~R`** 叠 `0x4D000000`（v5 的 0.985R/0x8C 宽暗带被判不和谐）
- 封面分界暗环：`0.60R`，`0x66000000`
- 最外硬收边：`0xFF060607`

`buildDisc(sizePx)` — 叠加层：封面占 `0.585R`。

`makeSheenBitmap(size)` — 静态光泽层（不旋转）：

1. **窄叶方向光感（v5）**：峰 `-125°`（左上主光源），峰值 `0x26FFFFFF`，**半宽 ±55°**（SweepGradient stops `0/0.0765/0.153/0.847/0.9235/1`，半宽处平滑归零），遮罩 `0.60R~R`；受光区沟槽更明显，其余盘面纯黑
2. **外缘斜面受光亮弧（v6b）**：峰值 **`0x16FFFFFF`**，仅受光侧 ±75°，落在 **`0.955R~0.985R`**（v5 的 0.925R/0x30 宽亮带被判不和谐）

> 调参教训：①盘面"黑度"由底色+面光覆盖角共同决定；②外缘处理宽度超过 ~2% 半径就会读成独立一圈"厚边"，且暗侧面/受光弧任一过强都会放大它——**边缘存在感应远小于沟槽带**；③1px 沟槽必须 2x 超采样；④主观调优必须先渲染候选图供用户选；⑤amend 前必须确认 HEAD 就是目标提交（曾误把代码 amend 进 docs 提交）；⑥多轮迭代后重建提交链用 `git reset --soft <基线>` + 分次 add，比 amend 可靠。

---

### 3.5 全屏页渲染节流（2026-10-31 加，性能基线）

> 背景：车机全屏播放时，同屏的悬浮视频（其他应用）被拖慢。根因不是音频也不是 Flutter，而是**原生全屏页满帧重绘吃满 SurfaceFlinger 合成预算**——窗口每帧 damage，与它同屏的其它层一起被拖慢。

实测（MuMu，发布包 v2026.10.31，`dumpsys gfxinfo` 隔 20 秒取两次 `Total frames rendered` 差值）：

| 阶段 | 20 秒帧数 | 帧率 | App CPU |
|---|---|---|---|
| 优化前（Choreographer 每帧刷新） | 1220 | **61 fps** | 116% |
| 暂停（对照组） | 20 | 1 fps | — |
| 第一步（三个源各自定时节流） | 605 | 30 fps | 42% |
| 最终（统一 tick） | 427 | **21 fps** | 4% |

根因三条：

1. `frameCb`（Choreographer.FrameCallback）每帧写 seek/时间/歌词 → 强制 60Hz 重绘；而进度显示只到秒精度，1Hz 都够
2. 旋转组 `discGroup` 无硬件层，组内 `cover` 反而设了 `LAYER_TYPE_HARDWARE` → 每帧多一次离屏合成 + 重采样约 528×528 盘面位图
3. **多个刷新源若各自独立驱动，invalidate 会落在不同帧上叠加**（15+12.5+5≈32fps，实测 30fps 吻合）

现行机制：

- **统一 tick**（`tickMs = 66ms`，15Hz）：进度/时间/歌词/角度全部在 `tickTask` 里更新 → 同帧刷新
- 进度/时间只在**秒变化**时才写，避免无谓 invalidate
- 旋转**不用 ValueAnimator**（它由 AnimationHandler 每帧驱动，与 tick 不同步会额外造帧），改为 `stepRotation()` 按经过时间算角度：`(rotAnchorAngle + dt/32000f*360f) % 360f`
- `discGroup` 设 `LAYER_TYPE_HARDWARE`，**必须放在 `startRotation()` 的早退之前**——`buildDisc()` 重建后是新的 discGroup，新对象要重新挂层
- `cover` 的嵌套硬件层已删除

剩余 21fps 的构成：15fps 基础 tick + 歌词切行时平滑滚动动画（`CarLyricView` 的 `postInvalidateOnAnimation`）的短暂爆发。再降只能动歌词滚动，会损失体验，暂不做。

> 教训：①**多个刷新源必须合并到同一 tick**，否则各自节流也会叠成倍数；②判断页面是否持续重绘，用 `dumpsys gfxinfo` 差值法最快，不需要 root 与 profiler；③**暂停对照组**是证明"持续重绘"最有力的证据（1fps 说明没有隐藏的常驻渲染源）；④全屏 Activity 用不透明主题时下层 FlutterActivity 会 `onStop` 并停帧，已从 `dumpsys gfxinfo` 的窗口段确认（MainActivity 的 ViewRootImpl `visibility=8`）。

## 4. 其他 fork 侧功能

- **网络兜底**（`lib/controllers/player_controller.dart`）：卡顿时置 `_waitingForNetwork`，等网络恢复后自动续播（`isWaitingForNetwork` 暴露给 UI 显示提示）；`smartQualityEnabled`（键 `settings.smart_quality_enabled`，**默认关**）只在打开时才在取不到播放 URL 时降档重试。
- **专辑详情无歌修复**：`lib/services/music_api.dart` 的 `albumSongs(id, fetchAll: true)` 分页拉取（每页 50；`/album/songs` 会拒绝 pagesize≥60），`playlist_detail_page.dart` 专辑分支改用 `fetchAll`。
- **切歌卡顿修复**：`CarPlayerActivity` 队列面板改**懒重建**——`onMeta` 只缓存 `pendingQueueItems` 并置 `queueDirty`，面板可见/再次打开时才真正 `removeAllViews` 重建。原先每次切歌都在 UI 线程逐行 inflate + 逐行起下载线程。
- **vendored 歌词组件**：`third_party/flutter_lyric/`，`pubspec.yaml` 用 `dependency_overrides: flutter_lyric: path: third_party/flutter_lyric` 指向本地副本，以便直接改歌词渲染实现而不受 pub 版本约束。
- **桌面歌词 / 媒体会话歌词**：设置页可把实时歌词推送到车机或第三方车载歌词 App / 媒体标题（供手表、车机仪表盘显示）。
- **CI**：`android-build.yml`（仅 tag `v*` 触发 + `workflow_dispatch`，含可选 `--profile` 包用于帧率分析）、`flutter-ci.yml`；`ios-build.yml` 已在 20263 移除，故此后 Release 只有 APK。

---

## 5. 本地构建环境（已就绪，可直接编）

| 组件 | 位置 / 版本 |
|---|---|
| Flutter | `C:\flutter\flutter`，3.47.8（Dart 3.13.7） |
| JDK | scoop `temurin17`（**必须 JDK17**；系统默认 JDK25 会报 `JdkImageTransform`） |
| Android SDK | `C:\Android\Sdk`：build-tools 37、platform-tools、cmake 3.31.6、NDK 28.2.13676358 |
| platform-37 坑 | 它是 preview 版，AGP 会下成目录 `android-37.0`；已手工建 `android-37` 别名目录并把 `source.properties` 的 ApiLevel 改为 37。cmdline-tools 需最新版（旧 12.0 认不了 android-37） |
| 一键脚本 | `scripts/build-android.bat`：pub get → analyze（仅 error 阻断）→ `build apk --release`；路径可用 `FLUTTER_HOME`/`JAVA_HOME`/`ANDROID_HOME` 覆盖，内置 flutter-io.cn 镜像 |
| 产物 | `build/app/outputs/flutter-apk/app-release.apk`（R8 开启后约 **25 MB**，非 split，可直接装 arm64/x86_64） |
| 耗时 | 冷编约 5–8 分钟；本次含 analyze 实测 3m23s（增量） |

> R8：上游 2026-11-16 起 `isMinifyEnabled = true` + `isShrinkResources = true` + `android.enableR8.fullMode=true`。原生层依赖 `R.drawable.*` 静态引用与 `-keep class com.hoilai.mm.music.**`，**不要**改用 `getIdentifier` 动态取资源，否则会被资源裁剪删掉。

**正式签名**（与线上 Release 同证书）：`android/key.properties` + `android/release-keystore.p12`（PKCS12，alias `ka`），口令在 `build-artifacts/keystore-password.txt`。三者均在 `.gitignore` 内，**不得入库**。证书 SHA-256 = `76a87e479a20f071c829b99d6fa700a886c2d9b08d13a1605777ef153728c750`。缺 `key.properties` 时构建会**回退 debug 签名**——发版前务必确认走的是正式签名（可与线上 APK 的证书指纹比对）。

---

## 6. 版本号规范与发版流程

**版本号**：`versionName` = 发版日期（如 `2026.10.29`）；`versionCode` **从 20261 起逐次 +1**。`pubspec.yaml` 写 `version: 2026.10.29+20264`，`android/app/build.gradle` 自动跟随；同时手改 `lib/config/app_config.dart` 的 `appVersion` / `appVersionCode`。

> 为何不从 1 起：App 内"检查更新"是纯数值比较（服务端 versionCode > 本机），服务端仍是旧 semver `v3.1.0 = 310`，本机用 1/2/3 会永久误报"有更新"。也**禁止**整日期形式 `20261010`（会触发降级/冲突）。

**发版步骤（当前推荐：本地构建 + 手动发布，因 Actions 额度常被打爆）**：

1. 确认工作区干净、功能已提交；`pubspec.yaml` + `app_config.dart` 版本号 +1。
2. 提交并 push master（**必须先 push 再打 tag**，否则建 tag 报 422 "Could not verify object"）。
3. 跑 `scripts\build-android.bat`，产物即 `app-release.apk`。
4. GitHub API 发布：`POST /repos/{o}/{r}/git/tags`（annotated，指向刚推的 commit）→ `POST /repos/{o}/{r}/git/refs` 建 `refs/tags/v<日期>` → `POST /repos/{o}/{r}/releases`（**必须带 markdown 正文**）→ 资产上传到 `uploads.github.com`。
5. 若走 tag→CI 路线：CI 的 release 正文取自 `git tag -l --format='%(contents)'`，在浅克隆里会**退化成 commit message**；构建成功后必须再 `PATCH /repos/{o}/{r}/releases/{id}` 用本地 UTF-8 markdown 覆写正文。凡动过 tag 都要重跑构建 + 重刷正文。

**Release 资产文件命名（2026-12-02 起）**：`jiujiu-music-v<versionName>-<versionCode>.apk`，例 `jiujiu-music-v2026.12.02-20292.apk`。

- **不再使用 `ka-music-` 前缀**。历史资产（≤ v2026.12.01+20291）仍叫 `ka-music-…`，属已发布历史，不回改、不重传。
- 只改「资产文件名」。**tag 名（`v<日期>`）、Release 标题、`applicationId`（`com.hoilai.mm.music`）、仓库名、构建脚本、APK 内部信息均不变**，故可正常覆盖安装、App 内检查更新与下载不受影响（更新走自有服务端下发 URL，不解析 GitHub 资产名）。
- 同日多版换资产时，新旧文件名不同不影响「先传后删」流程。

---

## 7. Git 协作规范（2026-10-28 拍板，以此为准）

1. **一个功能 = 一个 squash 提交**。同一功能的开发、复审 fixup、小改在本地攒着，做完压成单提交再 push；不在 master 上散落 `feat` + `fix(review)` + `chore` 碎提交。
2. **只有发版才打 tag**。日常 push master 不触发构建（CI 已去掉 push 触发）。
3. **绝不改写已发布历史**：不对已 push / 已打 tag 的提交做 rebase、squash、force-push。此前"领先 N 个就整理"的做法已作废。
4. **同步上游用 merge**：`git fetch upstream && git merge upstream/master`，保留 merge 提交，冲突按本 fork 意图解（`pubspec.yaml` 保本地版本号 + `dependency_overrides`，`update.md` 双方功能并入「## 未发布」）。合并前先打安全 tag。
5. fork 私有内容**不得提上游 PR**（CI workflow、签名出库、`.gitignore`、版本号日期化）。真要向上游贡献：从 `upstream/master` 最新 commit 新建干净分支，只移植功能代码。

---

## 8. 推送与凭据

- 裸 `git push` 会失败（全局无 `credential.helper`）。用 `git -c credential.helper=store push origin master`。
- 凭据文件 `~/.git-credentials.bak` 与 `~/.git-credentials` **当前均为有效的 classic PAT**（`ghp_` 开头；2026-11-22 实测两者 `GET /repos/...` 均 200、`permissions.admin=true`）。早期记录的「`.bak` 是 fine-grained PAT / `.git-credentials` 里的 `ghp_` 已失效」已过时。两者都是明文凭据文件，只可在脚本里读取到变量后用于认证，**不得打印内容、不得入库**；`git -c credential.helper=store push origin master` 走的是 `~/.git-credentials`。
- 我的账号对 `umr-xiaomai` 无写权限，`git push upstream` 会 403（且 push URL 已设为 `no_push`）。
- **git-over-HTTPS 代理（192.168.7.26:20170）时好时坏**；代理挂但 `api.github.com` 可达时，改走 **Git Data API** 推送：`POST /git/trees`（`base_tree` + 内联 content）→ `POST /git/commits` → `PATCH /git/refs/heads/master`。
  ⚠️ Data API 绕过 autocrlf，写进去的是 **CRLF**，而 base/上游是 LF → 之后 merge 会出现"整文件假冲突"。**用 Data API 前后都要把文件规范成 LF。**
- 历史上做过一次「线性化压缩」（21→15→5 个领先提交，全程 tree 逐字节不变：`git commit-tree` 造里程碑 + 顶部 merge 保 upstream 为祖先 + Data API 重对齐 tag）。**今后不再对已发布历史使用**，仅作技术记录。

---

## 9. 测试方法（MuMu 模拟器 x86_64）

工具：`C:\Program Files\Netease\MuMu\nx_main\MuMuManager.exe`（**不要用鼠标点 Windows UI**，走命令行）。会话工作区有 `mm.sh` 封装：`bash mm.sh "shell cmd"` 执行、`bash mm.sh shot name.png` 截图回传。

```bash
MM="C:/Program Files/Netease/MuMu/nx_main/MuMuManager.exe"
"$MM" control launch -v 1                      # 未运行时先启动，等 sys.boot_completed=1
"$MM" control app install -v 1 -apk "E:/QClaw/KA-music/build/app/outputs/flutter-apk/app-release.apk"
"$MM" sh -v 1 --cmd "am force-stop com.hoilai.mm.music; am start -n com.hoilai.mm.music/.MainActivity"
sleep 8; "$MM" sh -v 1 --cmd "input tap 190 260"   # 点迷你播放器封面 → 横屏自动 handoff 进原生全屏
```

要点与坑：

- 设备物理竖屏 768×1366、系统强制横屏，窗口 `nemuwin` 为 1366×768（与设备 1:1）。当前 `_cap_pw.ps1` 截图输出 **900×506**（缩小 ×1.5178）：`input tap` 必须用**设备坐标 = 截图坐标 × 1.5178**，直接拿截图像素会偏（曾点左列命中右列）。量坐标时可用 `_cap_mumu.ps1`（不缩放）或除回 1.5178。
- `uiautomator` 在 `MuMuManager sh` 通道不可用（`libnativeloader.so` 链接失败）；`adb connect 127.0.0.1:<adb_port>` 会被拒，只能走 `sh -c`。悬浮窗权限可直接 `appops set com.hoilai.mm.music SYSTEM_ALERT_WINDOW allow`。
- 直接 `am start .CarPlayerActivity` 只会看到空壳——它需要 Dart 侧的 `CarPlayerBridge.snapshot`，必须走 App 正常路径进入。
- `monkey -p ... -c android.intent.category.LAUNCHER 1` 经 MuMuManager 会被参数拆分而失效，用 `am start`。
- 确认设备上就是刚编的包：本地 `md5sum app-release.apk` 对比设备 `md5sum /data/app/*/com.hoilai.mm.music*/base.apk`。
- 视觉类改动要**量化**而非凭感觉：截图后用 PIL 沿半径采样环向亮度（如 r=0.75R / 0.85R / 0.963R，每 15° 一点），比较改动前后幅度再下结论。

---

## 10. 待办与已知问题

- [x] ~~发版 20282~~：**已于 2026-11-21 发布**（tag `v2026.11.21`，tag object `08d1029b`，Release id `452981983`，versionCode 20282 / versionName 2026.11.21，资产 md5 `c6f7376e…`，latest）。续六~续十六共十一轮累计修复一次收口；曾误建 `v2026.11.20.3` tag（未建 Release），经用户纠正后删除，按 §7.3 以独立提交 `41a63db` 修正版本号、不改写已 push 历史。
- [x] ~~发版 20281~~：**已于 2026-11-20 发布**（同日修订版二 tag `v2026.11.20.2`，tag object `a3e2ff4e`，Release id `452385977`，versionCode 20281，资产 md5 `c4d60dbf…`，latest）。因 `v2026.11.20`、`v2026.11.20.1` tag/Release 已占用且按 §7.3 不得改写已发布历史，故新建 `v2026.11.20.2`，上两版保持不动。
- [x] ~~发版 20280~~：**已于 2026-11-20 发布**（同日修订版 tag `v2026.11.20.1`，Release id 452112971，HEAD `2cb77ce`，正文 900 字符带 markdown，资产 md5 `9a19172c…`）。因 `v2026.11.20` tag/Release 已占用且按 §7.3 不得改写已发布历史，故新建同日修订版 tag，上一版保持不动。
- [x] ~~下次发版 20265~~：**已于 2026-10-31 发布**（tag `v2026.10.31`，Release id 429646924，正文带 markdown）。
- [x] ~~下次发版 20273~~：**已于 2026-11-20 发布**（tag `v2026.11.20`，Release id 451755386，HEAD `f5a14df`，versionCode 20279，正文带 markdown）。以下为当时的发版清单，留作历史记录。含此前 20267 的全部 ①全屏页渲染节流（`d02b51d`，§3.5）②两批上游合并（收藏/排行榜/R8/打断修复/蓝牙防外放/下载元数据）③R8 裁剪 ④车机全屏差集 5 项功能（`79b6ccc`）⑤音量均衡恢复增益补偿 +3dB（`02c8bed`）⑥可调音量增益 0~+12dB（`5e6756d`）⑦实时响度自动增益 AGC（`6469f47`）⑧AGC 设置菜单假死修复（`c1b8967`）⑨auto/fixed 策略切换卡顿优化（`5bec594`）⑩实时增益自动轮询（`9ea8b4a`）⑪自动增益方向错乱修复（`df0a18e`）⑫**官方 PEAK_RMS 测量替换 8bit 波形手算**（`c1c2cbf`，测得值准确性根治，MuMu 日志实测验证）。剩：真车机实测过门（含 AGC 逐曲听感与削顶、菜单连点、策略切换手感、轮询数值变化、响/轻歌增益方向） → 打 tag `v2026.11.20` → 用本地 APK（md5 `663f1786…`）发 Release。**发版门（历史表述，语义已过时）：真车机实测悬浮视频流畅 + 来电/蓝牙断开行为 + AGC 自动增益听感（现行语义为「偏轻的歌补增益、正常/偏响的歌保持原样」，非「响歌减增益」）+ 设置菜单不假死 + 策略切换不卡顿 + 轮询刷新数值**。注：真车机逐曲听感仍未实测，MuMu 已覆盖安装、效果链与 AGC 日志实证。
- [x] ~~下次发版 20272~~：已被 20273 覆盖，不再单独发版（2026.11.20 未打 tag）。
- [x] ~~下次发版 20271~~：已被 20272 覆盖，不再单独发版（2026.11.20 未打 tag）。
- [x] ~~下次发版 20270~~：已被 20271 覆盖，不再单独发版（2026.11.19 未打 tag）。
- [x] ~~下次发版 20269~~：已被 20270 覆盖，不再单独发版（2026.11.19 未打 tag）。
- [x] ~~下次发版 20268~~：已被 20269/20270 覆盖，不再单独发版。
- [x] ~~下次发版 20267~~：已被 20268/20269 覆盖，不再单独发版。
- [x] ~~合并后 MuMu 实测（R8 首开风险点）~~：2026-11-16 于车机实例（Android 15）冒烟全部通过——冷启 968ms、Flutter 分栏首页/排行榜/专辑详情正常、原生全屏页黑胶/歌词/控制完整、收藏变实心、帧率 19.5fps、无崩溃。详见 `memory/2026-11-16.md`。
- [ ] 渲染节流仍需**真车机**实测悬浮视频是否恢复流畅（MuMu 19.5fps 已验证节流生效）；未通过则降 tick 至 12Hz（旋转每帧 0.9°）。
- [ ] 若车机实测仍嫌卡：下一档可动歌词切行滚动动画频率（§3.5 末段），或把 tick 降到 12Hz（旋转每帧 0.9°，仍在可接受范围）。
- [x] ~~领先提交精简~~：2026-10-31 做了一次「外科式压缩」15→8（保留全部 5 个 release 里程碑及其 tag；只压缩中间过程提交，tree 逐字节不变）。备份分支 `backup-pre-squash-20261031` 等 3 个旧分支及全部 `pre-*` tag 已于 **2026-11-19 清理**（SHA 归档见 §13）。
- [x] ~~仓库里仍跟踪着两个 29.7 MB 的历史 APK~~：2026-11-16 已 `git rm --cached`（`49066eb`）。历史 blob 仍在，彻底清需 git-filter-repo —— **不要做**（破坏 release tag）。
- [ ] 黑胶观感仍属主观调优项，当前基线为 v6（§3.4）；若要再改，先渲染候选图供用户选，再动代码。
- [ ] 性能回归检查：改动任何周期刷新逻辑后，用 §3.5 的 gfxinfo 差值法复测帧率，目标 ≤25fps。
- [ ] Actions 免费额度常被耗尽（曾出现 "Actions has been disabled"），因此**本地构建是主路径**，CI 为备用。
- [ ] 20263 起不再产 iOS 包；如需 iOS，要恢复 `ios-build.yml` 并重新验证。
- [ ] 上游（`umr-xiaomai`）仍在活跃提交，定期 `git fetch upstream` 看是否有值得并入了的功能（本 fork 的播放器页与上游冲突面较大，merge 时留意 `player_page.dart` / `player_controller.dart`）。
- [x] ~~向上游反馈音量均衡效果偏弱~~：2026-11-19 已提交 `umr-xiaomai/kgka_Music_hl#181`（改进建议，非 bug 报告）。若上游采纳可调 postGain，再考虑提最小 PR。
- [x] ~~仓库整理（备份 tag / 旧分支）~~：2026-11-19 清理完成，详见 §2 与 §13；在线状态与 Actions 配额已核对。

---

## 11. 记忆与日志位置

- 会话工作区（WorkBuddy）：`C:\Users\XXK\WorkBuddy\代可行`。项目长期记忆 `MEMORY.md`；每日日志 `memory/YYYY-MM-DD.md`（append-only）。
- 跨项目通用技巧（GitHub Data API 推送、MuMu 操作、Windows 中文写入用 Python/heredoc 等）在全局 `MEMORY.md`。
- 临时脚本与截图放会话工作区（`C:\Users\XXK\.qoderworkcn\workspace\<id>`），不要往仓库根扔。**注意**：MSYS 的 `/tmp` 原生 Python 读不到，落盘要用工作区绝对路径。

---

## 12. 常用命令速查

```bash
cd /e/QClaw/KA-music
git status -sb
git rev-list --left-right --count upstream/master...master     # behind / ahead
git fetch upstream && git merge upstream/master                # 同步上游
git -c credential.helper=store push origin master              # 推送

# 本地构建（release，正式签名）
cmd //c "scripts\\build-android.bat"            # 建议把输出重定向到 build_*.log（*.log 已 gitignore）

# 版本号核对
grep -n "^version:" pubspec.yaml
grep -n "appVersion\|appVersionCode" lib/config/app_config.dart

# 静态检查
flutter analyze --no-fatal-infos --no-fatal-warnings
```

---

## 13. 历史备份引用归档（2026-11-19 清理）

以下引用已删除（本地 + origin），SHA 仅作追溯用；删除前已确认这些分支是历史重写前的
旧快照，内容均由 master 上的新提交覆盖，无独有代码。`v*` 发布 tag 全部保留。

**已删 `pre-*` 备份 tag（本地 9 个；origin 仅 `pre-squash-20261010/1011` 两个）**：

| tag | commit SHA |
|---|---|
| pre-merge-lyrics-20261029 | `792e74f` |
| pre-merge-upstream-20261012 | `bd4ca8d` |
| pre-merge-upstream-20261116 | `ce9b2d3` |
| pre-merge-upstream-20261116b | `5757ff1` |
| pre-rewrite-20261029 | `50448b3` |
| pre-squash-20261010 | `a6b391e` |
| pre-squash-20261011 | `760f882` |
| pre-squash-net-trio-20261014 | `fcf3ace` |
| pre-squash-trio-20261012 | `e0630d7` |

**已删旧分支（本地 3 个；origin 仅前两个）**：

| 分支 | SHA | 说明 |
|---|---|---|
| backup-pre-squash-20261031 | `ce66305` | 2026-10-31 压缩前备份，领先 master 10 提交 |
| feat/perf-kuwo | `4536462` | 10 月车机播放器早期实验分支，领先 3 提交 |
| tidy-net | `5cef6a9` | 10 月网络兜底分支，领先 7 提交 |

注：三个分支 `--merged master` 均为 false（历史重写导致 SHA 断链），但 tree diff 中的
「大量删除」是 master 后来新增文件在旧快照上不存在所致，非独有功能丢失。

---

**2026-11-29 续七十二（发版）：新建 v2026.11.29+20289，收口续六十九~续七十一及车机切换优化**

- 触发：用户「发版」。策略同续六十八 = **新建 v2026.11.29+20289，保留线上 v2026.11.23 / v2026.11.22 旧 Release**。
- 本版含已提交但未发的 `fa13bdf`（负增益上限 -24→-3dB）、`860356b`（车机作者字号放大 / 启动自动播放从头）以及本轮新提交：
  - `3e7204a` perf(car)：去车机切换滑动动画 / 消黑白闪 / 进入 100ms 淡入 / 歌词整像素脏检查；
  - `69b7651` feat(audio)：响度三档 -16/-12/-8 → -14/-10/-6（标准档对齐酷我）；
  - `88c5b00` feat(car)：磁带封面取中上 / 播放缓存上限 300→150MB / 更新日志；
  - `40c648a` release：版本号 `2026.11.23+20288` → `2026.11.29+20289`（`app_config.dart` 同步）。
- 流程（§6 本地构建 + 手动发布）：先 `git push origin master`（`bb45698..40c648a`，先 push 再打 tag）→ 本地 `flutter build apk --release`（约 113s，exit 0；首次后台任务因管道捕获误判 failed、实为未完成，重跑取到新包）→ `git checkout -- pubspec.lock` 还原镜像 URL → Git Data API 建 annotated tag object `ee74279`（纯中文 message）→ `POST /git/refs` 建 `refs/tags/v2026.11.29` → `POST /releases`（id `462095669`，名称 `v2026.11.29+20289 · 车机切换优化与响度抬升`，正文 1526 字符取自 update.md v2026.11.29 段，`make_latest` 传字符串 `"true"`）→ `uploads.github.com` 上传资产 `jiujiu-music-2026.11.29-20289.apk`。
- APK 实证：32,147,051 B / md5 `d2ddfbc88e4bd843c0c3d4ad244dbdf3` / sha256 `a72f5932c2efc2ad7733fb3e6114d7b5c63876f8e30670c2adf44de30fceabbd`；`aapt dump badging` = versionCode **20289** / versionName **2026.11.29**；`apksigner verify --print-certs` 正式证书 SHA-256 `76a87e47…c750`（与历史一致，可覆盖安装）；GitHub 资产 `digest` 与本地 sha256 完全一致。
- 线上验证：`GET /releases` = **3 个**（454421392 / 455047902 / 462095669，旧版保留）；`GET /releases/latest` = `v2026.11.29` ✅；`GET /git/ref/tags/v2026.11.29` = annotated object `ee74279`（type=tag）指向 commit `40c648a`；`master` 本地与 origin 均为 `40c648a`。
- 坑复用：① 后台构建任务若用 `Tee-Object | Select-Object -Last N` 组合，长日志可能因管道捕获误报 `Status: failed` 且 APK 未更新——改用纯 `> log 2>&1` 重定向重跑即可；② 其余同续六十八（`make_latest` 字符串、正文用 UTF-8 文件、cmd //c 前不加 MSYS_NO_PATHCONV）。
- 状态：**已发版（本地 `40c648a` = origin/master = 远端 tag `v2026.11.29` = latest Release）**。未跟踪的调试截图未入库。

---

**2026-12-01 续七十三（发版）：新建 v2026.12.01+20290，收口车机切换封面缓存与内存治理**

- 触发：用户「发版」。策略同续六十八/七十二 = **新建 `v2026.12.01+20290`，保留线上 `v2026.11.29` / `v2026.11.23` / `v2026.11.22` 旧 Release**。
- 本版内容（单个 squash 提交 `53b798b`）：车机全屏封面补**三级缓存**（内存 LRU 24MB 跨 Activity 存活 + 磁盘 `cacheDir/car_cover` 64MB 按 mtime 淘汰 + 网络，临时文件 rename 防半截）、封面解码封顶 512 边长 / 模糊背景封顶 256、修复 `buildDisc` 末尾无条件 `loadCover` 造成的自打断（`coverToken` 自增废弃进行中下载）、磁带 9 张 PNG 贴图改进程级按档缓存（并因此移除旧档 `recycle`）、自定义背景图统一 1080 宽 `ResizeImage` 且两处共用一个 provider key、本地专辑封面缓存由无界 `Map` 改为 48 条 / 24MB 双上限。
- 前置实测依据（续七十二之后的排查）：原生首帧 34–95ms、封面首次就绪 ~377ms 且同曲二次进入耗时一致（证明零缓存）、磁带贴图重解码 4.5–7.0ms/次（模拟器）；CPU 主界面 3.72% / 车机页 4.50%（15fps 为刻意节流 `tickMs=66`）；内存为水位型非泄漏型。已论证不做：④加载线程取消（峰值 +4，keyevent 下发 150–250ms 远高于加载）、⑤去 `postFrameCallback`（收益 1 帧、风险不对称）、图片缓存全局收紧到 48MB（A/B 实测 PSS 在噪声内，已回退 100MB/1000）。
- 流程（§6 本地构建 + 手动发布）：先 `git push origin master`（`054172a..53b798b`，先 push 再打 tag）→ 跑 `scripts\build-android.bat`（`flutter pub get` + `analyze` + `build apk --release`，Gradle `assembleRelease` 172.6s，exit 0）→ `git checkout -- pubspec.lock` 还原镜像 URL → Git Data API 建 annotated tag object `4a14239` → `POST /git/refs` 建 `refs/tags/v2026.12.01` → `POST /releases`（id `464527902`，名称 `v2026.12.01+20290 · 车机切换提速与内存治理`，正文 982 字符取自 update.md v2026.12.01 段，`make_latest` 传字符串 `"true"`）→ `uploads.github.com` 上传资产 `ka-music-v2026.12.01-20290.apk`。
- APK 实证：32,147,939 B（30.7MB）/ md5 `317e27af82fe4c6c35407024f486dc42` / sha256 `ad0b5d0a99510b1c69b4f87ac48ee854546d20ca54964809f8ae49df9b529a04`；`aapt2 dump badging` = versionCode **20290** / versionName **2026.12.01** / minSdk 26；`apksigner verify --print-certs` 正式证书 SHA-256 `76a87e479a20f071c829b99d6fa700a886c2d9b08d13a1605777ef153728c750`（与历史一致，可覆盖安装）。
- 线上验证：`GET /releases/tags/v2026.12.01` 资产 1 个 `state=uploaded`、size 与本地一致；`GET /releases?per_page=2` 首位即 `v2026.12.01`（latest）✅，`v2026.11.29` 顺位第二、旧版保留。
- 装包验证（发版前已完成，本轮改动与所装包内容一致）：MuMu 覆盖安装后磁带封面正常、黑胶圆图正常、无 FATAL/OOM，`CarProbe` 打点探针已全部删除（`grep` 0 残留）。
- 状态：**已发版（本地 `53b798b` = origin/master = 远端 tag `v2026.12.01` = latest Release）**。未跟踪的调试截图与 `build-artifacts/`、`*.log` 均未入库。
- 遗留（仅代码级验证、无实测数据）：自定义背景图路径（本机未设背景图）、本地音乐封面缓存（本机无本地曲库），二者均只做了逻辑评审。后续可选方向：`onTrimMemory` 时主动清原生封面缓存与 Flutter 图片缓存（属运行时策略，不是稳态削减，需另行评估）。

---

**2026-12-01 续七十四（同步上游）：合并 upstream/master 2 个提交，解 6 处冲突**

- 触发：用户「拉取一下上游的更新」。
- 上游新增：`2cfb596`（Merge PR #184）+ `464f7b4`（Fix playlist TXT export and player queue and playback regressions），19 文件 +1846/−540。要点：① 新增 `lib/ui/widgets/player_queue_view.dart`，播放队列从底部弹窗改为统一队列页（`player_page` 变 3 页：封面 0 / 队列 1 / 歌词 2）；② 新增播放列表 TXT 导出（`playlist_export.dart`）；③ 收藏抽成 `FavoriteAction`（`favorite_button.dart`），队列行内可收藏；④ 播放请求串行化重构：`_beginSourceChange(playbackIntent:)` / `_finishSourceChange(requestSerial)` / `_serializeSourceChange`，`_startPlayback` 新增 `expectedRequest` 拦截旧请求；⑤ 音源切换静音统一走 `_setSwitchMuted`（带原音量快照，支持 ducking）。
- 安全 tag：`pre-merge-upstream-20261201` = `dba7909`（合并前 HEAD）。
- 冲突 6 处 / 2 文件（`player_controller.dart` 5 处、`player_page.dart` 1 处），其余 17 文件自动合并：
  - `playSong`：采用上游 `_beginSourceChange`（已含 `_pendingPlaybackIntent` 赋值与完成兜底计时器取消），保留本 fork 的 `_settlePreviousTrackRms()`（切歌前结算上一曲端上 RMS）与 `_resetRecovery()`；`_startPlayback` 补传 `expectedRequest: requestSerial`。
  - 冷启动恢复路径：保留本 fork 的 `fromStart` 从头播放语义与增益预置三件套，并入上游 `await _setSwitchMuted(false)`；删除本 fork 重复的 `isPreparing = true`（`_beginSourceChange` 已置位）。
  - **删除旧的 `if (wasPlaying) setVolume(1.0)`**：上游 `_setSwitchMuted(false)` 会还原到静音前原值，旧代码既冗余又会把用户自定音量覆盖成 1.0。
  - `player_page`：保留 `_carHandoff` / `_handoffSuppressed` / `_handoffScheduled` 车机接管字段；**页数变为 3 页后 `_lyricPageVisible` 必须改用 `_lyricPage` 常量**（原 `_page == 1` 会误判队列页为歌词页），并并入上游 `_goToPage`。
- 校验：`flutter analyze` **0 error**（16 条历史 info/warning）；`flutter test` **211 项全通过**；`scripts\build-android.bat` exit 0；合并提交 `3c5f085` 已推 origin/master（`dba7909..3c5f085`）。
- MuMu 冒烟（装 2026.12.01+20290 合并包）：冷启动 / 切歌（`_serializeSourceChange` 日志 request=2,3,4 全部 started playing=true）/ 车机全屏进入退出 / 磁带↔黑胶切换 / 队列弹窗（5 首、清空、定位、行内心形）/ 收藏变实心红 —— 全部正常，无 FATAL/OOM。
- **顺带定位到一个既有缺陷（非本次合并引入）**：车机磁带标签区的**浅色封面几乎看不见**，视觉上像没有封面。证据链：① `CoverProbe` 临时打点显示该曲 `url=http://imge.kugou.com/...jpg bytes=38337 bounds=400x400 mime=image/jpeg`，下载与解码均成功；② 同一首歌切到黑胶形态，圆盘中心**正常显示该封面**（灰白渐变+白字），说明 `publishCover` 通路正常；③ 装回线上 `v2026.12.01` 的 Release 资产（md5 `317e27af…`，合并前代码）复测，磁带形态同样无图 → **与本次合并无关**。根因（第二轮探针修正）：**封面其实一直在绘制**，`src=Rect(0,76-400,243)`、`dst=RectF(132,180,1800,880)`、`shell` 标签区实测 alpha=0；看不见是两个因素叠加——① 标签区宽高比 2.38:1，方形封面按 `top=(h-sh)*0.33` 只取一条 42% 高度的横带，该曲封面标题在最顶部（y<76）恰好被裁掉，剩下的天空/海面渐变接近纯色；② `pWash = 0x50FFF8EF`（31% 米白，为让 shell 叠印黑字在深色封面上可读）进一步把低对比画面拉平。探针已全部删除（`grep CoverProbe` 0 残留），工作区干净。
- 状态：**已合并、已推送，未发版**。`master` = `3c5f085` = origin/master；APK 未改版本号（仍 20290），仅用于装机验证。

---

**2026-12-01 续七十五：磁带标签区提亮遮罩改为按封面亮度自适应（未发版）**

- 触发：续七十四确认「浅色封面在磁带形态看着像没有封面」后，用户选择「修，按亮度自适应」。
- 实施（`d5ebac0`，仅 `CarCassetteView.kt` + `update.md`）：
  - `setAlbumArt` 时把封面缩到 16×16 求平均相对亮度（`0.299R+0.587G+0.114B`），存 `artLuma`；换封面频率=切歌频率，成本可忽略。取整图平均而非标签区裁剪部分，避免「尺寸变化→裁剪区变化→遮罩跳动」的耦合。
  - 新增 `washAlpha()`：`t=((0.72-luma)/0.72).coerceIn(0,1)`，`α=0x50*t`；亮度 ≥0.72 完全不叠，全黑用满 0x50，中间线性过渡（切歌不跳变）。常量 `WASH_MAX_ALPHA=0x50`、`WASH_LUMA_FULL=0.72f`。
  - `createScaledBitmap` 尺寸相同时返回入参，`if (thumb !== src) thumb.recycle()` 防误回收封面。
- 实测（MuMu，`CoverProbe` 临时打点）：该浅灰白封面 `luma=0.343` → `α` 由 `0x50` 降到 `0x29`；粉紫色封面（另一曲）磁带标签区**清晰显示**且 `B/HD/POSITION NORMAL/90` 黑字仍可读。
- **诚实结论**：遮罩减半后该曲视觉改善有限——真正让它"看着空"的主因是**裁剪**（2.38:1 横带只取 42% 高度、`top=0.33` 把位于最顶部的专辑标题裁掉），不是遮罩。若要让这类封面更"有内容"，需要调 `top` 系数（0.33 → 约 0.15~0.2）或改裁策略，属视觉偏好，待用户决定。
- 探针全部删除（`grep CoverProbe` 0 残留），`flutter analyze` 0 error，构建 exit 0，装机无异常。
- 状态：已提交并推送（`d5ebac0` = origin/master），**未发版**；`update.md` 记为「## 未发布」段，下次发版时改为版本号。
- 补充（同日 20:00）：上游合并的 **6 处冲突**整理为 `docs/merge-2026-12-01-upstream-sync.md`（用 `git merge-file --diff3` 还原三方原文，逐条给「本 fork 版 / 上游版 / 合并结果 / 取舍理由 / 影响」）。其中 **C1 已实测**：`_settlePreviousTrackRms()` 本地命中 0.87–1.60 ms、网络路径 1.30 ms，占整次换源（541–1098 ms）的 0.12–0.3%；`isPreparing` 提前量本地约 1 ms、网络路径约 0.4 s（UI 表现仅为歌词文案更早从「暂无歌词」切到「正在准备音乐...」）；并发重复结算无脏数据（原生 `consumeTrackRms()` 取走即清零，第二次 `samples=0` 直接 return）；连点时 436 ms 排队归因上游 `_serializeSourceChange` 的 `await previous`，与 C1 无关。遮罩按用户决定暂不动（`top` 系数仍 0.33）。

---

**2026-12-01 续七十六（发版）：v2026.12.01+20291，复用 v2026.12.01 Release 换包**

- 触发：用户「update.md 先改成版本号再发版」。今天已发过 `v2026.12.01+20290`，同日第二版。**版本号策略由用户拍板：`2026.12.01+20291` + 复用旧 Release**（不新建 tag、不新建 Release，只换资产 + 改标题正文）。
- `update.md`：删除 `## 未发布` 段，把「磁带标签区遮罩按封面亮度自适应」并入 `## v2026.12.01` 段首条。**不能新建第二个 `## v2026.12.01` 标题**——`about_page.dart:28` 用 `ChangelogVersion.parse` 按 `## ` 分段，同版本号会出现两个条目。
- 版本号：`pubspec.yaml` `2026.12.01+20290` → `+20291`；`app_config.dart` 的 `appVersionCode` 20290 → 20291（`appVersion` 保持 `2026.12.01`）。
- 代码改动无新增：仅 `d5ebac0`（`CarCassetteView.kt` 遮罩亮度自适应 + `update.md`）。本版提交 `b5fb13e` 只含版本号与 update.md 归档。
- 构建：`scripts\build-android.bat` exit 0（1m09s）；`aapt2` = versionCode **20291** / versionName **2026.12.01** / minSdk 26；`apksigner` 正式证书 SHA-256 `76a87e47…c750`（与历史一致，可覆盖安装）。
- APK：32,279,463 B / md5 `3d4ca82565debbb5e9e8c5feb30f52cd` / sha256 `34cb2ffe3762b7879a58e4600673a176c61885a356dc166dfefafe478734fdf5`。
- Release 操作（GitHub API）：`GET /releases/tags/v2026.12.01` → id `464527902`，旧资产 `ka-music-v2026.12.01-20290.apk`(816661566) → **先上传新资产** `ka-music-v2026.12.01-20291.apk`(817272440) 成功后再 `DELETE` 旧资产（避免中间态无可下载包）→ `PATCH /releases/464527902` 改 name 为 `v2026.12.01+20291 · 车机切换提速、内存治理与磁带遮罩修正`、body 取 update.md 该段 + 一行「同日第二版」说明（1019 字符）。
- 线上校验：`GET /releases/tags/v2026.12.01` 资产仅 1 个、size 与本地一致、`state=uploaded`；`GET /releases?per_page=3` 首位仍是 `v2026.12.01`（latest 未被破坏），`v2026.11.29` / `v2026.11.23` 保留。
- 装机冒烟（MuMu 20291）：冷启动 → 切歌 → 车机全屏，磁带标签区显示封面图像、歌名/歌词/控制条正常，无 FATAL/OOM。
- 状态：**已发版**（本地 `b5fb13e` = origin/master；远端 tag 仍 `v2026.12.01`，Release 内容已替换为 20291）。遮罩 `top` 系数仍 0.33，未动。

---

**2026-12-09 续七十七（同步上游）：合并 upstream/master 20 提交，6 处冲突按播放闸门映射解决**

- 触发：用户「检查上游是否有更新」→ 确认有 20 提交后「可以合并，按映射逐处解冲突」。安全 tag `pre-merge-upstream-20261209` = `81b0a24`。
- 上游 `2cfb596..f969285`：25 文件 +3509/−198。① PR #190 音频路由防误外放 B1–B9：新增 `playback_guard.dart`(395 行)/`audio_route_monitor.dart`(344 行)，`player_controller.dart` +467 行，统一闸门 `_guard.decide(origin, route)`，断连暂停持久化，MIUI pause/becomingNoisy 竞态修复；② PR #191 歌手全部专辑分页与搜索热搜开关：新增 `artist_albums_page.dart`/`artist_album_card.dart`/`search_ui_settings.dart`，`main.dart` 首帧前 `SearchUiSettings.instance.init()`。新增 `upstream/review/pr190-fix` 分支无额外提交。
- 冲突 6 处 / 3 文件（预演 `git merge-tree --write-tree`，与实际一致）：
  - **C1 `_startPlayback` 入口**：采用上游唯一闸门 `_guard.decide()`，删除 fork 的 `_resumeBlockedByDisconnect` / `_interruptionRequiresPause` 双守卫与 `allowDuringInterruption` 旁路。理由：保留会形成双闸门、复现上游正要修的 B1「点了没反应」；fork 的断连/打断语义已被 PlaybackGuard 三路状态覆盖。
  - **C2 `togglePlay`**：上游删掉 `allowDuringInterruption` 参数、改为 `PlayOrigin origin`；fork「用户点播放越过打断态」改由 `origin: origin` + 闸门 I3/I4 表达。
  - **C3 `_handleManualPlay`（关键映射）**：`_guard.recordUserPlay()` **+ `_guard.clearFocus()`**。前者清断连/用户暂停挂起；后者不可省——上游 `decide(userTap)` 在 transient 焦点下返回 defer，而 fork 修复的是「焦点只收到 begin、end 丢失 → 用户点播放没反应」。`clearFocus()` 是上游为「用户重新申请焦点」提供的出口。闸门 transient defer 规则未改，`playback_guard_test` 仍覆盖。fork 原清的三个布尔已无读者，不保留。
  - **C4 `prepareRestoredSong` 文档**：合并 fork 的 `fromStart` 说明与上游的闸门说明。
  - **C5/C6 `app_config.dart` / `pubspec.yaml`**：保留 fork 品牌名「九九音乐」与日期化版本 `2026.12.01+20291`，不采纳上游 `KA Music` / `3.4.0+340`。
- **测试驱动修正**：首轮 `flutter test` **281 通过 / 1 失败**，失败项恰是 fork 回归用例 `manual play works after an interruption that never sends end`——暴露 C3 只写 `recordUserPlay()` 不足以解除 transient 焦点。补 `clearFocus()` 后 targeted 81 项、全量 **282 项全通过**。这是本轮唯一靠测试发现并纠正的映射遗漏。
- 自动合并文件的语义核对：`settings_page.dart` 双方新增项共存（fork 的自定义 API 地址 + 上游热搜开关）；`test/audio_interruption_test.dart` fork 的 `errorStream` Fake 补齐与回归用例均保留；`music_api.dart` 的 `fetchAll` 全量分页语义保留。
- 校验：`flutter analyze` 0 error（16 条历史 info/warning）、`flutter test` 282 项全过、`scripts\build-android.bat` exit 0。
- 装机验证受限：MuMu 本次 adb 桥接异常（`vm not ready`，改用 `MuMuManager sh -v 0` 通道安装/启动），且重启后 `shared_prefs` 无登录 token，App 停在登录页。已确认冷启动到登录页渲染正常、无 FATAL；**首页/车机页/音频路由真机场景未能复验**，需用户登录后补测（闸门逻辑已由 81 项针对性单测覆盖）。
- 状态：**已合并并推送**（merge commit `6e678a4`，`81b0a24..6e678a4`），**未发版**，版本号仍 `2026.12.01+20291`（与线上同号，下次发版须 +1 到 20292）。`pubspec.lock` 构建后已还原；工作区仅余未跟踪截图与日志。

---

**2026-12-20 续七十八（同步上游）：合并 upstream 5.0.0 破坏性大版本，18 文件 / 48 冲突逐处融合**

- 触发：用户「从上游获取代码」→ 确认 `42132ff..ea7cb25`（150+ 提交、386 文件 +30728/−23894、新增 tag `v4.0.0`）后拍板「逐处解冲突完整合并」+「失败时接受降级方案（保留 fork 核心）」；另拍板 `update.md` 取 fork 日志、上游日志存 docs。
- 先出 `docs/merge-plan-2026-12-20.md` 逐处方案再动手。预演 `git merge-tree --write-tree` 得 18 处冲突，实际一致。上游为**破坏性大版本**：3.4.0→5.0.0（code 500）、Levyra/BitChord 全面 UI 重构、`_order` 队列架构（排序器/待播/历史分离）、音质策略（`_decideQuality`/`_currentActualBr`/实际码率降级）、下载调度器与队列快照、桌面小部件、Linux/MPRIS、HarmonyOS 内置字体。
- **冲突处理**（详见 `docs/merge-2026-12-20-upstream-sync.md`）：
  - 保留 fork：九九音乐品牌、日期化版本 `2026.12.01+20291`、AGC 响度均衡、车机原生播放器 handoff、播放闸门、150MB 有损缓存、`update.md` 九九音乐日志、fork 两行标题自适应。
  - 接纳上游：`_order` 队列架构、音质策略 tuple 返回、下载调度器恢复链、深链搜索/小部件开播放页、横屏分栏/下拉拖拽、歌词视图重构、热搜固定开启（删 fork 开关 UI）、下载摘要 channel、无损缓存池。
  - 互补融合：`music_models.dart` 的 `volumeDb`/`volumePeakDb` 与 `actualBr`/`actualFormat` 并存；`player_controller.dart` 11 块把 fork AGC/车机插队/闸门 `clearFocus()` 接到上游架构；`MainActivity.kt`/`.gitignore`/`app_shell.dart` 两边注册代码都保留。
- **关键坑（务必记住）**：
  1. 取 fork 的 `pubspec.yaml` 会丢上游 4 个新依赖（`connectivity_plus`/`just_audio_media_kit`/`media_kit_libs_linux`/`audio_service_mpris`）→ 必须补声明再 `flutter pub get`，否则 30 个编译错误里一半是依赖缺失。
  2. `music_api.dart` 两难：取 fork 缺上游新 API（`userPlaylistsAll`/`reportListeningTime` 等，20+ 错）；取上游缺 `albumSongs(fetchAll)`（4 处调用依赖）。**最终以上游为底补回 `fetchAll` 参数**。
  3. 上游 `lib/models/playback_state.dart` 其实是从 fork 的 `player_controller.dart` **抽走的**（`PlaybackMode`/`QueueOrigin`/`parseSavedPosition`/`resolvePositionRecord`/`mergeRebuiltQueue`），player_controller 顶部重复定义必须删、改为 `export`；export 语句须放 import 区，否则 `directive_after_declaration`。
  4. `car_left_player_panel.dart` / `playlist_detail_page.dart` **不能整取 fork 品牌版**——上游对它们是功能性重构（队列交互/队列定位），整取 fork 会让上游队列测试失败；正确做法是取上游版、只把品牌文字改回「九九音乐」。
  5. 合并会丢 fork 符号：`_playbackFileCheckTimeout`（补回常量）、`isCarLayout`（补回 build 内定义）、`_restoreDuckedVolume` 整个 ducking 体系（上游已用 `_session.setDucking` 替代，取上游）；`player_page.dart` 两个 `initState` 撞车需合并方法体；`_playStep` 里依赖 `preservePersonalFmSession`/`_isSameQueue` 的 FM 结算段因上游签名变更而删（交 `_order`/`_leaveFm`），但 `_settlePreviousTrackRms()` 必须保留。
  6. 上游新增测试的 `_Player extends Fake implements AudioPlayer` mock 未实现 fork 独有的 `audioPlayer.errorStream` → `UnimplementedError`；在 fork 构造函数订阅处加 try-catch 防御（真机无影响）。
- 校验：`flutter analyze` **0 error**（16 项既有 info/warning）；`flutter test --concurrency=1` **593 通过 / 2 失败**；`flutter build apk --release` exit 0（31.5MB）。核心回归全过：播放闸门 97 项、队列定位 7 项、播完切歌 3 项、AGC 响度链路。
- **2 个失败均为上游新增测试 vs fork 核心特性的预期差异，非回归**（按降级预案保留 fork 行为，未改 fork 核心去迎合测试）：① `player_interaction_test`「车机歌词跳转」期望 `carMode: true` 下渲染 Flutter `LyricView`，而 fork 车机交给原生 CarPlayerActivity；② `source_change_queue_test`「无损空地址逐级降级」期望恰好 3 次请求，fork 的 AGC 响度预热 `_warmLoudnessMetadata` 会额外补拉一次音源。
- 状态：**已合并、已推送，未发版**。merge commit `30b29b1` + 本记录；`origin/master` 由 `ecf92ad` 推进到本记录提交（一次推送带入 160 个提交，含上游 150+ 提交历史）。版本号仍 `2026.12.01+20291`（与线上同号），**下次发版须 +1 到 `2026.12.02+20292`**，资产名按 §6 规范用 `jiujiu-music-v2026.12.02-20292.apk`。工作区仅余未跟踪截图与日志。

---

**2026-12-22 续七十九：车机全屏歌词非高亮行对比度自适应（未发版）**

- 触发：用户指出「车机端全屏歌词界面的非高亮行对比度过低」，要求优化字体颜色或透明度策略并兼顾背景明暗变化、维持与高亮行的层次。
- 根因（可量化）：`CarLyricView` 非高亮行固定 `0x57FFFFFF`（α0.341）、译文 `0x3DFFFFFF`（α0.239）；背景 = 模糊封面 + 竖向黑色 scrim（`0x67/0x9D/0xD7` = 0.40/0.62/0.84）。WCAG 复核：默认暗底旧对比度约 3.1:1（勉强卡大字 3:1 下限），深黑封面低至约 2.99:1；浅/白封面跌到 2.2~2.4:1。**亮背景下单靠提高透明度也压不住（满白也仅 ~2.6:1）**，必须叠加暗色阴影。
- 方案（三处改动，均 Kotlin 原生 + Dart 常量）：
  1. `CarLyricView.kt`：`baseColor`/`transColor` 改为只取 RGB 作**色相**；实际 alpha 由新增 `backdropLuma`（0..1，背景有效亮度）在 `applyPaints()` 中插值——非高亮行 `0.54→0.80`（`BASE_ALPHA_DARK/BRIGHT`），译文 = 非高亮行 × `0.76`（保持次级层次），高亮行 `activeColor` 纯白不动；同时五支文字画笔 `setShadowLayer` 黑色阴影，alpha `0.24→0.72`、半径 `1.2→3.6dp`、dy `0.8dp`（随亮度 t = `backdropLuma/0.35` 线性递增）。新增 `setBackdropLuma(luma)`（差值 <0.02 忽略），颜色变化经现有 `ensureFadeShaders` 缓存键自动重建渐隐 shader。默认 `DEFAULT_BACKDROP_LUMA = 0.18`（PlatformView 路线折中）。
  2. `CarPlayerActivity.kt`：后台解码 `buildCoverArt` 时对 `blurred` 位图 16×16 求平均感知亮度（`averageLuma`，与 `CarCassetteView` 同法）存 `CoverArt.coverLuma`；`publishCover` 调 `applyLyricBackdropLuma(coverLuma)` → 有效亮度 = `coverLuma × (1 - 0.62)`（`LYRIC_SCRIM_MEAN_ALPHA`，三段 scrim 均值）→ `lyricView.setBackdropLuma()`；无封面/默认背景（`setDefaultBackground`、`loadCover` 空 URL 分支）回 `DEFAULT_BG_COVER_LUMA = 0.20`；`buildUi` 建视图时回填 `lyricBackdropLuma` 防重建闪跳，`onMeta` 每次 applySnapshot 重推 styles 后 `setStyles → applyPaints` 自动重算。
  3. `car_player_service.dart` `_styles()`：`baseColor`/`transColor` 由 `0x57FFFFFF`/`0x3DFFFFFF` 改为 `0xFFFFFFFF`（只传色相，透明度由原生决定），并补注释。
- 对比度实测（WCAG 相对亮度公式）：深黑封面 **6.52:1**（旧 2.99）、默认渐变 **7.08:1**（旧 3.11）、中灰封面 6.82:1、浅灰 5.74:1、白封面中段 4.99:1（顶部 scrim 最薄处 2.59:1 由 0.72 黑阴影补足）。层次：高亮 1.0 ＞ 当前行未唱/非高亮 0.54~0.80 ＞ 译文 0.41~0.61。
- 验证：`scripts\build-android.bat`（pub get + analyze 0 error + build apk release）exit 0，Gradle 110.8s；APK 33,006,685 B（31.5MB）md5 `B6BB0B82C94E2DEEE22B898162F47582`，版本仍 `2026.12.01+20291`、正式证书 `76a87e47…c750`（未改号、仅测试包）；`pubspec.lock` 构建后已还原。`test/` 无对旧颜色常量的断言（grep 零命中）。
- 状态：已提交并推送（`db3e20c`，`9890150..db3e20c`），**未发版**；`update.md` 记为 `## 未发布` 段（`about_page` 解析只认 `## vX.X`，不会展示「未发布」段，下次发版改为版本号即可）。

---

**2026-12-22 续八十：全屏歌词清晰化改版——去模糊/去阴影/去半透明/去渐隐，四档不透明实色（未发版）**

- 触发：用户明确要求「解决歌词文字模糊和视觉不适，确保与背景足够高对比、字体边缘清晰锐利，严禁发虚/过度透明/视觉干扰特效，干净通透、久看不累」。续七十九的「自适应半透明 + 黑色阴影」方向相反（阴影大半径就是发毛源），本续整体推翻重做。
- 逐项根因：
  1. `PlayerController.lyricBlurEnabled` 默认 `true`，全屏歌词 `_LyricViewport` 用 `BlurredLyricView` 给距当前行 ≥2 的行套 `ImageFilter.blur(sigma 0.45~2.2)` + 每行一个 `saveLayer` 离屏层；车机 `CarLyricView.setLyricBlurEnabled` 可选 `BlurMaskFilter` 并切 `LAYER_TYPE_SOFTWARE`。
  2. 手机竖屏歌词样式 `.42/.55/.40`、横屏面板 `.36/.55/.48`、预览行 `.52`、卡拉OK未唱 `.34` 全是半透明白：暗底叠底发灰、亮底透底对比崩坏。
  3. `enableSwitchAnimation: true` 换行缩放/淡入淡出（过渡帧重采样发虚 + 闪烁）；横屏 `fadeRange: FadeRange(32,32)` 与车机 `LinearGradient` 画笔 shader 让边缘行 alpha 渐隐；海报预览 `AnimatedSwitcher` 淡入淡出叠影。
  4. 车机 `CarLyricView` 续七十九的 `setShadowLayer(radius≤3.6dp)` 光晕 + `isFakeBoldText=true` 描边加粗 + 非整像素基线；背景遮罩顶部太薄（车机 `.40`、手机 `.24`），纯白封面下白字仅约 2.9:1，任何透明度调整都救不回。
- 改动清单：
  1. `CarLyricView.kt` 重写渲染纪律：五支画笔纯色直绘，删除 `BlurMaskFilter` / `setShadowLayer` / 上下渐隐 shader / `setBackdropLuma` / `setLyricBlurEnabled` / 亮度自适应；粗体改真实 `Typeface.create("sans-serif", BOLD)`（`isFakeBoldText=false`），译文用 NORMAL；字号按整像素取整、左边与基线 `roundToInt`、高亮裁剪用整像素 `clipRect(left, top, left+hlPx, bottom)`；`setStyles` 强制颜色 `or 0xFF000000`，默认 `#DCE0E6 / #FFFFFF / #D2D7DF`。
  2. `CarPlayerActivity.kt`：删除 `lyricBackdropLuma` / `LYRIC_SCRIM_MEAN_ALPHA` / `DEFAULT_BG_COVER_LUMA` / `applyLyricBackdropLuma` / `averageLuma` / `CoverArt.coverLuma` / `PREF_LYRIC_BLUR` / `applyLyricBlur` 及 meta 分支；`setDefaultBackground` 遮罩改 `0xA3/0xC2/0xE6`（.64/.76/.90）。
  3. `car_player_service.dart`：`_styles()` 下发不透明调色板 `baseColor 0xFFDCE0E6 / activeColor 0xFFFFFFFF / transColor 0xFFD2D7DF`；`_metaMap`/`_metaSig` 删除 `lyricBlurEnabled`。
  4. Dart 全局删 `lyricBlurEnabled`（`player_controller.dart` 字段/方法/key/恢复、`settings_page.dart` 开关磁贴、`appearance_settings_page.dart` 联动调用与文案）；`blurred_lyric_view.dart` 删除 `ImageFilter`/`saveLayer` 逻辑，改名 `_CrispLyricPainter` 纯平面绘制（保留类名 `BlurredLyricView` 以免动测试 import）。
  5. `player_page.dart`：新增四档调色板常量 `_lyricWhite/_lyricActiveBase/_lyricInactive/_lyricTranslation`；竖屏、横屏面板、海报预览、`_LyricText` 卡拉OK 全部换不透明实色；`enableSwitchAnimation: false`、`fadeRange: null`；预览去掉 `AnimatedSwitcher`；`_ArtworkBackground` 渐变改 `.64/.76/.90` + 6% flat（顶部合成 .662）。
- 对比度实测（最坏情况：纯白封面 + 遮罩，WCAG 相对亮度）：手机顶部 白 7.34 / 当前行未唱 6.42 / 非高亮 5.54 / 译文 5.08；车机顶部 6.69 / 5.85 / 5.05 / 4.63；中段均在 7.5:1 以上。四档全部 ≥ 4.5:1。层次 = 纯白高亮 ＞ #EDF0F4 当前行未唱 ＞ #DCE0E6 非高亮 ＞ #D2D7DF 译文（叠加字号/字重差）。
- 验证：`flutter analyze --no-fatal-infos --no-fatal-warnings` 0 error（16 项既有 warning/info 不变）；`test/player_interaction_test.dart` 单测逐条通过，全套串行仍仅命中既有预期差异「车机歌词跳转」（`carMode` 下无 Flutter `LyricView`，报 `Bad state: No element`），其余在单测模式下通过（全套并发受本机环境影响偶发 `did not complete`，与改动无关）；`scripts\build-android.bat` exit 0（Gradle 100.7s），随后在清理未使用 import（`dart:ui`）后按最终提交 `d8c09c5` 重新构建 exit 0（Gradle 65.3s），终版 APK **33,007,117 B（31.5MB）**，md5 `99114cb12f1c0180eba2059ba5b4fcfa`，sha256 `fc1f3f4aa5e35d60475b0c89db58ddbb9527a637f9de7db26845877c00c6c038`（此前中间包 `78f6a6a0…` 已被覆盖），versionName `2026.12.01` / versionCode `20291`，正式证书 `76a87e47…c750`；`pubspec.lock` 构建后已还原。
- 状态：已提交并推送，**未发版**；`update.md` `## 未发布` 段已改写为最终方案（覆盖续七十九的过渡方案）。下次发版仍须升到 `2026.12.02+20292`。

---

**2026-12-22 续八十一：歌词非高亮色二次调色——压暗明度、统一冷蓝灰、同步加深遮罩（未发版）**

- 触发：用户反馈车机全屏歌词「非高亮元素明度过高，与高亮状态视觉区分度不足」，要求降低明度或微调色相，更沉稳、层次分明、与主题协调，并给出 Hex/RGB、CSS 对应属性与可读性说明。
- 旧值问题：高亮 `#FFFFFF`（L=1.000）vs 非高亮 `#DCE0E6`（L=0.742）明度差仅 0.258，译文 `#D2D7DF`（L=0.676）更接近；色相 216° 但饱和度仅 17%，视觉上像「白字蒙了一层灰」而非独立层级；且车机当前行未唱与已唱高亮同为纯白，卡拉OK 推进无视觉区分。
- 新调色板（全部不透明实色，色相统一 H≈214° 呼应默认主题蓝 `#1478FF` H215°）：

  | 层级 | 旧值 | 新值 | RGB | L（WCAG 相对亮度） | H/S |
  |---|---|---|---|---|---|
  | 高亮已唱 | `#FFFFFF` | `#FFFFFF` | 255,255,255 | 1.000 | — |
  | 当前行未唱 | `#EDF0F4` | `#E3EAF3` | 227,234,243 | 0.816 | 214°/40% |
  | 非高亮行 | `#DCE0E6` | `#B5C0CE` | 181,192,206 | 0.520 | 214°/20% |
  | 译文 | `#D2D7DF` | `#A8B4C3` | 168,180,195 | 0.449 | 213°/18% |

  明度差：高亮→非高亮 0.258→**0.480**，高亮→译文 0.324→**0.551**；非高亮与译文仍保持 0.071 明度差 + 37sp Bold / 22sp Normal 的字号字重差。
- 配套改动：
  1. `CarLyricView.kt`：新增 `activeBaseColor` 字段/`setStyles` 键 `activeBaseColor`，`activeBasePaint` 改用该色（此前与 `activePaint` 同为纯白），当前行未唱 `#E3EAF3`、已唱高亮 `#FFFFFF`，逐字推进可见；默认常量 `DEFAULT_BASE_COLOR=0xFFB5C0CE`、`DEFAULT_ACTIVE_BASE_COLOR=0xFFE3EAF3`、`DEFAULT_TRANS_COLOR=0xFFA8B4C3`。
  2. `car_player_service.dart` `_styles()`：`baseColor 0xFFB5C0CE / activeBaseColor 0xFFE3EAF3 / activeColor 0xFFFFFFFF / transColor 0xFFA8B4C3`。
  3. `CarPlayerActivity.kt` `setDefaultBackground`：竖向遮罩 `.64/.76/.90`（`0xA3/0xC2/0xE6`）→ **`.70/.80/.92`（`0xB3/0xCC/0xEB`）**，补偿色值压暗损失的对比度。
  4. `player_page.dart`：四档常量同步（手机端共用），`_ArtworkBackground` 黑遮罩 `.64/.76/.90` → `.72/.82/.92`（叠加 6% 黑底后顶部实测 .737）。
- 对比度复核（纯白封面，WCAG）：车机最薄顶边（α.70，bg L0.0742）：白 8.45 / 当前行未唱 6.98 / 非高亮 **4.59** / 译文 3.84（22sp 大字下限 3:1 达标）；行锚点 32% 高度（α.764，bg L0.0452）：11.03 / 9.10 / **5.99** / **5.24**；中段（α.80）：12.63 / 10.43 / 7.15 / 5.58；底部（α.92）：＞14。默认/深色封面背景更暗，全线更高。手机最薄顶边（有效 α.737，bg L0.0635）：非高亮 4.9 / 译文 4.6，中段 ≥6。
- 验证：`flutter analyze` 改动文件 0 error（仅既有 info/warning）；`scripts\build-android.bat` exit 0；APK **33,007,285 B（31.5MB）**，md5 `b61e726f8f4aac7d165109dcde00f8a8`，sha256 `52aaeefede6ac7702f7b5e464985aca742cde12970ff0b3c4955f892b3fa5286`，versionName `2026.12.01` / versionCode `20291`，正式证书 `76a87e47…c750`；`pubspec.lock` 已还原。
- 状态：已提交并推送（`64ea190`），**未发版**；发版仍须升到 `2026.12.02+20292`。

---

**2026-12-22 续八十二：非高亮歌词改为中性灰 `#B7B7B7`（去蓝灰偏色，未发版）**

- 触发：用户一句话指定「非高亮改成 #b7b7b7」，覆盖续八十一的冷蓝灰 `#B5C0CE` 方案。
- 最终调色板（全部不透明实色，中性灰阶无色偏）：

  | 层级 | 续八十一 | 本次终值 | RGB | L | 与纯白明度差 |
  |---|---|---|---|---|---|
  | 高亮已唱 | `#FFFFFF` | `#FFFFFF` | 255,255,255 | 1.000 | — |
  | 当前行未唱 | `#E3EAF3` | `#E4E4E4` | 228,228,228 | 0.776 | 0.224 |
  | 非高亮行 | `#B5C0CE` | **`#B7B7B7`** | 183,183,183 | 0.474 | **0.526** |
  | 译文 | `#A8B4C3` | `#A8A8A8` | 168,168,168 | 0.392 | 0.608 |

  说明：仅“非高亮行”为用户指定值；当前行未唱与译文同步中性化，否则蓝灰译文与中性灰非高亮行色相割裂；译文保持比非高亮低 0.082 明度 + 22sp/常规体次级层次。
- 配套：`CarPlayerActivity.kt` 车机遮罩因 `#B7B7B7` 亮度低于旧值（L0.474 vs 0.520），由 `.70/.80/.92`（`0xB3/0xCC/0xEB`）微调为 **`.72/.82/.92`（`0xB8/0xD1/0xEB`）**；手机端上一轮已是 `.72/.82/.92`（另叠 6% 黑底），无需再动。
- 改动文件：`CarLyricView.kt`（默认色常量）、`CarPlayerActivity.kt`（遮罩）、`car_player_service.dart`（`baseColor 0xFFB7B7B7 / activeBaseColor 0xFFE4E4E4 / activeColor 0xFFFFFFFF / transColor 0xFFA8A8A8`）、`player_page.dart`（四档常量）。
- 对比度复核（纯白封面，WCAG）：车机最薄顶边 α.72：白 9.29 / 未唱 7.31 / 非高亮 **4.63** / 译文 3.91；行锚点 32%（α.784）：11.90 / 9.36 / **5.94** / **5.01**；中段（α.82）：13.58 / 10.68 / 6.77 / 5.71。手机最薄顶边（有效 α.737）：9.89 / 7.78 / **4.93** / 4.16；行锚点（有效 α.797）：12.45 / 9.79 / 6.21 / 5.24。默认/深色封面更高。
- 验证：`flutter analyze` 改动文件 0 error；`scripts\build-android.bat` exit 0；APK **33,007,301 B（31.5MB）**，md5 `9df9c0b7e9d4fcc0370825275f80d904`，sha256 `653ee7b5dab466f9da3588d3a96a715dc3670ae5a10828e4686ff8be818ad58f`，versionName `2026.12.01` / versionCode `20291`，正式证书 `76a87e47…c750`；`pubspec.lock` 已还原。
- 状态：已提交并推送（`887eae4`），**未发版**；发版仍须升到 `2026.12.02+20292`。

---

**2026-12-22 续八十三：非高亮歌词再压暗至 `#858585`（深中性灰，未发版）**

- 触发：用户指定「非高亮改#858585」，在续八十二 `#B7B7B7` 基础上继续压暗。
- 终值（不透明实色，中性灰阶）：

  | 层级 | 续八十二 | 本次终值 | RGB | L | 与纯白明度差 |
  |---|---|---|---|---|---|
  | 高亮已唱 | `#FFFFFF` | `#FFFFFF` | 255,255,255 | 1.000 | — |
  | 当前行未唱 | `#E4E4E4` | `#E4E4E4` | 228,228,228 | 0.776 | 0.224 |
  | 非高亮行 | `#B7B7B7` | **`#858585`** | 133,133,133 | 0.235 | **0.765** |
  | 译文 | `#A8A8A8` | `#787878` | 120,120,120 | 0.171 | 0.829 |

  译文必须低于非高亮行以保持次级关系，故同步由 `#A8A8A8` 压到 `#787878`；当前行未唱保持 `#E4E4E4`（属于高亮行，未改）。
- 配套：`#858585` 相对亮度仅 0.235，旧遮罩 `.72/.82/.92` 下最薄上带对比度只有 2.52:1、行锚点 3.23:1，不够稳。车机与手机遮罩同步加深为 **`.78/.86/.94`**（车机 `0xC7/0xDB/0xF0`；手机渐变同段值并仍叠 6% 黑底）。封面会被压得更暗，这是保住可读性的必要代价。
- 改动文件：`CarLyricView.kt`（默认常量）、`CarPlayerActivity.kt`（遮罩）、`car_player_service.dart`（`baseColor 0xFF858585 / activeBaseColor 0xFFE4E4E4 / activeColor 0xFFFFFFFF / transColor 0xFF787878`）、`player_page.dart`（四档常量 + 手机渐变）。
- 对比度复核（纯白封面，WCAG）：

  | 场景 | 高亮白 | 当前行未唱 | 非高亮 `#858585` | 译文 `#787878` |
  |---|---|---|---|---|
  | 车机最薄顶边（α.78） | 11.73 | 9.22 | 3.18 | 2.66 |
  | 车机行锚点 32%（α.831） | 14.16 | 11.14 | 3.84 | 3.21 |
  | 车机中段（α.86） | 15.52 | 12.21 | 4.21 | 3.52 |
  | 手机最薄顶边（有效 .793） | 12.27 | 9.65 | 3.32 | 2.78 |
  | 手机行锚点（有效 .841） | 14.74 | 11.60 | 4.00 | 3.34 |
  | 手机中段（有效 .868） | 15.91 | 12.51 | 4.31 | 3.60 |

  结论：非高亮行 37sp 粗体大字（WCAG 大字下限 3:1）在所有位置达标（最差 3.18:1）；但低于普通正文 4.5:1，译文作为辅助信息 2.66~3.60:1（顶边低于 3:1）。默认/深色封面下背景更暗，数值更高。若实机觉得偏暗，可在 `#858585` 与 `#B7B7B7` 之间回取（如 `#9A9A9A`，需同步调回遮罩）。
- 验证：`flutter analyze` 改动文件 0 error（仅既有 warning/info）；`scripts\build-android.bat` exit 0；APK **33,007,401 B（31.5MB）**，md5 `6d2102b51082953cf1eaf2f36212d39c`，sha256 `3c465a915ce5b545c6715f62394d3277f95ae47bae7b9070f75b02b53d8037f5`，versionName `2026.12.01` / versionCode `20291`，正式证书 `76a87e47…c750`；`pubspec.lock` 已还原。
- 状态：已提交并推送（`d0196ca`），**未发版**；发版仍须升到 `2026.12.02+20292`。

**2026-12-22 续八十四：歌词对比度数值恢复上游原版（未发版）**

- 触发：用户要求「歌词的对比度恢复上游原版的数值」，撤销续七十九～八十三对歌词色值/透明度/遮罩的调整，回到合并基准 `30b29b1`（上游 5.0.0 原版数值）；只恢复**对比度相关数值**，保留此前的清晰化结构改动（无模糊、无文字阴影、无换行缩放淡入淡出、无上下渐隐/整屏 ShaderMask、真实粗体 + 整像素字号/基线）。
- 恢复后的数值（逐项对齐 `30b29b1`）：

  | 场景 | 数值 |
  |---|---|
  | 手机全屏竖屏歌词 | 非高亮 `Colors.white.withValues(alpha: .42)` / 当前行未唱 `.55` / 译文 `.40` / 翻译高亮 `.95` / 高亮底色与已唱 `Colors.white` |
  | 手机横屏面板 | 非高亮 `.36` / 未唱 `.55` / 译文 `.48`（删除新增的 `translationActiveColor`，回到 `default1` 默认纯白）；字重回 w600 / w500 |
  | 海报歌词预览 | 当前行 `.96` / 下一行 `.52` / 空态 `.78`（w800） |
  | `_LyricText` 逐字画笔 | 未唱白 `.34` / 已唱纯白 |
  | 手机全屏背景遮罩 | `.24 / .46 / 0xCC07080A`（另叠 6% 黑底） |
  | 车机样式下发 | `baseColor 0x57FFFFFF`（白 34%）、`activeColor 0xFFFFFFFF`、`transColor 0x3DFFFFFF`（白 24%）；不再下发 `activeBaseColor` |
  | 车机原生 `CarLyricView` | 解除 `or 0xFF000000` 强制不透明，颜色含 alpha 透传；默认常量恢复 `0x57FFFFFF / 0xFFFFFFFF / 0x3DFFFFFF` |
  | 车机背景遮罩 | 恢复 `0x67000000 / 0x9D000000 / 0xD7000000`（上段 .40 / 中段 .62 / 下段 .84） |
  | 空态文字 | 横屏 `white .62`、全屏 `Colors.white`（w800）、预览 `white .78`（w800） |

- 已删除 `player_page.dart` 顶部自定义调色板常量（`_lyricWhite / _lyricActiveBase / _lyricInactive / _lyricTranslation`），各场景恢复上游内联写法。
- 改动文件：`lib/ui/pages/player_page.dart`、`lib/services/car_player_service.dart`、`android/.../CarLyricView.kt`、`android/.../CarPlayerActivity.kt`、`update.md`、`HANDOVER.md`。
- 注：恢复为上游半透明数值后，极端纯白封面下歌词对比度回落（与上游原版一致）；结构上仍保留清晰化改造（无模糊/阴影/渐隐/缩放过渡）。如后续要再提高对比度可从遮罩或 alpha 单点调整。
- 验证：`flutter analyze` 改动文件 0 error（仅既有 info/warning）；`scripts\build-android.bat` exit 0（Gradle 约 65s）；APK **33,007,001 B（31.5MB）**，md5 `ecb1e5de145cd80faf5d3e05a86b0506`，sha256 `392c8f5f5a7eb2c6981db44c968a22d73bf5c7f0d4fb0ca952ac7a3a7279731b`，versionName `2026.12.01` / versionCode `20291`，正式证书 `76a87e47…c750`；`pubspec.lock` 已还原。
- 状态：已提交并推送（`39676f0`），**未发版**；发版仍须升到 `2026.12.02+20292`。

**2026-12-22 续八十五：车机全屏歌词配色对齐手机全屏参数（未发版）**

- 触发：用户要求「车机全屏界面也按照手机的歌词配色参数」。
- 手机全屏竖屏基准（`player_page.dart` `_LyricViewport`）：非高亮 `white .42`、当前行未唱 `white .55`、高亮已唱 `white`（1.0）、译文 `white .40`；车机按此对齐：

  | 层级 | 车机旧值（续八十四，上游基准） | 本次对齐值 |
  |---|---|---|
  | 非高亮行 `baseColor` | `0x57FFFFFF`（白 34%） | **`0x6BFFFFFF`**（白 42%） |
  | 当前行未唱 `activeBaseColor` | 未下发（同 activeColor 纯白） | **`0x8CFFFFFF`**（白 55%） |
  | 高亮已唱 `activeColor` | `0xFFFFFFFF` | `0xFFFFFFFF`（不变） |
  | 译文 `transColor` | `0x3DFFFFFF`（白 24%） | **`0x66FFFFFF`**（白 40%） |

- 改动：`lib/services/car_player_service.dart` `_styles()` 恢复下发 `activeBaseColor` 并改为上述值；`CarLyricView.kt` 默认常量同步为 `0x6BFFFFFF / 0x8CFFFFFF / 0x66FFFFFF`。背景遮罩保持续八十四恢复的上游三段值（`0x67/0x9D/0xD7`）。
- 验证：`flutter analyze` 改动文件 0 error（仅既有 info/warning）；`scripts\build-android.bat` exit 0（约 105s）；APK **33,007,033 B（31.5MB）**，md5 `6ce503a34bf8882f837871afc7a029a1`，sha256 `6c624b056fe031c7c83787a3a96b1ce86417d09e756706b445ffd49a86971e2a`，versionName `2026.12.01` / versionCode `20291`，正式证书 `76a87e47…c750`；`pubspec.lock` 已还原。
- 状态：已提交并推送（`ee9d17f`），**未发版**；发版仍须升到 `2026.12.02+20292`。

**2026-12-22 续八十六：车机磁带标签纸整张只显示专辑封面（未发版）**

- 触发：用户要求「车机全屏的磁带标签纸，整张都显示专辑图片，不需要多余的内容」。
- 改动内容：
  1. **底图素材**：5 档 `android/app/src/main/res/drawable-nodpi/cassette6_body*.png`（主档 1920×1244 及 `_t1.._t4`）把标签纸圆角矩形区 `(132,180)-(1800,880) r12`（2x 基准坐标）内、窗口胶囊区 `(376,386)-(1534,764) r189` 之外的全部像素清为全透明——原有的 B / HD / POSITION NORMAL / 90 / Normal Bias 120μs EQ / A|60 等印刷文字、红黑条与杂项一并移除；随后再清掉胶囊内残留的 A60 红色像素（约 5000px），外壳 / 螺丝 / 红条 / 黑条 / 边框 / 窗口区 100% 保留。
  2. **绘制逻辑**（`CarCassetteView.kt`）：删除米白提亮遮罩 `pWash`（`0x50FFF8EF`）及按封面亮度自适应的 `artLuma / averageLuma / washAlpha / WASH_MAX_ALPHA / WASH_LUMA_FULL`；`setAlbumArt` 只存位图并刷新；专辑封面继续 clip 到 `labelPath` 等比裁切铺满整张标签纸，之下无任何文字叠层或遮罩。
- 注释同步：类头说明改为「标签纸全部印刷内容已挖空，整张纸面即专辑封面」。
- 验证：离线合成预览（t3 底图叠橙色模拟封面）确认标签纸区域全部透出封面、无残留文字/红条；`scripts\build-android.bat` exit 0（约 78s）；APK **32,223,345 B（30.7MB）**，md5 `c9f3e683f4fe8c262e4f8f94d7082159`，sha256 `da6bf22871e9b6a79225a3c76f726a466044ad0661d3baafadd9f09db40385f2`，versionName `2026.12.01` / versionCode `20291`，正式证书 `76a87e47…c750`；`pubspec.lock` 已还原。
- 状态：已提交并推送（`512ee69`），**未发版**；发版仍须升到 `2026.12.02+20292`。


**2026-12-22 续八十七：回退续八十六磁带标签纸改动（未发版）**

- 触发：用户反馈「磁带效果不理想，回退」。
- 做法：`CarCassetteView.kt` 与 5 张 `cassette6_body*.png`（主档 + `_t1.._t4`）整文件还原到 `512ee69^`（续八十六前）版本——米白提亮遮罩 `pWash`、`artLuma / averageLuma / washAlpha / WASH_*` 及底图标签纸区原有印刷文字 / 红黑条全部恢复；`update.md` `## 未发布` 段删除磁带标签纸条目。
- 保留：其余歌词相关改动（续八十七不回退续七十九～八十五）。
- 验证与产物：`CarCassetteView.kt` 及 5 张底图与 `512ee69^` 逐字节一致；重新构建 `scriptsuild-android.bat` exit 0（Gradle 16.3s），APK **33,007,033 B（31.5MB）**、md5 `6ce503a34bf8882f837871afc7a029a1`、sha256 `6c624b056fe031c7c83787a3a96b1ce86417d09e756706b445ffd49a86971e2a`——与续八十五（磁带改动前）的包**逐字节相同**，证明回退彻底；versionName `2026.12.01` / versionCode `20291`，正式证书 `76a87e47…c750`；`pubspec.lock` 已还原。
- 状态：已提交并推送（`5a3b25a`），**未发版**；发版仍须升到 `2026.12.02+20292`。

**2026-12-29 续八十八：合并上游 4.1.0（00d408b，未发版）**

- 触发：用户要求「检查上游是否有更新，拉取」。
- 规模：上游 `upstream/master` 自 `f806c16` 新增 60 个提交（`00d408b publish：4.1.0`），差异 438 个文件 / +55,090 −24,811；合并提交 `61fac7b` 变更 256 个文件。
- 上游主要新功能：搜索「歌手 / 歌单」类型、首页场景音乐 / 热门歌手 / 歌单广场、全部歌手页、歌单与专辑评论入口、歌曲详情成绩单 / 相似歌曲、播放页「更多」菜单重做、外观设置（切歌封面过渡 / 播放器背景模糊）、设置页分区卡片改版、`AppUpdateService`；播放引擎拆分为 `PlaybackQueue` / `QueueStep` 排序器、下一首预缓冲代理 `NextTrackPrebufferClaim`、Android 顺播复用预缓冲、`_decideQuality` 自适应降档、`PlayOrigin` / `PlaybackGuard`、`PlaybackTrackState`；Android 通知栏收起 / 展开布局（流体云与锁屏媒控）。
- 冲突解决要点：
  1. `player_controller.dart` 19 处冲突：采用上游预缓冲 `_prebuffer.claim` / `_resolvePlayUrl(plannedQuality:)` / `_beginSourceChange` / `PlayOrigin` 链路；保留 fork AGC 响度均衡全链路（`volumeNormalizationEnabled` 门控 `_warmLoudnessMetadata` / `_settlePreviousTrackRms`）、自动恢复（`_scheduleRecovery` / `_recoverReload` / `_updateStallWatchdog`）、`playCurrentSongNext()` 改用上游 `pending` 机制。
  2. `player_page.dart`：恢复 `_syncDismissStateFromTransition`、`CommentPage(subject: CommentSubject.song(s))`、重排海报区括号；车机分支加 `final isCarLayout = landscape && ThemeController.instance.carModeEnabled && CarPlayerService.isSupported;`。
  3. `car_player_service.dart`：加 `import 'dart:io';` 与 `static bool get isSupported => !kIsWeb && Platform.isAndroid;`，桌面 / 测试环境回退 Flutter 横屏车机布局。
  4. `theme_controller.dart` / `app_config.dart` / `settings_page.dart`：以上游 4.1.0 为基座重建后移植 fork 定制（`autoFullscreenOnStart`、背景预缓存、`libraryTtl` / `validateCustomBaseUrl`、音量均衡「增益策略 / 目标响度 / `_AgcLiveTile` / 固定增益」、桌面歌词 macOS/Android 分支、`const AboutPage()`），消除合并拼接造成的大面积错位；`appearance_settings_page.dart` 车机模式区补回「启动即进全屏播放」。
  5. 依赖与资源：`pubspec.yaml` 补回 `connectivity_plus: ^7.3.1`，移除无引用的 `liquid_glass_easy` 及 `lib/assets/logo.png` 声明；`lib/assets/logo_app.png` 重编码为 256×256（50,430 B，满足 `performance_hotpath_test` 预算）；`test/playlist_album_comments_test.dart` 的 `albumSongs` 补 `fetchAll` 参数。
- 合并回归修复：
  - `next_track_prebuffer_test` 用例 5（连续三次 `next()` 期望末曲 `H_D` 实得 `H_B`）：根因为 `_playStep` 中 `await _settlePreviousTrackRms()` 在 `_order.select(step)` 之前让出执行权，导致并发 `next()` 读到同一 `selected`。改为 `unawaited(_settlePreviousTrackRms())`，并在其首个 `await` 前捕获上一曲上下文（`known / source / durationSec`）。
  - 构建失败 `PlaybackShadeNotification.kt`：`Unresolved reference ic_launcher_monochrome / setContentIntent` — 上游新文件引用的单色图标在 fork `1c1c360` 更名时被删；从 `upstream/master` 经 `git lfs smudge` 取回真实 PNG（1359 B）入库，修复提交 `20d6648`。
- 验证：`flutter analyze` 0 error（11 条既有 info/warning）；测试 1008 通过 / 11 skip；Windows 下 `flutter_tester` 运行约 4 个用例后稳定崩溃（上游原版 worktree 同样表现），将崩溃文件拆批 + 单用例复跑全部通过：`download_page_test` / `player_queue_locate_test` / `artist_albums_page_test` / `search_types_test` / `playlist_playback_order_test` / `pinyin_sort_test` / `font_theme_test` 7 个文件单独全过，`player_interaction_test` 全部用例（53 个分批 3 个一组 + 11 个单跑）均通过。
- 产物：`scripts\build-android.bat` exit 0（Gradle 约 136s）；APK **55,661,991 B（53.1MB）**，md5 `0e58aee9cd30ccd9680d55dda7cf65c2`，sha256 `7921ded6f7286e996c68585961fc3a35d5fe9ebab58a9ee423e33ca12236f7e2`，versionName `2026.12.01` / versionCode `20291`，正式证书 `76a87e47…c750`。
- 状态：合并提交 `61fac7b`、图标修复 `20d6648` 已推送 `origin/master`；文档补充（`update.md` / `HANDOVER.md`）随后提交，**未发版**；下次发版须升到 `2026.12.02+20292`。

**2026-12-30 续八十九：移除 decide 热路径 + GPU 卸载/减负优化（未发版）**

- 触发：用户要求「移除 decide 模块的热路径调用，仅保留并打印实际可运行的功能片段」并「评估计算负载，尽可能把运算从 CPU 卸载到 GPU，显著降低 CPU 负载」。
- 改动：
  1. `lib/services/playback_guard.dart`：`decide()` 改为纯判定，去掉内部无条件 `debugPrint`（原每秒 4~5 条 `[gate] decide(...) -> allow` 的根源）。
  2. `lib/controllers/player_controller.dart`：`_maybeCompleteFromPosition` 重排短路顺序——先做廉价判断（seeking/scrubbing/duration/completed），仅进入曲尾 750ms 收口窗口且 `_completionFallbackTimer` 未激活时才评估 `_canHandleCompletion`（含 decide），决策日志移到实际执行分支：起播被拦、曲尾兜底挂起（含 delay）、曲终顺播 / 单曲循环 / 睡眠定时、外部唤起被忽略。`_allowExternal` 改为显式判定并记录被拦动作。
  3. `lib/services/music_audio_handler.dart`：被拦日志补充「不执行起播」动作说明。
  4. `android/.../CarCassetteView.kt`：删除每帧 6 次 `RadialGradient(...).createShader(...)`（投影×2、卷缘内阴影×2、外坡×2），改为伴生对象懒加载的 3 张 256×256 渐变精灵位图，`drawBitmap` 缩放采样（GPU 纹理取样），移除 `pShadow/pEdgeInner/pEdgeOuter` 三个 Paint。
  5. `android/.../CarLyricView.kt`：`highlightX` 的整行+逐字 `activePaint.measureText` 改为 `widthCacheDirty` 触发的惰性预度量缓存（`activeLineWidths` / `activeWordWidths`），`setStyles` / `setLyrics` 置脏。
  6. `lib/ui/pages/rhythm_game/rhythm_game_page.dart`：`_RhythmGamePainter` 增加静态 `_normalBarColors`（24 项）、`_feverHueTable`（360 项）、`_holdBeamShader`（单位矩形），消除每帧 24 次 Color.lerp/HSVColor 构造与 Hold 光束每帧 LinearGradient.createShader。
  7. `lib/ui/pages/rhythm_game/rhythm_beat_engine.dart`：`generateAudioSpectrum` 返回 `_LazyAudioSpectrum extends ListBase<Float32List>`（按帧惰性计算 + 鼓点帧二分索引），替代进入页面时主线程预算整曲 12000 帧×24 频段；已用临时测试逐帧对比旧算法完全等价（6000 帧误差 0）；临时测试文件已删。
- 验证：`flutter analyze` 11 条既有 info/warning、0 error；回归测试 `playback_guard_test`(31) / `rhythm_hold_test`(3) / `audio_interruption_test`(77) / `next_track_prebuffer_test`(26) / `completion_double_switch_test`(3) / `playback_session_test`(5) 全绿。
- 产物：`scripts\build-android.bat` exit 0（Gradle 约 145s）；APK 55,661,979 B（53.1MB），md5 `1fb57ae1597490c86bafe695d128a5d6`，versionName `2026.12.01` / versionCode `20291`，正式证书 `76a87e47…c750`。
- 模拟器验证（MuMu 实例 0）：安装覆盖后冷启动自动续播《过火》正常；`logcat` 中 `decide(` 计数 0（修复前约 4~5 条/秒；12s 启动 + 40s 车机全屏播放均为 0），`[gate]` 仅剩功能性日志；车机全屏（`CarPlayerActivity`）磁带/封面/卷盘/齿轮/歌词高亮显示正常，无 FATAL/E/flutter；截图 `p1.png` / `p2.png`。
- 状态：待提交推送 `origin/master`，**未发版**（发版须升 `2026.12.02+20292`）。

---

**2026-12-30 续九十（发版）：新建 v2026.12.02+20292，收口上游 4.1.0 合并、歌词清晰化与资源占用优化**

- 触发：用户「发版」。策略：新建 `v2026.12.02+20292`，保留线上 `v2026.12.01` / `v2026.11.29` 旧 Release。
- 版本号：`pubspec.yaml` `2026.12.01+20291` → `2026.12.02+20292`，`app_config.dart` 同步；`update.md`「## 未发布」→「## v2026.12.02」（合并上游 4.1.0、全屏歌词清晰化、decide 热路径移除与 CPU→GPU 减负三段内容），发版提交 `1b848cf`（仅 3 文件 +4/-4：版本号 + 日志标题）。
- 流程（§6 本地构建 + 手动发布）：先 push `origin/master`（`d73ef67..1b848cf`）→ `scripts\build-android.bat` exit 0（Gradle 82.0s）→ `git checkout -- pubspec.lock` → Git Data API 建 annotated tag object `62acf37` → `POST /git/refs` 建 `refs/tags/v2026.12.02` → `POST /releases`（id `502685102`，名称 `v2026.12.02+20292 · 合并上游 4.1.0、歌词清晰化与资源占用优化`，正文 2921 字符取自 update.md `## v2026.12.02` 段 + versionCode/versionName/签名行，`make_latest=true`）→ 上传资产 `jiujiu-music-v2026.12.02-20292.apk`（55,663,243 B，state=uploaded）。
- 凭据踩坑：`~/.git-credentials.bak` 的 `ghp_` token 已失效（401 Bad credentials），`~/.git-credentials` 的 `gho_` token 有效；发布脚本已改为候选 token 逐个校验后使用。
- APK 实证：55,663,243 B（53.1MB）/ md5 `e8f4eb454229caf63956e350dd583aa9` / sha256 `18b56d957811ea5454a6acb3a57c57e756e0486530371866ddf8d2173fad79d1`；`aapt2 dump badging` = versionCode **20292** / versionName **2026.12.02** / label 九九音乐；`apksigner verify --print-certs` 正式证书 `76a87e47…c750`（与历史一致）。
- 线上验证：`GET /releases/latest` = `v2026.12.02` ✅；`/releases?per_page=3` 依次 `v2026.12.02` / `v2026.12.01` / `v2026.11.29`（旧版保留）；`/git/ref/tags/v2026.12.02` 为 annotated object（type=tag）指向 commit `1b848cf`。
- 装包验证（MuMu 实例 0）：覆盖安装后 `dumpsys package` versionCode 20292 / versionName 2026.12.02；冷启动自动续播《求佛》`start-attempt=1 stable`，`decide(` 日志计数 0，无 FATAL / AndroidRuntime / E/flutter；截图 `p3.png`。
- 状态：**已发版**（本地 `1b848cf` = origin/master = 远端 tag `v2026.12.02` = latest Release）。`pubspec.lock` 构建后已还原；工作区仅余未跟踪调试截图与构建日志。
- 注：本条 v2026.12.02+20292 因 versionName 未按发布日期命名，已于续九十一更正为 **v2026.12.30+20292**；v2026.12.02 的 Release 与 tag 已删除。

---

**2026-12-30 续九十一（版本日期更正 + 线上清理旧版）：v2026.12.30+20292 为唯一在架版本**

- 触发：用户指出「版本是以发布日期更新的，所以应该是 v2026.12.30；清理线上其他旧版」。
- 变更：`pubspec.yaml` / `app_config.dart` versionName 由 2026.12.02 → **2026.12.30**（versionCode 仍 20292）；`update.md` 段标题 `## v2026.12.02` → `## v2026.12.30`；提交 `289d291` 已推 origin/master。
- 重建与发布：`scripts\build-android.bat` exit 0（Gradle 约 129s）；APK 55,663,219 B（53.1MB），md5 `43d28817001c69851ee5cd0e60738b2d`，sha256 `1d8838f01b8e9f703f5919c4860bcfa786a591dfaeac455b313fbbc51c048b52`；aapt2 = versionCode 20292 / versionName 2026.12.30；正式证书 `76a87e47…c750`。
- 线上发布：annotated tag object `c6315df` → tag `v2026.12.30` → Release id `502699983`，名称 `v2026.12.30+20292 · 合并上游 4.1.0、歌词清晰化与资源占用优化`，正文 2921 字符取自 update.md 该段，资产 `jiujiu-music-v2026.12.30-20292.apk`（55,663,219 B，state=uploaded）。
- 清理旧版（在新 Release 资产校验通过后执行）：删除 Release 与 tag 共 5 个 —— `v2026.12.02`(502685102)、`v2026.12.01`(464527902)、`v2026.11.29`(462095669)、`v2026.11.23`(455047902)、`v2026.11.22`(454421392)，DELETE 均 204。
- 最终线上状态：`/releases` 仅 1 个 `v2026.12.30`（资产 uploaded，55,663,219 B）；`/tags` 仅 `['v2026.12.30']`；`/releases/latest` = `v2026.12.30` ✅。
- 模拟器验证（MuMu 实例 0）：覆盖安装后 `dumpsys package` = versionCode 20292 / versionName 2026.12.30；冷启动自动续播 `start-attempt=1 stable`，`decide(` 计数 0，无 FATAL / AndroidRuntime / E/flutter；截图 `p4.png`。
- 状态：**已发版**（本地 `289d291` = origin/master = 远端 tag `v2026.12.30` = latest Release；线上只保留本版）。`pubspec.lock` 构建后已还原。
