import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../controllers/auth_controller.dart';
import '../controllers/player_controller.dart';
import '../controllers/theme_controller.dart';
import '../models/music_models.dart';

/// 全原生车机播放器的 Dart 侧控制器。
///
/// 通过 [CarPlayerBridge] 对应的两条 MethodChannel 与原生 `CarPlayerActivity` 通信：
///  - `ka.car_player/native`：Dart→原生（open/sync/meta/lyrics/close）
///  - `ka.car_player/flutter`：原生→Dart（playPause/seek/next/prev/closed/requestSync）
///
/// 进入车机全屏时调 [open] 拉起原生 Activity；此后 FlutterActivity 被覆盖、引擎停帧，
/// 全屏交由原生 HWUI 渲染。播放动作仍回传到现有 [PlayerController]（音频链路不变）。
class CarPlayerService {
  CarPlayerService._();
  static final CarPlayerService instance = CarPlayerService._();

  static const MethodChannel _toNative = MethodChannel('ka.car_player/native');
  static const MethodChannel _fromNative = MethodChannel('ka.car_player/flutter');

  PlayerController? _player;
  AuthController? _auth;
  Timer? _syncTimer;
  bool _active = false;
  bool _handlerBound = false;
  String _lastSongKey = '';
  String _lastMetaSig = '';
  Map<String, Object?>? _theme;
  void Function()? _onClosed;
  /// 原生「更多」面板请求打开 Flutter 页面（详细信息/评论/添加到歌单/歌词设置）。
  /// 由 player_page 注册：负责临时收起原生页、push 页面、返回后重新拉起全屏。
  Future<void> Function(String page, String songHash)? _onOpenPage;

  /// 原生车机全屏只在 Android 真机/车机上可用；其它平台（桌面、Widget 测试）
  /// 不具备 CarPlayerActivity，应回退到 Flutter 车机横屏布局。
  static bool get isSupported => !kIsWeb && Platform.isAndroid;

  bool get isActive => _active;

  void onClosed(void Function() cb) => _onClosed = cb;
  void onOpenPage(Future<void> Function(String, String) cb) => _onOpenPage = cb;

  Future<void> open(PlayerController player, AuthController auth,
      {Map<String, Object?>? theme}) async {
    if (_active) return;
    _player = player;
    _auth = auth;
    _theme = theme;
    if (!_handlerBound) {
      _fromNative.setMethodCallHandler(_onNativeCall);
      _handlerBound = true;
    }
    _active = true;
    _lastSongKey = _songKey(player);
    _lastMetaSig = _metaSig(player);
    player.addListener(_onPlayerChanged);
    // 液态玻璃开关在 ThemeController 上，不走 PlayerController 的 listener；
    // 单独监听以便在车机全屏仍活跃时也能即时把 meta 推给原生页。
    ThemeController.instance.addListener(_onThemeChanged);
    try {
      await _toNative.invokeMethod<void>('open', _payload(player));
      _syncTimer?.cancel();
      _syncTimer = Timer.periodic(const Duration(seconds: 1), (_) => _pushSync());
    } on MissingPluginException {
      close();
    }
  }

  void close() {
    if (!_active) return;
    _active = false;
    _syncTimer?.cancel();
    _syncTimer = null;
    _player?.removeListener(_onPlayerChanged);
    ThemeController.instance.removeListener(_onThemeChanged);
    _player = null;
    _auth = null;
  }

  /// 关闭原生页（用户从 Flutter 侧返回时）。
  Future<void> dismissNative() async {
    try {
      await _toNative.invokeMethod<void>('close');
    } catch (_) {}
  }

  String _songKey(PlayerController p) {
    final s = p.currentSong;
    return s == null ? '' : '${s.hash}|${s.id}|${p.lyrics.length}';
  }

  /// "更多"面板相关状态签名：任一变化即需把 meta 重推给原生以刷新勾选/副标题。
  String _metaSig(PlayerController p) => [
        p.isSleepTimerActive,
        p.isSleepFinishCurrentSong,
        p.sleepTimerRemaining?.inSeconds,
        p.audioEffectsLabel,
        p.audioQuality.index,
        p.playbackSpeed,
        p.desktopLyricsEnabled,
        ThemeController.instance.liquidGlassEnabled,
        p.climax?.startTime.inMilliseconds,
      ].join('|');

  Map<String, dynamic> _payload(PlayerController p) => {
        'meta': _metaMap(p),
        'styles': _styles(),
        'theme': _theme ?? const <String, Object?>{},
        'lyrics': {'lines': _encodeLyrics(p.lyrics)},
        'transport': _transportMap(p),
      };

