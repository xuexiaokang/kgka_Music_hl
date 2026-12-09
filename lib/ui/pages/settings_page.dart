import 'dart:async';

import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import '../widgets/liquid_glass_ui.dart';
import '../design_tokens.dart';
import '../widgets/status_bar_overlay.dart';

import '../../config/app_config.dart';
import '../../controllers/auth_controller.dart';
import '../../controllers/download_controller.dart';
import '../../controllers/player_controller.dart';
import '../../controllers/theme_controller.dart';
import '../../controllers/local_music_controller.dart';
import '../../services/audio_effects_service.dart';
import '../../services/cache_service.dart';
import '../../services/music_api.dart';
import '../../services/search_ui_settings.dart';
import '../widgets/audio_effects_sheet.dart';
import '../widgets/audio_quality_sheet.dart';
import '../widgets/toast.dart';
import 'about_page.dart';
import 'log_viewer_page.dart';
import 'audio_interruption_settings_page.dart';
import 'desktop_lyrics_settings_page.dart';
import 'personalization_settings_page.dart';
import 'vip_info_page.dart';
import 'playback_history_page.dart';
import 'playback_stats_page.dart';
import '../adaptive_layout.dart';

/// 带符号的增益文本：正数显式带 +，负数用 toStringAsFixed 自带的 -，
/// 避免把负增益显示成「+-8 dB」。
String signedGainLabel(double gain, {int fractionDigits = 1}) {
  if (gain == 0) return '0 dB（不增益）';
  final sign = gain > 0 ? '+' : '';
  return '$sign${gain.toStringAsFixed(fractionDigits)} dB';
}

class SettingsPage extends StatelessWidget {
  const SettingsPage({
    super.key,
    required this.api,
    required this.auth,
    required this.player,
    required this.theme,
    this.localMusic,
    this.cache,
    this.downloads,
  });

  final MusicApi api;
  final AuthController auth;
  final PlayerController player;
  final ThemeController theme;
  final LocalMusicController? localMusic;
  final CacheService? cache;
  final DownloadController? downloads;

  String _gainLabel(double gain) => signedGainLabel(gain);

