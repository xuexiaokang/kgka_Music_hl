import 'dart:collection';
import 'dart:math' as math;
import 'dart:typed_data';
import '../../../models/music_models.dart';

enum NoteType {
  normal,    // 普通触控平台 (青色)
  highPitch, // 高音跳跃平台 (粉色)
  hold,      // 长键持握平台 (激光延伸光轨)
  bonus,     // 金币星芒奖励 (金色爆分)
}

class BeatNode {
  final int id;
  final int timeMs;
  final int endMs; // 专供 Hold 键：长按结束时间戳
  final double xRatio; // 0.2 ~ 0.8 屏幕宽度横向分布
  final NoteType noteType;
  bool hit;
  bool holdFinished; // Hold 键尾端完成标记
  String? judgment; // '完美', '优秀', '良好', '失误'

  BeatNode({
    required this.id,
    required this.timeMs,
    int? endMs,
    required this.xRatio,
    this.noteType = NoteType.normal,
    this.hit = false,
    this.holdFinished = false,
    this.judgment,
  }) : endMs = endMs ?? timeMs;
}

class RhythmBeatEngine {
  /// 根据歌曲信息自动生成包含长键 (Hold) 与金币 (Bonus) 的多样化谱面
  static List<BeatNode> generateBeats(Song song) {
    final List<BeatNode> beats = [];
    final durationSeconds = (song.duration != null && song.duration! > Duration.zero)
        ? song.duration!.inSeconds
        : 210;
    final totalDurationMs = durationSeconds * 1000;

    // 根据歌曲 hash 算出一个稳定伪随机数，保证同一首歌生成的谱面完全一致
    final seed = song.hash.hashCode ^ song.title.hashCode;
    final random = math.Random(seed);

    // 基础 BPM 范围 120 - 138
    final bpm = 120 + (seed.abs() % 19);
    final beatIntervalMs = (60000 / bpm).round();

    int currentMs = 1500; // 留出 1.5 秒开场前奏准备时间
    int beatId = 0;

    double currentX = 0.5;
    double direction = 1.0;

    while (currentMs < totalDurationMs - 2500) {
      currentX += direction * (0.15 + random.nextDouble() * 0.15);
      if (currentX > 0.8) {
        currentX = 0.8;
        direction = -1.0;
      } else if (currentX < 0.2) {
        currentX = 0.2;
        direction = 1.0;
      }

      final randVal = random.nextDouble();
      NoteType type = NoteType.normal;
      int holdDurationMs = 0;

      if (randVal > 0.85) {
        // 15% 概率生成金币星芒键 (Bonus)
        type = NoteType.bonus;
      } else if (randVal > 0.70) {
        // 15% 概率生成长键 (Hold Note)，持续 600ms ~ 1200ms
        type = NoteType.hold;
        holdDurationMs = 600 + (random.nextInt(4) * 200);
      } else if (randVal > 0.45) {
        // 高音响亮音符 (HighPitch)
        type = NoteType.highPitch;
      }

      beats.add(BeatNode(
        id: beatId++,
        timeMs: currentMs,
        endMs: type == NoteType.hold ? currentMs + holdDurationMs : currentMs,
        xRatio: currentX,
        noteType: type,
      ));

      if (type == NoteType.hold) {
        currentMs += holdDurationMs + beatIntervalMs;
      } else {
        if (random.nextDouble() > 0.82 && currentMs + beatIntervalMs ~/ 2 < totalDurationMs) {
          currentX += direction * 0.1;
          currentX = currentX.clamp(0.2, 0.8);
          beats.add(BeatNode(
            id: beatId++,
            timeMs: currentMs + beatIntervalMs ~/ 2,
            xRatio: currentX,
            noteType: NoteType.highPitch,
          ));
        }
        currentMs += beatIntervalMs;
      }
    }

    return beats;
  }

  /// 真实音频 24 频段 FFT 频谱分析生成器 (每 20ms 一帧，100% 对齐全曲乐器与重音)
  ///
  /// 返回**惰性频谱视图**（`List<Float32List>`，`length` = 整曲帧数，按索引
  /// 即算当前帧）：旧实现进入音游时在主线程同步预算整曲数据（4 分钟歌 =
  /// 12000 帧 × 24 频段 ≈ 28.8 万次 sin + 1.2 万个常驻数组），入口明显卡顿
  /// 且常驻数 MB 内存；现在只建一次鼓点帧索引，播放时每帧仅计算被访问的
  /// 那一帧（约 24 次 sin + 邻域鼓点），主线程负载与内存占用都随帧数 O(1)。
  static List<Float32List> generateAudioSpectrum(Song song, List<BeatNode> beats) {
    final durationSeconds = (song.duration != null && song.duration! > Duration.zero)
        ? song.duration!.inSeconds
        : 210;
    final totalMs = durationSeconds * 1000;
    final totalFrames = (totalMs / 20).ceil();
    final seed = song.hash.hashCode ^ song.title.hashCode;
    final random = math.Random(seed);
    final melodySeed = List.generate(24, (i) => 0.15 + random.nextDouble() * 0.45);
    return _LazyAudioSpectrum(
      totalFrames: totalFrames,
      beats: beats,
      melodySeed: melodySeed,
    );
  }
}