  Map<String, dynamic> _metaMap(PlayerController p) {
    final s = p.currentSong;
    final liked = (_auth != null && s != null) ? _auth!.isLiked(s) : false;
    final isKugou = s?.source == SongSource.kugou;
    final climax = p.climax;
    return {
      'title': s?.title ?? '',
      'artist': s?.artist ?? '',
      'album': s?.albumName ?? '',
      'coverUrl': s?.coverUrl,
      'playMode': p.playbackMode.index,
      'playModeLabel': p.playbackModeLabel,
      'isLiked': liked,
      'canLike': isKugou,
      'isKugou': isKugou,
      'songHash': s?.hash ?? '',
      // 车机界面缩放档位：原生全屏页据此全局放大 dp/sp（此前该档位只影响
      // Flutter 分栏页，原生接管的全屏不生效，高分屏下内容偏小）
      'uiScale': ThemeController.instance.carModeScale,
      // 上游车机播放页菜单的能力开关，供原生「更多」面板决定是否显示磁贴
      'canComment': s != null && _supportsComments(s),
      'canAddToPlaylist': isKugou,
      'queue': _queueList(p),
      // ---- "更多"面板：当前选择快照，供原生渲染勾选/副标题 ----
      'audioQualityIndex': p.audioQuality.index,
      'audioQualityLabel': p.audioQuality.label,
      // 磁带机下方曲目铭牌的规格徽章（128K / 320K / FLAC）
      'audioQualityBadge': p.audioQuality.badge,
      'playbackSpeed': p.playbackSpeed,
      'playbackSpeedLabel': p.playbackSpeedLabel,
      'audioEffectLabel': p.audioEffectsLabel,
      'effectsSupported': p.isAudioEffectsSupported,
      'effectNames': [for (final e in PlayerController.equalizerPresets) e.name],
      'desktopLyricsSupported': p.isDesktopLyricsSupported,
      'desktopLyricsEnabled': p.desktopLyricsEnabled,
      // 外观开关：车机全屏是独立的原生 Activity，必须显式下发，
      // 否则设置只在 Flutter 侧生效，原生页无变化（歌词模糊特效已整体移除）
      'liquidGlassEnabled': ThemeController.instance.liquidGlassEnabled,
      'sleepActive': p.isSleepTimerActive,
      'sleepFinishCurrent': p.isSleepFinishCurrentSong,
      'sleepRemainingMs': p.sleepTimerRemaining?.inMilliseconds,
      'climaxStartMs':
          (climax != null && climax.isValid) ? climax.startTime.inMilliseconds : null,
    };
  }

  /// 与 comment_page.dart 的 supportsComments 保持一致（service 层不依赖 UI）。
  bool _supportsComments(Song s) => switch (s.source) {
        SongSource.kugou => s.hash.isNotEmpty,
        SongSource.netease => (s.albumAudioId ?? s.id).isNotEmpty,
        SongSource.local => false,
      };

  /// 播放队列快照，供原生全屏的"歌单/队列"面板展示。
  List<Map<String, dynamic>> _queueList(PlayerController p) {
    final cur = p.currentSong;
    final auth = _auth;
    return [
      for (var i = 0; i < p.queue.length; i++)
        {
          'index': i,
          'title': p.queue[i].title,
          'artist': p.queue[i].artist,
          'coverUrl': p.queue[i].coverUrl,
          'active': cur != null && p.queue[i].hash == cur.hash,
          // 收藏态：与 Flutter 侧 FavoriteIconButton 完全同源，供原生队列行渲染心形。
          'liked': auth != null && auth.isLiked(p.queue[i]),
          // 目前仅酷狗音源支持收藏，非酷狗的行不显示收藏按钮（对齐 FavoriteAction.canToggle）。
          'canLike': p.queue[i].source == SongSource.kugou,
        },
    ];
  }

  Map<String, dynamic> _transportMap(PlayerController p) {
    final s = p.currentSong;
    return {
      'positionMs': p.smoothPosition.inMilliseconds,
      'durationMs': p.duration.inMilliseconds,
      'isPlaying': p.isPlaying,
      'isBuffering': p.isBuffering,
      'isPreparing': p.isPreparing,
      'isCompleted': p.isCompleted,
      'playMode': p.playbackMode.index,
      'isLiked': (_auth != null && s != null) ? _auth!.isLiked(s) : false,
    };
  }