  /// 选择增益策略：自动（只补偏轻的歌、不减增益）/ 固定档位。
  Future<void> _selectVolumeGainMode(
    BuildContext context,
    PlayerController player,
  ) async {
    final selected = await showModalBottomSheet<VolumeGainMode>(
      context: context,
      showDragHandle: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '音量均衡策略',
                  style: Theme.of(sheetContext).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '自动：按音源整曲响度逐首调整，偏轻的歌补上来，偏响的歌最多减 3dB'
                  '（避免热门歌变小声；需录音权限，仅读混音不采麦克风）。'
                  '固定：所有歌曲统一加固定 dB，无需权限。',
                  style: Theme.of(sheetContext).textTheme.bodyMedium,
                ),
                const SizedBox(height: 8),
                ListTile(
                  leading: const Icon(Icons.auto_awesome_rounded),
                  title: const Text('自动适配（推荐）'),
                  subtitle: const Text('偏轻的歌自动补增益，偏响的歌最多减 3dB'),
                  trailing: player.volumeGainMode == VolumeGainMode.auto
                      ? Icon(
                          Icons.check_rounded,
                          color: Theme.of(sheetContext).colorScheme.primary,
                        )
                      : null,
                  onTap: () => Navigator.of(sheetContext).pop(VolumeGainMode.auto),
                ),
                ListTile(
                  leading: const Icon(Icons.tune_rounded),
                  title: const Text('固定增益'),
                  subtitle: const Text('所有歌曲统一增益档位'),
                  trailing: player.volumeGainMode == VolumeGainMode.fixed
                      ? Icon(
                          Icons.check_rounded,
                          color: Theme.of(sheetContext).colorScheme.primary,
                        )
                      : null,
                  onTap: () => Navigator.of(sheetContext).pop(VolumeGainMode.fixed),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (selected == null) return;
    final ok = await player.setVolumeGainMode(selected);
    if (!ok) {
      Toast.error('未获得录音权限，已保持固定增益模式');
    }
  }

  /// 选择自动增益的目标响度（所有歌统一到这个响度：偏轻补、偏响压）。
  Future<void> _selectAutoLoudness(
    BuildContext context,
    PlayerController player,
  ) async {
    final selected = await showModalBottomSheet<AutoLoudnessLevel>(
      context: context,
      showDragHandle: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '目标响度',
                  style: Theme.of(sheetContext).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '把偏轻的歌补到接近该响度；偏响的歌最多减 3dB，避免热门歌变小声。'
                  '轻柔（-14）整体更安静、动态保留更多；标准（-10）按实车听感再抬 2dB，接近酷我；'
                  '响亮（-6）最响，多数歌曲峰值会触及限幅，建议只在高速等嘈杂场景使用。',
                  style: Theme.of(sheetContext).textTheme.bodyMedium,
                ),
                const SizedBox(height: 8),
                for (final level in AutoLoudnessLevel.values) ...[
                  ListTile(
                    title: Text(
                      '${level.label}（${level.targetRmsDb.toStringAsFixed(0)} dBFS）',
                    ),
                    trailing: player.autoLoudnessLevel == level
                        ? Icon(
                            Icons.check_rounded,
                            color: Theme.of(sheetContext).colorScheme.primary,
                          )
                        : null,
                    onTap: () => Navigator.of(sheetContext).pop(level),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );

    if (selected != null) {
      await player.setAutoLoudnessLevel(selected);
    }
  }

  /// 固定增益档位选择（旧行为，保留给 fixed 模式）。
  Future<void> _selectFixedGain(
    BuildContext context,
    PlayerController player,
  ) async {
    final gainLabels = <double, String>{
      0.0: '0 dB（不增益，同上游默认）',
      3.0: '+3 dB（默认，温和）',
      6.0: '+6 dB（明显）',
      9.0: '+9 dB（较强）',
      12.0: '+12 dB（最强，可能破音）',
    };

    final selected = await showModalBottomSheet<double>(
      context: context,
      showDragHandle: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '固定增益',
                  style: Theme.of(sheetContext).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '所有歌曲统一增加一个固定 dB。增益越高越容易触发限幅；建议从 +6 dB 开始试。',
                  style: Theme.of(sheetContext).textTheme.bodyMedium,
                ),
                const SizedBox(height: 8),
                for (final gain in PlayerController.volumeGainOptions) ...[
                  ListTile(
                    title: Text(gainLabels[gain] ?? '+${gain.toStringAsFixed(0)} dB'),
                    trailing: player.volumeGainDb == gain
                        ? Icon(
                            Icons.check_rounded,
                            color: Theme.of(sheetContext).colorScheme.primary,
                          )
                        : null,
                    onTap: () => Navigator.of(sheetContext).pop(gain),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );

    if (selected != null) {
      await player.setVolumeGainDb(selected);
    }
  }

  String _fontScaleLabel(double scale) {
    if (scale >= 1.2) return '特大';
    if (scale >= 1.1) return '大';
    return '标准';
  }

  Future<void> _selectCarModeScale(BuildContext context, ThemeController theme) async {
    final scaleLabels = <double, String>{
      0.85: '0.85x（紧凑 / 较低 DPI）',
      1.0: '1.0x（标准）',
      1.15: '1.15x（适度放大 / 默认推荐）',
      1.3: '1.3x（大号 / 宽屏）',
      1.5: '1.5x（特大 / 远视距）',
    };

    final selected = await showModalBottomSheet<double>(
      context: context,
      showDragHandle: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '车机界面缩放',
                  style: Theme.of(sheetContext).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 8),
                for (final scale in ThemeController.carModeScaleOptions) ...[
                  ListTile(
                    title: Text(scaleLabels[scale] ?? '${scale}x'),
                    trailing: theme.carModeScale == scale
                        ? Icon(
                            Icons.check_rounded,
                            color: Theme.of(sheetContext).colorScheme.primary,
                          )
                        : null,
                    onTap: () => Navigator.of(sheetContext).pop(scale),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );

    if (selected != null) {
      await theme.setCarModeScale(selected);
    }
  }

  Future<void> _selectFontScale(BuildContext context, ThemeController theme) async {
    final selected = await showModalBottomSheet<double>(
      context: context,
      showDragHandle: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (sheetContext) {
        final colorScheme = Theme.of(sheetContext).colorScheme;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '字体大小',
                  style: Theme.of(sheetContext).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 8),
                for (final scale in ThemeController.fontScaleOptions) ...[
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      scale == theme.fontScale
                          ? Icons.radio_button_checked_rounded
                          : Icons.radio_button_off_rounded,
                      color: scale == theme.fontScale
                          ? colorScheme.primary
                          : colorScheme.onSurfaceVariant,
                    ),
                    title: Text(_fontScaleLabel(scale)),
                    subtitle: Text(
                      scale == 1.0
                          ? '默认大小'
                          : scale == 1.1
                              ? '整体放大 10%'
                              : '整体放大 20%',
                    ),
                    onTap: () => Navigator.of(sheetContext).pop(scale),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
    if (selected != null) {
      await theme.setFontScale(selected);
    }
  }

  Future<void> _selectThemeMode(
    BuildContext context,
    ThemeController theme,
  ) async {
    final colorScheme = Theme.of(context).colorScheme;
    final options = [
      (ThemeMode.system, '跟随系统', '自动匹配系统深浅色设置'),
      (ThemeMode.light, '浅色模式', '强制保持浅色外观'),
      (ThemeMode.dark, '深色模式', '强制保持夜间深色外观'),
    ];
    final selected = await showModalBottomSheet<ThemeMode>(
      context: context,
      showDragHandle: true,
      backgroundColor: colorScheme.surface,
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '外观模式',
                  style: Theme.of(sheetContext).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w900,
                      ),
                ),
                const SizedBox(height: 8),
                for (final item in options) ...[
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      item.$1 == theme.themeMode
                          ? Icons.radio_button_checked_rounded
                          : Icons.radio_button_off_rounded,
                      color: item.$1 == theme.themeMode
                          ? colorScheme.primary
                          : colorScheme.onSurfaceVariant,
                    ),
                    title: Text(item.$2),
                    subtitle: Text(item.$3),
                    onTap: () => Navigator.of(sheetContext).pop(item.$1),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
    if (selected != null) {
      await theme.setThemeMode(selected);
    }
  }

  void _openVipInfo(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => VipInfoPage(api: api, auth: auth),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return StatusBarOverlay(
      brightness: colorScheme.brightness,
      child: LiquidGlassBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            surfaceTintColor: Colors.transparent,
            title: const Text('设置'),
          ),
          body: AnimatedBuilder(
            animation: Listenable.merge([
              auth,
              auth.vipClaim,
              player,
              ?localMusic,
              theme,
            ]),
            builder: (context, _) {
              return AdaptiveContentPadding(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                // Account section
                _SectionHeader(title: '账号'),
                const SizedBox(height: 8),
                _SettingsCard(
                  children: [
                    _SettingsTile(
                      icon: Icons.sync_rounded,
                      iconColor: colorScheme.primary,
                      title: '同步个人信息',
                      subtitle: '刷新头像、昵称和歌单数据',
                      loading: auth.isLoading,
                      onTap:
                          auth.isLoading ? null : () => auth.refreshProfile(),
                    ),
                    _SettingsDivider(),
                    _SettingsTile(
                      icon: Icons.workspace_premium_rounded,
                      iconColor: const Color(0xFFE8A33D),
                      title: '我的 VIP',
                      subtitle: auth.vipInfo?.hasActiveVip == true
                          ? '${auth.vipInfo!.displayLabel}${auth.vipInfo!.primaryEndTime != null ? ' · ${auth.vipInfo!.primaryEndTime} 到期' : ''}'
                          : 'VIP 状态与每日福利',
                      onTap: () => _openVipInfo(context),
                    ),
                    _SettingsDivider(),
                    _SettingsSwitchTile(
                      icon: Icons.card_giftcard_rounded,
                      iconColor: const Color(0xFFE8A33D),
                      title: '自动签到领取 VIP',
                      subtitle: auth.vipClaim.lastMessage ?? '每日打开应用自动签到并升级概念版 VIP',
                      value: auth.vipClaim.autoEnabled,
                      onChanged: (enabled) => auth.vipClaim.setAutoEnabled(
                        enabled,
                        session: auth.session,
                      ),
                    ),
                    _SettingsDivider(),
                    _SettingsTile(
                      icon: Icons.logout_rounded,
                      iconColor: colorScheme.error,
                      title: '退出登录',
                      titleColor: colorScheme.error,
                      onTap: auth.isLoading
                          ? null
                          : () => _confirmLogout(context),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                // Playback section
                _SectionHeader(title: '播放'),
                const SizedBox(height: 8),
                _SettingsCard(
                  children: [
                    _SettingsTile(
                      icon: Icons.high_quality_rounded,
                      iconColor: colorScheme.primary,
                      title: '默认音质',
                      subtitle: player.audioQuality.label,
                      onTap: () => _selectDefaultAudioQuality(context),
                    ),
                    _SettingsDivider(),
                    _SettingsSwitchTile(
                      icon: Icons.auto_awesome_rounded,
                      iconColor: colorScheme.primary,
                      title: '智能音质',
                      subtitle: '播放失败时自动降级音质重试',
                      value: player.smartQualityEnabled,
                      onChanged: player.setSmartQualityEnabled,
                    ),
                    _SettingsDivider(),
                    _SettingsSwitchTile(
                      icon: Icons.power_settings_new_rounded,
                      iconColor: colorScheme.primary,
                      title: '开机自启播放',
                      subtitle: '打开应用时自动加载并播放推荐歌单',
                      value: player.autoPlayOnStartupEnabled,
                      onChanged: player.setAutoPlayOnStartupEnabled,
                    ),
                    _SettingsDivider(),
                    _SettingsSwitchTile(
                      icon: Icons.history_rounded,
                      iconColor: colorScheme.primary,
                      title: '恢复上次播放列表',
                      subtitle: '打开应用时自动加载并播放上一次播放的列表（与开机自启播放互斥）',
                      value: player.resumeLastPlaylistOnStartupEnabled,
                      onChanged: player.setResumeLastPlaylistOnStartupEnabled,
                    ),
                    _SettingsDivider(),
                    _SettingsSwitchTile(
                      icon: Icons.bluetooth_audio_rounded,
                      iconColor: colorScheme.primary,
                      title: '连接新音频设备自动播放',
                      subtitle: '连接蓝牙或耳机时自动恢复播放',
                      value: player.autoPlayOnDeviceConnected,
                      onChanged: player.setAutoPlayOnDeviceConnected,
                    ),
                    if (player.isBluetoothLyricsSupported) ...[
                      _SettingsDivider(),
                      _SettingsSwitchTile(
                        icon: Icons.directions_car_rounded,
                        iconColor: colorScheme.primary,
                        title: '车载蓝牙歌词',
                        subtitle: '通过蓝牙媒体标题同步实时歌词，也支持车载歌词 App',
                        value: player.bluetoothLyricsEnabled,
                        onChanged: player.setBluetoothLyricsEnabled,
                      ),
                      if (player.bluetoothLyricsEnabled) ...[
                        _SettingsDivider(),
                        _SettingsSwitchTile(
                          icon: Icons.watch_rounded,
                          iconColor: colorScheme.primary,
                          title: '蓝牙标题显示歌词',
                          subtitle: '普通车机、手环需开启；关闭后媒体标题显示歌名',
                          value: player.bluetoothLyricsTitleSyncEnabled,
                          onChanged: player.setBluetoothLyricsTitleSyncEnabled,
                        ),
                      ],
                    ],
                    _SettingsDivider(),
                    _SettingsSwitchTile(
                      icon: Icons.volume_up_rounded,
                      iconColor: colorScheme.primary,
                      title: '音量均衡',
                      subtitle: '偏轻的歌补上来、偏响的歌最多减 3dB，切换更平稳',
                      value: player.volumeNormalizationEnabled,
                      onChanged: (value) async {
                        final ok =
                            await player.setVolumeNormalizationEnabled(value);
                        if (!ok) {
                          Toast.error('未获得录音权限，已回退固定增益模式');
                        }
                      },
                    ),
                    if (player.volumeNormalizationEnabled) ...[
                      _SettingsTile(
                        icon: player.volumeGainMode == VolumeGainMode.auto
                            ? Icons.auto_awesome_rounded
                            : Icons.tune_rounded,
                        iconColor: colorScheme.primary,
                        title: '音量增益策略',
                        subtitle: player.volumeGainMode == VolumeGainMode.auto
                            ? '自动适配 · 按整曲响度补轻歌、轻压响歌（最多 3dB）'
                            : '固定增益 · ${_gainLabel(player.volumeGainDb)}',
                        onTap: () => _selectVolumeGainMode(context, player),
                      ),
                      if (player.volumeGainMode == VolumeGainMode.auto) ...[
                        _SettingsDivider(),
                        _SettingsTile(
                          icon: Icons.equalizer_rounded,
                          iconColor: colorScheme.primary,
                          title: '目标响度',
                          subtitle:
                              '${player.autoLoudnessLevel.label} · ${player.autoLoudnessLevel.targetRmsDb.toStringAsFixed(0)} dBFS'
                              '（轻歌补到该响度、响歌最多减 3dB，数值越大越响）',
                          onTap: () => _selectAutoLoudness(context, player),
                        ),
                        _AgcLiveTile(player: player, iconColor: colorScheme.primary),
                      ] else ...[
                        _SettingsDivider(),
                        _SettingsTile(
                          icon: Icons.tune_rounded,
                          iconColor: colorScheme.primary,
                          title: '固定增益',
                          subtitle:
                              '当前 ${_gainLabel(player.volumeGainDb)} · 过高可能破音',
                          onTap: () => _selectFixedGain(context, player),
                        ),
                      ],
                    ],
                    _SettingsDivider(),
                    _SettingsTile(
                      icon: Icons.graphic_eq_rounded,
                      iconColor: colorScheme.primary,
                      title: '音效',
                      subtitle: player.audioEffectsLabel,
                      onTap: () => showAudioEffectsSheet(
                        context: context,
                        player: player,
                      ),
                    ),
                    _SettingsDivider(),
                    _SettingsTile(
                      icon: Icons.bar_chart_rounded,
                      iconColor: colorScheme.primary,
                      title: '播放统计',
                      subtitle: '听歌时长、最常听歌手等',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => PlaybackStatsPage(player: player),
                        ),
                      ),
                    ),
                    _SettingsDivider(),
                    _SettingsTile(
                      icon: Icons.history_rounded,
                      iconColor: colorScheme.primary,
                      title: '播放历史',
                      subtitle: '最近播放的歌曲',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => PlaybackHistoryPage(
                            api: api,
                            auth: auth,
                            player: player,
                          ),
                        ),
                      ),
                    ),
                    _SettingsDivider(),
                    _SettingsTile(
                      icon: Icons.block_rounded,
                      title: '后台打断机制',
                      subtitle: _audioInterruptionSummary(player),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => AudioInterruptionSettingsPage(
                            player: player,
                          ),
                        ),
                      ),
                    ),
                    _SettingsDivider(),
                    _SettingsSwitchTile(
                      icon: Icons.bar_chart_rounded,
                      iconColor: colorScheme.primary,
                      title: '增加听歌时长',
                      subtitle: '每播放 30 分钟自动同步一次',
                      value: player.addListeningTimeEnabled,
                      onChanged: player.setAddListeningTimeEnabled,
                    ),
                    _SettingsDivider(),
                    _SettingsSwitchTile(
                      icon: Icons.stay_current_portrait_rounded,
                      iconColor: colorScheme.primary,
                      title: '播放页面保持屏幕常亮',
                      subtitle: '开启后全屏播放页保持常亮，关闭后跟随系统自动休眠',
                      value: player.keepScreenOnEnabled,
                      onChanged: player.setKeepScreenOnEnabled,
                    ),
                    _SettingsDivider(),
                    _SettingsSwitchTile(
                      icon: Icons.blur_on_rounded,
                      iconColor: colorScheme.primary,
                      title: '歌词非高亮行高斯模糊',
                      subtitle: '全屏歌词非当前行呈现景深模糊效果（默认关闭，若卡顿建议关闭）',
                      value: player.lyricBlurEnabled,
                      onChanged: player.setLyricBlurEnabled,
                    ),
                    _SettingsDivider(),
                    _SettingsSwitchTile(
                      icon: Icons.sports_esports_rounded,
                      iconColor: colorScheme.primary,
                      title: '播放页音乐游戏',
                      subtitle: '在播放页右下角显示节奏小游戏入口（关闭后可防误触）',
                      value: player.playerGameEnabled,
                      onChanged: player.setPlayerGameEnabled,
                    ),
                    if (player.isDesktopLyricsSupported) ...[
                      _SettingsDivider(),
                      _SettingsSwitchTile(
                        icon: Icons.lyrics_rounded,
                        iconColor: colorScheme.primary,
                        title: '桌面歌词',
                        subtitle: '在其他应用上方显示歌词悬浮窗',
                        value: player.desktopLyricsEnabled,
                        onChanged: (value) async {
                          await player.setDesktopLyricsEnabled(value);
                          if (!player.desktopLyricsEnabled && value) {
                            Toast.error('需要悬浮窗权限才能使用桌面歌词');
                          }
                        },
                      ),
                      if (player.desktopLyricsEnabled) ...[
                        _SettingsDivider(),
                        _SettingsTile(
                          icon: Icons.tune_rounded,
                          iconColor: colorScheme.primary,
                          title: '歌词设置',
                          subtitle: '透明度、颜色、锁定位置等',
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => DesktopLyricsSettingsPage(player: player),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ],
                ),
                const SizedBox(height: 24),
                // Network section
                _SectionHeader(title: '网络'),
                const SizedBox(height: 8),
                _SettingsCard(
                  children: [
                    _SettingsTile(
                      icon: Icons.dns_rounded,
                      iconColor: colorScheme.primary,
                      title: 'API 服务器地址',
                      subtitle: AppConfig.hasCustomBaseUrl
                          ? AppConfig.customBaseUrl
                          : '默认：${AppConfig.defaultApiBaseUrl}',
                      onTap: () => _editApiBaseUrl(context),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                // Cache section
                _SectionHeader(title: '缓存'),
                const SizedBox(height: 8),
                _SettingsCard(
                  children: [
                    _SettingsTile(
                      icon: Icons.storage_rounded,
                      iconColor: colorScheme.primary,
                      title: '缓存管理',
                      subtitle: '查看和清理缓存',
                      onTap: () => _showCacheManagement(context),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                // Personalization section
                _SectionHeader(title: '个性化'),
                const SizedBox(height: 8),
                _SettingsCard(
                  children: [
                    _SettingsTile(
                      icon: Icons.palette_rounded,
                      iconColor: colorScheme.primary,
                      title: '皮肤与背景',
                      subtitle: '配色方案与自定义全局背景图',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => PersonalizationSettingsPage(
                            themeController: theme,
                          ),
                        ),
                      ),
                    ),
                    _SettingsDivider(),
                    _SettingsTile(
                      icon: Icons.dark_mode_rounded,
                      iconColor: colorScheme.primary,
                      title: '外观模式',
                      subtitle: theme.themeModeLabel,
                      onTap: () => _selectThemeMode(context, theme),
                    ),
                    _SettingsDivider(),
                    _SettingsTile(
                      icon: Icons.text_fields_rounded,
                      iconColor: colorScheme.primary,
                      title: '字体大小',
                      subtitle: _fontScaleLabel(theme.fontScale),
                      onTap: () => _selectFontScale(context, theme),
                    ),
                    _SettingsDivider(),
                    _SettingsSwitchTile(
                      icon: Icons.screen_rotation_rounded,
                      iconColor: colorScheme.primary,
                      title: '横屏模式',
                      subtitle: '允许手机横屏时自动旋转（平板默认开启）',
                      value: theme.landscapeEnabled,
                      onChanged: (value) {
                        theme.setLandscapeEnabled(value, AdaptiveLayout.isTablet(context));
                      },
                    ),
                    _SettingsDivider(),
                    _SettingsSwitchTile(
                      icon: Icons.directions_car_rounded,
                      iconColor: colorScheme.primary,
                      title: '车机模式',
                      subtitle: '横屏时使用左侧播放面板布局并放大文字',
                      value: theme.carModeEnabled,
                      onChanged: (value) => theme.setCarModeEnabled(value),
                    ),
                    if (theme.carModeEnabled) ...[
                      _SettingsDivider(),
                      _SettingsTile(
                        icon: Icons.aspect_ratio_rounded,
                        iconColor: colorScheme.primary,
                        title: '车机界面缩放',
                        subtitle: '${theme.carModeScale}x',
                        onTap: () => _selectCarModeScale(context, theme),
                      ),
                    ],
                    _SettingsDivider(),
                    _SettingsSwitchTile(
                      icon: Icons.fullscreen_rounded,
                      iconColor: colorScheme.primary,
                      title: '启动即进全屏播放',
                      subtitle: '打开 App 后自动进入全屏播放界面（车机模式下即直接进车机全屏）',
                      value: theme.autoFullscreenOnStart,
                      onChanged: (value) => theme.setAutoFullscreenOnStart(value),
                    ),
                    _SettingsDivider(),
                    _SettingsSwitchTile(
                      icon: Icons.blur_linear_rounded,
                      iconColor: colorScheme.primary,
                      title: '液态玻璃动效',
                      subtitle: '全屏流体极光与悬浮磨砂质感（若翻动歌词或界面掉帧建议关闭）',
                      value: theme.liquidGlassEnabled,
                      onChanged: (value) => theme.setLiquidGlassEnabled(value),
                    ),
                    _SettingsDivider(),
                    ValueListenableBuilder<bool>(
                      valueListenable:
                          SearchUiSettings.instance.showHotSearch,
                      builder: (context, showHotSearch, _) {
                        return _SettingsSwitchTile(
                          icon: Icons.local_fire_department_rounded,
                          iconColor: colorScheme.primary,
                          title: '搜索页显示热搜',
                          subtitle: '关闭后搜索页保持干净，仅显示搜索历史',
                          value: showHotSearch,
                          onChanged: (value) => SearchUiSettings.instance
                              .setShowHotSearch(value),
                        );
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                // App section
                _SectionHeader(title: '应用'),
                const SizedBox(height: 8),
                _SettingsCard(
                  children: [
                    _SettingsTile(
                      icon: Icons.receipt_long_rounded,
                      iconColor: colorScheme.primary,
                      title: '运行日志与诊断',
                      subtitle: '查看实时日志、排查异常及导出日志文件',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const LogViewerPage(),
                        ),
                      ),
                    ),
                    _SettingsDivider(),
                    _SettingsTile(
                      icon: Icons.info_outline_rounded,
                      iconColor: colorScheme.primary,
                      title: '关于',
                      subtitle: '版本与更新日志',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const AboutPage(),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            );
          },
        ),
      ),
      ),
    );
  }

  String _audioInterruptionSummary(PlayerController player) {
    final parts = <String>[];
    if (!player.audioInterruptionEnabled) parts.add('已阻止打断');
    if (player.autoResumeAfterInterruption) parts.add('自动恢复');
    return parts.isEmpty ? '未开启' : parts.join(' · ');
  }

  Future<void> _selectDefaultAudioQuality(BuildContext context) async {
    final quality = await showAudioQualitySheet(
      context: context,
      selected: player.audioQuality,
      title: '默认音质',
      subtitle: '新播放的歌曲会使用这个音质',
    );
    if (quality == null) return;
    await player.setAudioQuality(quality);
  }

  /// 打开缓存管理 BottomSheet。
  Future<void> _showCacheManagement(BuildContext context) async {
    final cache = this.cache;
    final downloads = this.downloads;

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (sheetContext) {
        return _CacheManagementSheet(
          cache: cache,
          downloads: downloads,
        );
      },
    );
  }

  Future<void> _editApiBaseUrl(BuildContext context) async {
    final controller = TextEditingController(
      text: AppConfig.customBaseUrl ?? '',
    );

    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('API 服务器地址'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '留空则使用默认地址',
                style: Theme.of(dialogContext).textTheme.bodySmall?.copyWith(
                  color: Theme.of(dialogContext).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '默认：${AppConfig.defaultApiBaseUrl}',
                style: Theme.of(dialogContext).textTheme.bodySmall?.copyWith(
                  color: Theme.of(dialogContext).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: controller,
                autofocus: true,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(
                  hintText: 'https://example.com/api',
                  labelText: 'Base URL',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('取消'),
            ),
            if (AppConfig.hasCustomBaseUrl)
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(''),
                child: Text(
                  '恢复默认',
                  style: TextStyle(color: Theme.of(dialogContext).colorScheme.error),
                ),
              ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(controller.text),
              child: const Text('保存'),
            ),
          ],
        );
      },
    );

    if (result == null || !context.mounted) return;

    await AppConfig.saveCustomBaseUrl(result);
    if (!context.mounted) return;

    Toast.success(
      AppConfig.hasCustomBaseUrl
          ? '已切换到 ${AppConfig.customBaseUrl}，重启后生效'
          : '已恢复默认 API 地址，重启后生效',
    );
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('退出登录'),
          content: const Text('确定要退出当前账号吗？'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('退出登录'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !context.mounted) return;
    await auth.logout();
    if (!context.mounted) return;
    Navigator.of(context).popUntil((route) => route.isFirst);
  }
}

// --- Shared widgets ---

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Text(
        title,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
          color: Theme.of(context).colorScheme.primary,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.8,
        ),
      ),
    );
  }
}

class _SettingsCard extends StatelessWidget {
  const _SettingsCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return LiquidGlassCard(
      borderRadius: AppRadius.lg,
      padding: EdgeInsets.zero,
      enableTouchFlex: false,
      child: Column(children: children),
    );
  }
}

class _SettingsTile extends StatelessWidget {
  const _SettingsTile({
    required this.icon,
    required this.title,
    this.iconColor,
    this.titleColor,
    this.subtitle,
    this.loading = false,
    this.onTap,
  });

  final IconData icon;
  final Color? iconColor;
  final String title;
  final Color? titleColor;
  final String? subtitle;
  final bool loading;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            SizedBox(
              width: 32,
              child: loading
                  ? SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: colorScheme.primary,
                      ),
                    )
                  : Icon(icon, size: 22, color: iconColor ?? colorScheme.primary),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: titleColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (onTap != null)
              Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: colorScheme.outline,
              ),
          ],
        ),
      ),
    );
  }
}