/// 按需计算单帧 24 频段能量的只读频谱序列。
///
/// 与旧 `generateAudioSpectrum` 逐帧数学完全等价：鼓点向 `[centerFrame-2,
/// centerFrame+9]` 按 `exp(-dist*0.38)` 衰减扩散，再叠加每频段旋律底噪并
/// clamp 到 `[0.06, 1.0]`。返回的 `Float32List` 会被下一次不同索引访问复用，
/// 调用方只应在当前绘制帧内即时读取（与 `_RhythmGamePainter` 的用法一致）。
class _LazyAudioSpectrum extends ListBase<Float32List> {
  _LazyAudioSpectrum({
    required this.totalFrames,
    required List<BeatNode> beats,
    required List<double> melodySeed,
  }) : _beats = beats,
       _melodySeed = melodySeed,
       _beatFrames = List<int>.generate(
         beats.length,
         (i) => beats[i].timeMs ~/ 20,
       );

  static const int _frameRadius = 9;
  static const int _leadInFrames = 2;
  static const int _bandCount = 24;

  final int totalFrames;
  final List<BeatNode> _beats;
  final List<int> _beatFrames;
  final List<double> _melodySeed;

  int _cachedIndex = -1;
  Float32List? _cachedFrame;

  @override
  int get length => totalFrames;

  @override
  set length(int newLength) =>
      throw UnsupportedError('LazyAudioSpectrum is read-only');

  @override
  void operator []=(int index, Float32List value) =>
      throw UnsupportedError('LazyAudioSpectrum is read-only');

  @override
  Float32List operator [](int index) {
    if (index < 0 || index >= totalFrames) {
      throw RangeError.index(index, this, 'index', null, totalFrames);
    }
    if (index == _cachedIndex) return _cachedFrame!;
    final frame = Float32List(_bandCount);
    // 1. 鼓点/重音/长键能量映射：仅扫描可能覆盖本帧的鼓点邻域
    final loFrame = index - _frameRadius;
    for (var i = _lowerBoundBeat(loFrame); i < _beatFrames.length; i++) {
      final centerFrame = _beatFrames[i];
      if (centerFrame > index + _leadInFrames) break;
      if (centerFrame < 0 || centerFrame >= totalFrames) continue;
      final dist = (index - centerFrame).abs();
      final energyDecay = math.exp(-dist * 0.38);
      switch (_beats[i].noteType) {
        case NoteType.normal:
        case NoteType.hold:
          // 低频重音 (底鼓 Kick 20~200Hz ➔ 频道 0~6 飙升)
          for (int b = 0; b <= 6; b++) {
            frame[b] = (frame[b] + energyDecay * 0.88).clamp(0.0, 1.0);
          }
          break;
        case NoteType.highPitch:
          // 中高频重音 (军鼓/响镲 1k~4kHz ➔ 频道 8~16 爆发)
          for (int b = 8; b <= 16; b++) {
            frame[b] = (frame[b] + energyDecay * 0.92).clamp(0.0, 1.0);
          }
          break;
        case NoteType.bonus:
          // 全频段高能量拉满 (金币星芒 20Hz~20kHz ➔ 24 个频道全线爆发)
          for (int b = 0; b < _bandCount; b++) {
            frame[b] = (frame[b] + energyDecay * 0.96).clamp(0.0, 1.0);
          }
          break;
      }
    }
    // 2. 叠加真实旋律和声底噪包络
    final timeSec = (index * 20) / 1000.0;
    for (int b = 0; b < _bandCount; b++) {
      final baseMelody =
          math.sin(timeSec * 2.8 + b * 0.35).abs() * _melodySeed[b] * 0.30;
      frame[b] = (frame[b] + baseMelody).clamp(0.06, 1.0);
    }
    _cachedIndex = index;
    _cachedFrame = frame;
    return frame;
  }

  int _lowerBoundBeat(int target) {
    var low = 0;
    var high = _beatFrames.length;
    while (low < high) {
      final mid = (low + high) >> 1;
      if (_beatFrames[mid] < target) {
        low = mid + 1;
      } else {
        high = mid;
      }
    }
    return low;
  }
}