  /// 车机原生歌词样式（配色对齐手机全屏竖屏歌词）：
  /// 非高亮行 白 42%（`0x6BFFFFFF`）、当前行未唱 白 55%（`0x8CFFFFFF`）、
  /// 高亮已唱 纯白（`0xFFFFFFFF`）、译文 白 40%（`0x66FFFFFF`）。
  /// 与 player_page.dart 全屏歌词 `alpha: .42 / .55 / .40` + `Colors.white` 一致，
  /// 颜色按原值（含 alpha）透传给原生 `CarLyricView`。
  Map<String, dynamic> _styles() => {
        'activeSizeSp': 52.0,
        'inactiveSizeSp': 37.0,
        'translationSizeSp': 22.0,
        'lineGapDp': 21.0,
        'paddingHorizontalDp': 24.0,
        'paddingVerticalDp': 40.0,
        'baseColor': 0x6BFFFFFF,
        'activeBaseColor': 0x8CFFFFFF,
        'activeColor': 0xFFFFFFFF,
        'transColor': 0x66FFFFFF,
        'showTranslation': true,
      };

  List<Map<String, dynamic>> _encodeLyrics(List<LyricLine> lyrics) {
    return [
      for (var i = 0; i < lyrics.length; i++)
        {
          'text': lyrics[i].text,
          'translation': lyrics[i].translation,
          'startMs': lyrics[i].time.inMilliseconds,
          'endMs': i + 1 < lyrics.length
              ? lyrics[i + 1].time.inMilliseconds
              : lyrics[i].time.inMilliseconds + 5000,
          'words': [
            for (final w in lyrics[i].words)
              {
                'text': w.text,
                'startMs': w.time.inMilliseconds,
                'endMs': (w.time + w.duration).inMilliseconds,
              },
          ],
        },
    ];
  }

  void _onPlayerChanged() {
    if (!_active) return;
    final p = _player;
    if (p == null) return;
    final key = _songKey(p);
    final sig = _metaSig(p);
    if (key != _lastSongKey) {
      _lastSongKey = key;
      _lastMetaSig = sig;
      _toNative.invokeMethod<void>('meta', _metaMap(p));
      _toNative.invokeMethod<void>('lyrics', {'lines': _encodeLyrics(p.lyrics)});
    } else if (sig != _lastMetaSig) {
      _lastMetaSig = sig;
      _toNative.invokeMethod<void>('meta', _metaMap(p));
    }
    _pushSync();
  }

  void _pushSync() {
    final p = _player;
    if (p == null) return;
    _toNative.invokeMethod<void>('sync', _transportMap(p));
  }

  void _pushMeta() {
    final p = _player;
    if (p == null) return;
    _toNative.invokeMethod<void>('meta', _metaMap(p));
  }

  void _onThemeChanged() {
    if (_active) _pushMeta();
  }