class _SettingsSwitchTile extends StatelessWidget {
  const _SettingsSwitchTile({
    required this.icon,
    required this.title,
    required this.value,
    required this.onChanged,
    this.iconColor,
    this.subtitle,
  });

  final IconData icon;
  final Color? iconColor;
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Row(
        children: [
          SizedBox(
            width: 32,
            child: Icon(icon, size: 22, color: iconColor ?? colorScheme.primary),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}

class _SettingsDivider extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Divider(
      height: 1,
      indent: 62,
      color: Theme.of(context).colorScheme.outlineVariant.withValues(alpha: .4),
    );
  }
}

/// 缓存管理 BottomSheet。
class _CacheManagementSheet extends StatefulWidget {
  const _CacheManagementSheet({this.cache, this.downloads});

  final CacheService? cache;
  final DownloadController? downloads;

  @override
  State<_CacheManagementSheet> createState() => _CacheManagementSheetState();
}

class _CacheManagementSheetState extends State<_CacheManagementSheet> {
  int? _dataCacheSize;
  int? _downloadSize;
  int? _playCacheSize;
  String? _downloadDirPath;
  String? _customDownloadDir;
  bool _clearing = false;

  @override
  void initState() {
    super.initState();
    _loadSizes();
  }

  Future<void> _loadSizes() async {
    int? dataCache, download, playCache;
    if (widget.cache != null) {
      try {
        dataCache = await widget.cache!.getCacheSize();
      } catch (_) {}
    }
    String? dirPath, customDir;
    if (widget.downloads != null) {
      try {
        download = await widget.downloads!.getDownloadDirSize();
      } catch (_) {}
      try {
        playCache = await widget.downloads!.getPlayCacheDirSize();
      } catch (_) {}
      try {
        dirPath = await widget.downloads!.getDownloadDirPath();
        customDir = await widget.downloads!.getCustomDownloadDir();
      } catch (_) {}
    }
    if (mounted) {
      setState(() {
        _dataCacheSize = dataCache;
        _downloadSize = download;
        _playCacheSize = playCache;
        _downloadDirPath = dirPath;
        _customDownloadDir = customDir;
      });
    }
  }

  String _formatSize(int? bytes) {
    if (bytes == null) return '计算中…';
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  String _formatLimit(int? bytes) {
    if (bytes == null) return '300 MB';
    if (bytes < 0) return '无限制';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).round()} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).round()} GB';
  }

  Future<void> _selectCacheLimit(BuildContext context) async {
    final downloads = widget.downloads;
    if (downloads == null) return;

    final currentLimit = downloads.playCacheLimit;
    final options = [
      (label: '100 MB', value: 100 * 1024 * 1024),
      (label: '150 MB', value: 150 * 1024 * 1024), // 默认档（AppConfig.playCacheMaxBytes）
      (label: '300 MB', value: 300 * 1024 * 1024),
      (label: '500 MB', value: 500 * 1024 * 1024),
      (label: '1 GB', value: 1024 * 1024 * 1024),
      (label: '2 GB', value: 2 * 1024 * 1024 * 1024),
      (label: '5 GB', value: 5 * 1024 * 1024 * 1024),
      (label: '无限制', value: -1),
    ];

    final selected = await showDialog<int>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('设置播放缓存上限'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: options.map((opt) {
                return RadioListTile<int>(
                  title: Text(opt.label),
                  value: opt.value,
                  // ignore: deprecated_member_use
                  groupValue: currentLimit,
                  // ignore: deprecated_member_use
                  onChanged: (val) {
                    Navigator.of(dialogContext).pop(val);
                  },
                );
              }).toList(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('取消'),
            ),
          ],
        );
      },
    );

    if (selected != null && mounted) {
      setState(() => _clearing = true);
      try {
        await downloads.setPlayCacheLimit(selected);
        await _loadSizes();
        Toast.success('已修改缓存上限');
      } catch (_) {
        Toast.error('修改失败');
      }
      if (mounted) {
        setState(() => _clearing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '缓存管理',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 16),
            _CacheItem(
              icon: Icons.storage_rounded,
              title: '数据缓存',
              size: _formatSize(_dataCacheSize),
              onClear:
                  widget.cache != null &&
                      _dataCacheSize != null &&
                      _dataCacheSize! > 0
                  ? () async {
                      setState(() => _clearing = true);
                      try {
                        await widget.cache!.clearAllCache();
                        await _loadSizes();
                        if (mounted) {
                          Toast.success('数据缓存已清理');
                        }
                      } catch (_) {
                        if (mounted) {
                          Toast.error('清理失败');
                        }
                      }
                      if (mounted) {
                        setState(() => _clearing = false);
                      }
                    }
                  : null,
            ),
            const SizedBox(height: 10),
            _CacheItem(
              icon: Icons.download_rounded,
              title: '下载文件',
              size: _formatSize(_downloadSize),
              onClear: null, // 下载文件用户主动管理，不提供一键清理
            ),
            if (widget.downloads != null)
              SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 14),
                title: const Text('同时保存 LRC 歌词'),
                subtitle: const Text('下载时保留独立歌词文件；内嵌失败时会自动保存'),
                value: widget.downloads!.saveLyricsFile,
                onChanged: (enabled) async {
                  await widget.downloads!.setSaveLyricsFile(enabled);
                  if (mounted) setState(() {});
                },
              ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.folder_outlined, size: 20, color: Theme.of(context).colorScheme.primary),
                      const SizedBox(width: 8),
                      Text(
                        '下载存储目录',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const Spacer(),
                      if (_customDownloadDir != null)
                        TextButton(
                          onPressed: () async {
                            await widget.downloads?.setCustomDownloadDir(null);
                            await _loadSizes();
                            Toast.success('已恢复默认下载目录');
                          },
                          child: const Text('恢复默认', style: TextStyle(fontSize: 12)),
                        ),
                      TextButton(
                        onPressed: () async {
                          final selected = await FilePicker.getDirectoryPath();
                          if (selected != null && selected.isNotEmpty) {
                            await widget.downloads?.setCustomDownloadDir(selected);
                            await _loadSizes();
                            Toast.success('已更改下载目录');
                          }
                        },
                        child: const Text('更改目录', style: TextStyle(fontSize: 12)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _downloadDirPath ?? '正在获取路径…',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            _CacheItem(
              icon: Icons.cached_rounded,
              title: '播放缓存',
              size: _formatSize(_playCacheSize),
              onClear: widget.downloads != null &&
                      _playCacheSize != null &&
                      _playCacheSize! > 0
                  ? () async {
                      setState(() => _clearing = true);
                      try {
                        await widget.downloads!.clearPlayCache();
                        await _loadSizes();
                        if (mounted) {
                          Toast.success('播放缓存已清理');
                        }
                      } catch (_) {
                        if (mounted) {
                          Toast.error('清理失败');
                        }
                      }
                      if (mounted) {
                        setState(() => _clearing = false);
                      }
                    }
                  : null,
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainer,
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Row(
                children: [
                  Icon(Icons.rule_rounded, size: 22, color: Theme.of(context).colorScheme.primary),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '播放缓存上限',
                          style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          _formatLimit(widget.downloads?.playCacheLimit),
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () => _selectCacheLimit(context),
                    child: const Text('修改'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            if (_clearing) const Center(child: CircularProgressIndicator()),
          ],
        ),
      ),
    );
  }
}

/// 缓存管理中的单项条目。
class _CacheItem extends StatelessWidget {
  const _CacheItem({
    required this.icon,
    required this.title,
    required this.size,
    this.onClear,
  });

  final IconData icon;
  final String title;
  final String size;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        children: [
          Icon(icon, size: 22, color: colorScheme.primary),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  size,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          if (onClear != null)
            TextButton(
              onPressed: onClear,
              child: Text(
                '清理',
                style: TextStyle(color: colorScheme.error),
              ),
            ),
        ],
      ),
    );
  }
}