  Future<void> _onNativeCall(MethodCall call) async {
    final p = _player;
    switch (call.method) {
      case 'playPause':
        await p?.togglePlay();
        _pushSync();
        break;
      case 'seek':
        final args = call.arguments as Map?;
        final ms = (args?['ms'] as num?)?.toInt() ?? 0;
        await p?.seek(Duration(milliseconds: ms));
        _pushSync();
        break;
      case 'next':
        await p?.next();
        break;
      case 'prev':
        await p?.previous();
        break;
      case 'playMode':
        await p?.cyclePlaybackMode();
        _pushMeta();
        _pushSync();
        break;
      case 'like':
        final song = p?.currentSong;
        final auth = _auth;
        if (song != null && auth != null) {
          await auth.toggleLike(song);
          _pushSync();
        }
        break;
      case 'playQueueIndex':
        final args = call.arguments as Map?;
        final idx = (args?['index'] as num?)?.toInt() ?? -1;
        if (p != null && idx >= 0 && idx < p.queue.length) {
          await p.playSong(p.queue[idx], queue: p.queue);
        }
        break;
      case 'likeQueueIndex':
        // 原生队列行的心形按钮：与 Flutter 侧 FavoriteAction.toggle 同规则，
        // 唯一的差别是提示走原生 Toast（此时 Flutter 浮层被车机全屏盖住，看不到）。
        final idx = ((call.arguments as Map?)?['index'] as num?)?.toInt() ?? -1;
        final auth = _auth;
        if (p != null && auth != null && idx >= 0 && idx < p.queue.length) {
          final song = p.queue[idx];
          if (song.source != SongSource.kugou) {
            _toNative.invokeMethod<void>('toast', {'text': '该音源暂不支持收藏'});
          } else if (!auth.isLoggedIn) {
            _toNative.invokeMethod<void>('toast', {'text': '请先登录后再收藏'});
          } else if (auth.likedPlaylist == null) {
            _toNative.invokeMethod<void>('toast', {'text': '收藏列表加载中，请稍后重试'});
          } else {
            try {
              await auth.toggleLike(song);
            } catch (_) {
              _toNative.invokeMethod<void>('toast', {'text': '操作失败，请稍后重试'});
            }
          }
          // 回推 meta：原生队列面板可见时会即时重建，心形状态跟着刷新。
          _pushMeta();
        }
        break;
      case 'clearQueue':
        final cur = p?.currentSong;
        if (p != null && cur != null && p.queue.length > 1) {
          await p.playSong(cur, queue: [cur]);
          _pushMeta();
        }
        break;
      case 'setSpeed':
        final speed = (call.arguments as Map?)?['speed'] as num?;
        if (p != null && speed != null) {
          await p.setPlaybackSpeed(speed.toDouble());
          _pushMeta();
          _pushSync();
        }
        break;
      case 'shareSong':
        // 原生「更多」弹层的分享按钮：文案在 Dart 侧组装（与普通横屏的分享按钮同源），
        // 复制到系统剪贴板后由原生弹 Toast（此时 Flutter 浮层被车机全屏盖住）。
        final song = p?.currentSong;
        if (song != null) {
          final shareText = '🎵 推荐歌曲：《${song.title}》 - ${song.artist}'
              '${song.albumName != null && song.albumName!.isNotEmpty ? '（专辑：${song.albumName}）' : ''}\n'
              '来自 九九音乐';
          await Clipboard.setData(ClipboardData(text: shareText));
          _toNative.invokeMethod<void>('toast', {'text': '已复制歌曲分享信息到剪贴板'});
        }
        break;
      case 'setQuality':
        final qIdx = (call.arguments as Map?)?['qualityIndex'] as num?;
        if (p != null && qIdx != null) {
          final q = AudioQuality
              .values[qIdx.toInt().clamp(0, AudioQuality.values.length - 1)];
          await p.setAudioQuality(q, reloadCurrent: true);
          _pushMeta();
          _pushSync();
        }
        break;
      case 'setEffect':
        final args = call.arguments as Map?;
        if (args?['off'] == true) {
          // 车机"音效"面板的"关闭"项：关掉均衡器，audioEffectsLabel 回落为"关闭"。
          await p?.setEqualizerEnabled(false);
          _pushMeta();
          break;
        }
        final name = args?['name'] as String?;
        if (p != null && name != null) {
          final preset = PlayerController.equalizerPresets
              .firstWhere((e) => e.name == name, orElse: () => PlayerController.equalizerPresets.first);
          // 车机面板无独立 EQ 开关：选预设即视为开启均衡器，否则 applyEqualizerPreset 不会下发到音频。
          await p.setEqualizerEnabled(true);
          await p.applyEqualizerPreset(preset);
          _pushMeta();
        }
        break;
      case 'climax':
        if (p != null) {
          final ok = await p.playClimaxPreview();
          _pushMeta();
          _pushSync();
          _toNative.invokeMethod<void>('toast', {
            'text': ok ? '已跳转到高潮片段' : '暂无高潮片段',
          });
        }
        break;
      case 'sleepTimer':
        if (p != null) {
          final args = call.arguments as Map?;
          final minutes = (args?['minutes'] as num?)?.toInt() ?? 0;
          final finishCurrent = args?['finishCurrent'] == true;
          if (minutes <= 0 && !finishCurrent) {
            p.cancelSleepTimer();
          } else if (finishCurrent) {
            p.setSleepFinishCurrentSongNow();
          } else {
            p.setSleepTimer(Duration(minutes: minutes));
          }
          _pushMeta();
        }
        break;
      case 'toggleDesktopLyrics':
        if (p != null) {
          await p.setDesktopLyricsEnabled(!p.desktopLyricsEnabled);
          _pushMeta();
        }
        break;
      case 'playNext':
        if (p != null) {
          final ok = await p.playCurrentSongNext();
          _pushMeta();
          _toNative.invokeMethod<void>('toast', {
            'text': ok ? '已添加到下一首播放' : '添加失败',
          });
        }
        break;
      case 'requestSync':
        if (p == null) break;
        _toNative.invokeMethod<void>('meta', _metaMap(p));
        _toNative.invokeMethod<void>('lyrics', {'lines': _encodeLyrics(p.lyrics)});
        _pushSync();
        break;
      case 'openPage':
        // 原生「更多」面板点开需要 Flutter 路由的页面。全屏期间 Flutter 引擎停帧，
        // 因此交给 player_page：先收起原生页、push 页面，用户返回后再重新拉起全屏。
        // 注意这里不触发 closed（那会关掉整个播放器）。
        // fire-and-forget：该回调会持续到用户关闭页面为止，不能长期占用 handler。
        final args = call.arguments as Map?;
        final page = args?['page'] as String? ?? '';
        final hash = args?['songHash'] as String? ?? '';
        final cb = _onOpenPage;
        if (page.isNotEmpty && cb != null) unawaited(cb(page, hash));
        break;
      case 'closed':
        close();
        _onClosed?.call();
        break;
    }
  }
}