/// 实时增益 tile：页面可见期间低频轮询 AGC 快照。
/// 之前只在点击/切模式时刷新，切歌后（audioSession 不变）数值一直是旧快照。
/// 定时器随 widget 挂载/卸载，离开设置页即停止，无常驻耗电。
class _AgcLiveTile extends StatefulWidget {
  const _AgcLiveTile({
    required this.player,
    required this.iconColor,
  });

  final PlayerController player;
  final Color iconColor;

  @override
  State<_AgcLiveTile> createState() => _AgcLiveTileState();
}

class _AgcLiveTileState extends State<_AgcLiveTile> {
  Timer? _pollTimer;
  bool _expanded = false;

  @override
  void initState() {
    super.initState();
    // 第一帧后拉一次，避免 initState 阶段 notifyListeners 触发依赖重建。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.player.refreshAgcStatus();
    });
    // 每 2 秒轮询：切歌时 audioSession 不变也能刷新出真实收敛值。
    _pollTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      if (!mounted) return;
      // 展开时主动重建一次：切歌/响度补拉不一定伴随 notifyListeners，
      // 保证详情面板里的元数据不会停在上一首。
      if (_expanded) setState(() {});
      widget.player.refreshAgcStatus();
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  /// 第二行固定给出当前曲元数据摘要；点按展开可看完整字段。
  String _metaSummary(SongLoudnessMeta meta) {
    final volumeLabel = meta.volumeDb != null
        ? '${meta.volumeDb!.toStringAsFixed(1)} dBFS（${meta.sourceLabel}）'
        : '无元数据 · 用先验 ${meta.fallbackVolumeDb.toStringAsFixed(1)} dBFS';
    return '${meta.songTitle} · $volumeLabel'
        ' · 点按${_expanded ? "收起" : "查看"}详情';
  }

  String _subtitle(AgcStatus? status) {
    final meta = widget.player.currentSongLoudnessMeta;
    final metaLine = _metaSummary(meta);
    if (status == null) return '自动增益状态未就绪…\n$metaLine';
    if (!status.active) return '自动增益未激活 · 请确认录音权限\n$metaLine';
    final gain = signedGainLabel(status.gainDb, fractionDigits: 1);
    // 锁定增益有三种来源，必须如实区分（续十二已删除开场测定路径）：
    // - 音源实测：`/song/url` 下发整曲响度，开场即按整曲电平算好（最准）；
    // - 端上实测：上一轮播放时 Visualizer 累计整曲 RMS 并按音源口径标定；
    // - 先验：无元数据（新歌/本地文件），按曲库均值 -10.7 dBFS 预估。
    // 「瞬时」是短窗电平，会随人声/间奏起伏，但绝不驱动增益变化。
    final lockLabel = !status.locked
        ? ' · 等待预置增益'
        : (widget.player.presetGainIsEstimate
            ? ' · 已按曲库均值预估锁定'
            : (meta.source == SongLoudnessSource.measured
                ? ' · 已按端上整曲实测锁定'
                : ' · 已按整曲响度锁定'));
    return '当前 $gain'
        ' · 瞬时 ${status.measuredRmsDb.toStringAsFixed(1)} dBFS'
        '$lockLabel\n$metaLine';
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _SettingsTile(
          icon: Icons.analytics_outlined,
          iconColor: widget.iconColor,
          title: '实时增益',
          subtitle: _subtitle(widget.player.agcStatus),
          onTap: () {
            setState(() => _expanded = !_expanded);
            widget.player.refreshAgcStatus();
          },
        ),
        if (_expanded)
          _buildMetaCard(
            context,
            widget.player.currentSongLoudnessMeta,
            widget.player.agcStatus,
          ),
      ],
    );
  }

  /// 当前歌曲响度元数据详情：音源输入 → 推导 → 实际增益，逐项如实标注。
  Widget _buildMetaCard(
    BuildContext context,
    SongLoudnessMeta meta,
    AgcStatus? status,
  ) {
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerHighest.withValues(alpha: .5),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _metaHeader(context, '当前歌曲'),
            _metaRow(context, '曲目', '${meta.songTitle} · ${meta.artist}'),
            _metaRow(
              context,
              '来源 / hash',
              '${meta.songSourceLabel} · ${_shortHash(meta.hash)}',
            ),
            const SizedBox(height: 8),
            _metaHeader(context, '响度元数据（音源 /song/url）'),
            _metaRow(
              context,
              '整曲响度 volume',
              meta.volumeDb != null
                  ? '${meta.volumeDb!.toStringAsFixed(1)} dBFS · ${meta.sourceLabel}'
                  : '无（返回 0 或未下发）',
            ),
            _metaRow(
              context,
              '峰值 volume_peak',
              meta.volumePeakDb != null
                  ? '${meta.volumePeakDb!.toStringAsFixed(1)} dBFS'
                  : '无',
            ),
            _metaRow(
              context,
              '峰均比 crest',
              meta.crestDb != null
                  ? '${meta.crestDb!.toStringAsFixed(1)} dB'
                  : '—',
            ),
            const SizedBox(height: 8),
            _metaHeader(context, '增益推导'),
            _metaRow(
              context,
              '目标响度 T',
              '${meta.targetRmsDb.toStringAsFixed(1)} dBFS',
            ),
            _metaRow(
              context,
              '实际采用电平',
              '${meta.effectiveVolumeDb.toStringAsFixed(1)} dBFS'
                  '${meta.isEstimate ? "（先验）" : "（实测）"}',
            ),
            _metaRow(
              context,
              '预置增益 = T − 电平',
              signedGainLabel(meta.presetGainDb),
            ),
            _metaRow(
              context,
              '口径标定偏置（全局）',
              '${signedGainLabel(meta.calibrationOffsetDb)} dB · n=${meta.calibrationSamples}'
                  '${meta.calibrationReady ? "（已就绪）" : "（未就绪，仍用先验）"}',
            ),
            _metaRow(
              context,
              '会话增益 / 瞬时',
              status == null
                  ? '—'
                  : '${signedGainLabel(status.gainDb)} / '
                      '${status.measuredRmsDb.toStringAsFixed(1)} dBFS',
            ),
            const SizedBox(height: 8),
            Text(
              meta.isEstimate
                  ? '本曲无整曲响度元数据，按中文曲库统计中位数 '
                      '${meta.fallbackVolumeDb.toStringAsFixed(1)} dBFS 预估并锁定；'
                      '整曲播完后端上实测会写进缓存，下次播放自动改用实测值。'
                  : (meta.source == SongLoudnessSource.measured
                      ? '本曲按上一轮播放时端上累计的整曲 RMS（已按音源口径标定）'
                          '预置并锁定；音源补上 volume 后下次播放自动改用官方实测值。'
                      : (meta.source == SongLoudnessSource.cache
                          ? '本曲使用历史缓存中的整曲响度预置并锁定，'
                              '开场即准确、整曲不再跳变。'
                          : '本曲按音源整曲响度实测值预置并锁定，'
                              '开场即准确、整曲不再跳变。')),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
                fontSize: 11.5,
                height: 1.35,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _metaHeader(BuildContext context, String text) {
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: colorScheme.primary,
        ),
      ),
    );
  }

  Widget _metaRow(BuildContext context, String label, String value) {
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 5,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 6,
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                fontSize: 12.5,
                fontFamily: 'monospace',
                fontWeight: FontWeight.w500,
                color: colorScheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _shortHash(String hash) {
    if (hash.isEmpty) return '—';
    return hash.length <= 12 ? hash : '${hash.substring(0, 12)}…';
  }
}
