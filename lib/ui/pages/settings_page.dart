import 'dart:async';

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:permission_handler/permission_handler.dart';
import '../../services/platform_file_dialog.dart';
import '../widgets/liquid_glass_ui.dart';
import '../design_tokens.dart';
import '../widgets/status_bar_overlay.dart';

import '../../config/app_config.dart';
import '../../controllers/auth_controller.dart';
import '../../controllers/download_controller.dart';
import '../../controllers/player_controller.dart';
import '../../controllers/theme_controller.dart';
import '../../controllers/local_music_controller.dart';
import '../../services/app_update_service.dart';
import '../../services/audio_effects_service.dart';
import '../../services/cache_service.dart';
import '../../services/music_api.dart';
import '../adaptive_layout.dart';
import '../widgets/settings_tiles.dart';
import '../widgets/audio_effects_sheet.dart';
import '../widgets/audio_quality_sheet.dart';
import '../widgets/toast.dart';
import 'about_page.dart';
import 'appearance_settings_page.dart';
import 'log_viewer_page.dart';
import 'audio_interruption_settings_page.dart';
import 'desktop_lyrics_settings_page.dart';
import 'vip_info_page.dart';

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

  void _openVipInfo(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => VipInfoPage(api: api, auth: auth),
      ),
    );
  }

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
              ?downloads,
              theme,
            ]),
            builder: (context, _) {
              return AdaptiveContentPadding(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
                  children: [
                    // 账号
                    const SettingsSectionHeader(title: '账号'),
                    const SizedBox(height: 8),
                    SettingsCard(
                      children: [
                        SettingsTile(
                          icon: Icons.workspace_premium_rounded,
                          iconColor: const Color(0xFFE8A33D),
                          title: '我的 VIP',
                          subtitle: auth.vipInfo?.hasActiveVip == true
                              ? '${auth.vipInfo!.displayLabel}${auth.vipInfo!.primaryEndTime != null ? ' · ${auth.vipInfo!.primaryEndTime} 到期' : ''}'
                              : 'VIP 状态与每日福利',
                          onTap: () => _openVipInfo(context),
                        ),
                        const SettingsDivider(),
                        SettingsTile(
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
                    // 播放
                    const SettingsSectionHeader(title: '播放'),
                    const SizedBox(height: 8),
                    SettingsCard(
                      children: [
                        SettingsTile(
                          icon: Icons.high_quality_rounded,
                          title: '音质',
                          subtitle: player.audioQuality.label,
                          onTap: () => _selectDefaultAudioQuality(context),
                        ),
                        const SettingsDivider(),
                        SettingsSwitchTile(
                          icon: Icons.auto_awesome_rounded,
                          title: '智能音质',
                          subtitle: '所选音质不可用时尝试较低档位',
                          value: player.smartQualityEnabled,
                          onChanged: player.setSmartQualityEnabled,
                        ),
                        if (player.isAudioSessionControlsSupported) ...[
                          const SettingsDivider(),
                          SettingsSwitchTile(
                            icon: Icons.network_check_rounded,
                            title: '移动网络节省流量',
                            subtitle: '使用移动网络时，在线音质最高 320K',
                            value: player.adaptiveQualityEnabled,
                            onChanged: player.setAdaptiveQualityEnabled,
                          ),
                          const SettingsDivider(),
                          SettingsSwitchTile(
                            icon: Icons.bluetooth_rounded,
                            title: '限制蓝牙音质',
                            subtitle: '使用蓝牙输出时，在线音质最高 320K',
                            value: !player.allowLosslessOnBluetooth,
                            onChanged: (limit) => player.setAllowLosslessOnBluetooth(!limit),
                          ),
                        ],
                        const SettingsDivider(),
                        SettingsTile(
                          icon: Icons.power_settings_new_rounded,
                          title: '启动时',
                          subtitle: _startupBehaviorLabel(player),
                          onTap: () => _selectStartupBehavior(context),
                        ),
                        if (player.isAudioSessionControlsSupported) ...[
                          const SettingsDivider(),
                          SettingsSwitchTile(
                            icon: Icons.bluetooth_audio_rounded,
                            title: '连接新音频设备自动播放',
                            subtitle: '连接蓝牙或耳机时自动恢复播放',
                            value: player.autoPlayOnDeviceConnected,
                            onChanged: player.setAutoPlayOnDeviceConnected,
                          ),
                        ],
                        if (player.isBluetoothLyricsSupported) ...[
                          const SettingsDivider(),
                          SettingsSwitchTile(
                            icon: Icons.directions_car_rounded,
                            title: '车载蓝牙歌词',
                            subtitle: '通过蓝牙媒体标题同步实时歌词，也支持车载歌词 App',
                            value: player.bluetoothLyricsEnabled,
                            onChanged: player.setBluetoothLyricsEnabled,
                          ),
                          if (player.bluetoothLyricsEnabled) ...[
                            const SettingsDivider(),
                            SettingsSwitchTile(
                              icon: Icons.watch_rounded,
                              title: '蓝牙标题显示歌词',
                              subtitle: '普通车机、手环需开启；关闭后媒体标题显示歌名',
                              value: player.bluetoothLyricsTitleSyncEnabled,
                              onChanged:
                                  player.setBluetoothLyricsTitleSyncEnabled,
                            ),
                          ],
                        ],
                        if (player.isAudioEffectsSupported) ...[
                          const SettingsDivider(),
                          SettingsTile(
                            icon: Icons.graphic_eq_rounded,
                            title: '音效',
                            subtitle: player.audioEffectsLabel,
                            onTap: () => showAudioEffectsSheet(
                              context: context,
                              player: player,
                            ),
                          ),
                          const SettingsDivider(),
                          SettingsSwitchTile(
                            icon: Icons.volume_up_rounded,
                            title: '音量均衡',
                            subtitle: '偏轻的歌补上来、偏响的歌最多减 3dB，切换更平稳',
                            value: player.volumeNormalizationEnabled,
                            onChanged: (value) async {
                              final ok = await player
                                  .setVolumeNormalizationEnabled(value);
                              if (!ok) {
                                Toast.error('音量均衡开启失败或未获得录音权限，已回退固定增益模式');
                              }
                            },
                          ),
                          if (player.volumeNormalizationEnabled) ...[
                            const SettingsDivider(),
                            SettingsTile(
                              icon: player.volumeGainMode == VolumeGainMode.auto
                                  ? Icons.auto_awesome_rounded
                                  : Icons.tune_rounded,
                              title: '音量增益策略',
                              subtitle: player.volumeGainMode == VolumeGainMode.auto
                                  ? '自动适配 · 按整曲响度补轻歌、轻压响歌（最多 3dB）'
                                  : '固定增益 · ${_gainLabel(player.volumeGainDb)}',
                              onTap: () => _selectVolumeGainMode(context, player),
                            ),
                            if (player.volumeGainMode == VolumeGainMode.auto) ...[
                              const SettingsDivider(),
                              SettingsTile(
                                icon: Icons.equalizer_rounded,
                                title: '目标响度',
                                subtitle:
                                    '${player.autoLoudnessLevel.label} · ${player.autoLoudnessLevel.targetRmsDb.toStringAsFixed(0)} dBFS'
                                    '（轻歌补到该响度、响歌最多减 3dB，数值越大越响）',
                                onTap: () => _selectAutoLoudness(context, player),
                              ),
                              _AgcLiveTile(
                                player: player,
                                iconColor: Theme.of(context).colorScheme.primary,
                              ),
                            ] else ...[
                              const SettingsDivider(),
                              SettingsTile(
                                icon: Icons.tune_rounded,
                                title: '固定增益',
                                subtitle:
                                    '当前 ${_gainLabel(player.volumeGainDb)} · 过高可能破音',
                                onTap: () => _selectFixedGain(context, player),
                              ),
                            ],
                          ],
                        ],
                        if (player.isKeepScreenOnSupported) ...[
                          const SettingsDivider(),
                          SettingsSwitchTile(
                            icon: Icons.stay_current_portrait_rounded,
                            title: defaultTargetPlatform == TargetPlatform.macOS
                                ? '播放页面阻止屏幕休眠'
                                : '播放页面保持屏幕常亮',
                            subtitle:
                                defaultTargetPlatform == TargetPlatform.macOS
                                ? '开启后打开全屏播放页时阻止显示器自动休眠'
                                : '开启后全屏播放页保持常亮，关闭后跟随系统自动休眠',
                            value: player.keepScreenOnEnabled,
                            onChanged: player.setKeepScreenOnEnabled,
                          ),
                        ],
                        const SettingsDivider(),
                        SettingsSwitchTile(
                          icon: Icons.bar_chart_rounded,
                          title: '增加听歌时长',
                          subtitle: '每播放 ${PlayerController.listenTimeReportInterval.inMinutes} 分钟自动同步一次',
                          value: player.addListeningTimeEnabled,
                          onChanged: player.setAddListeningTimeEnabled,
                        ),
                        if (player.isAudioSessionControlsSupported) ...[
                          const SettingsDivider(),
                          SettingsTile(
                            icon: Icons.block_rounded,
                            title: '与其他应用同时播放',
                            subtitle: _audioInterruptionSummary(player),
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    AudioInterruptionSettingsPage(player: player),
                              ),
                            ),
                          ),
                        ],
                        const SettingsDivider(),
                        SettingsSwitchTile(
                          icon: Icons.sports_esports_rounded,
                          title: '播放页音乐游戏',
                          subtitle: '在播放页右下角显示节奏小游戏入口（关闭后可防误触）',
                          value: player.playerGameEnabled,
                          onChanged: player.setPlayerGameEnabled,
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    // 歌词
                    const SettingsSectionHeader(title: '歌词'),
                    const SizedBox(height: 8),
                    SettingsCard(
                      children: [
                        if (player.isDesktopLyricsSupported) ...[
                          SettingsSwitchTile(
                            icon: Icons.lyrics_rounded,
                            title: defaultTargetPlatform == TargetPlatform.macOS
                                ? '状态栏歌词'
                                : '桌面歌词',
                            subtitle:
                                defaultTargetPlatform == TargetPlatform.macOS
                                ? '在系统顶部菜单栏实时显示当前歌词与快捷播控'
                                : '在其他应用上方显示歌词悬浮窗',
                            value: player.desktopLyricsEnabled,
                            onChanged: (value) async {
                              await player.setDesktopLyricsEnabled(value);
                              if (!value || !context.mounted) return;
                              if (!player.desktopLyricsEnabled) {
                                Toast.error('需要悬浮窗权限才能使用桌面歌词');
                                return;
                              }
                              // 仅在用户主动开启悬浮歌词后申请解锁通知。拒绝也可从设置解锁。
                              if (defaultTargetPlatform == TargetPlatform.android) {
                                try {
                                  await Permission.notification.request();
                                } on PlatformException catch (error) {
                                  debugPrint('桌面歌词通知授权未完成: ${error.code}');
                                }
                              }
                            },
                          ),
                          if (player.desktopLyricsEnabled &&
                              player.isDesktopLyricsStyleSupported) ...[
                            const SettingsDivider(),
                            SettingsTile(
                              icon: Icons.tune_rounded,
                              title: '歌词设置',
                              subtitle: '透明度、颜色、锁定位置等',
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) =>
                                      DesktopLyricsSettingsPage(player: player),
                                ),
                              ),
                            ),
                          ],
                          const SettingsDivider(),
                        ],
                        SettingsTile(
                          icon: Icons.timer_outlined,
                          title: '歌词延迟',
                          subtitle: _lyricOffsetLabel(player.lyricOffsetMs),
                          onTap: () => _selectLyricOffset(context, player),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    // 外观
                    const SettingsSectionHeader(title: '外观'),
                    const SizedBox(height: 8),
                    SettingsCard(
                      children: [
                        SettingsTile(
                          icon: Icons.palette_rounded,
                          title: '主题、字体与特效',
                          subtitle: '皮肤背景、外观模式、字体大小、横屏车机与视觉特效',
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => AppearanceSettingsPage(
                                theme: theme,
                                player: player,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    // 存储与高级
                    const SettingsSectionHeader(title: '存储与高级'),
                    const SizedBox(height: 8),
                    SettingsCard(
                      children: [
                        if (!kIsWeb) SettingsTile(
                          icon: Icons.storage_rounded,
                          title: '缓存管理',
                          subtitle: '缓存上限、下载目录、文件名格式与歌词文件',
                          onTap: () => _showCacheManagement(context),
                        ),
                        if (!kIsWeb) const SettingsDivider(),
                        SettingsTile(
                          icon: Icons.dns_rounded,
                          title: 'API 服务器地址',
                          subtitle: AppConfig.hasCustomBaseUrl
                              ? AppConfig.customBaseUrl
                              : '默认：${AppConfig.defaultApiBaseUrl}',
                          onTap: () => _editApiBaseUrl(context),
                        ),
                        const SettingsDivider(),
                        SettingsTile(
                          icon: Icons.receipt_long_rounded,
                          title: '运行日志与诊断',
                          subtitle: kIsWeb ? '查看和复制当前运行日志' : '查看实时日志、排查异常及导出日志文件',
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const LogViewerPage(),
                            ),
                          ),
                        ),
                        const SettingsDivider(),
                        SettingsTile(
                          icon: Icons.info_outline_rounded,
                          title: '关于',
                          subtitle: AppUpdateService.isSupportedPlatform
                              ? '版本、更新日志与检查更新'
                              : '版本与更新日志',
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

  String _startupBehaviorLabel(PlayerController player) {
    if (player.resumeLastPlaylistOnStartupEnabled) return '恢复上次播放列表';
    if (player.autoPlayOnStartupEnabled) return '播放推荐歌单';
    return '不自动播放';
  }

  /// 启动行为三选一：不自动播放 / 恢复上次播放列表 / 播放推荐歌单。
  Future<void> _selectStartupBehavior(BuildContext context) async {
    final current = player.resumeLastPlaylistOnStartupEnabled
        ? 1
        : player.autoPlayOnStartupEnabled
        ? 2
        : 0;
    final options = [
      (0, '不自动播放', '打开应用后停留在首页，由你手动选择播放'),
      (1, '恢复上次播放列表', '自动加载并播放上一次播放的列表'),
      (2, '播放推荐歌单', '自动加载并播放推荐歌单'),
    ];
    final selected = await showModalBottomSheet<int>(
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
                  '启动时',
                  style: Theme.of(
                    sheetContext,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 8),
                for (final item in options) ...[
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      item.$1 == current
                          ? Icons.radio_button_checked_rounded
                          : Icons.radio_button_off_rounded,
                      color: item.$1 == current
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
    if (selected == null) return;
    if (selected == 0) {
      await player.setAutoPlayOnStartupEnabled(false);
      await player.setResumeLastPlaylistOnStartupEnabled(false);
    } else if (selected == 1) {
      await player.setResumeLastPlaylistOnStartupEnabled(true);
    } else {
      await player.setAutoPlayOnStartupEnabled(true);
    }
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

  String _lyricOffsetLabel(int offsetMs) {
    if (offsetMs == 0) return '不偏移';
    final sign = offsetMs > 0 ? '延后' : '提前';
    final seconds = (offsetMs.abs() / 1000).toStringAsFixed(1);
    return '$sign ${seconds}s（${offsetMs > 0 ? '+' : ''}$offsetMs ms）';
  }

  /// 歌词延迟补偿：蓝牙/车机等链路有固定延迟时手动微调（issue #205）。
  Future<void> _selectLyricOffset(
    BuildContext context,
    PlayerController player,
  ) async {
    var value = player.lyricOffsetMs;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '歌词延迟',
                      style: Theme.of(sheetContext).textTheme.titleLarge
                          ?.copyWith(fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '歌词比声音慢时向左调（提前），比声音快时向右调（延后）。',
                      style: Theme.of(sheetContext).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 12),
                    Center(
                      child: Text(
                        _lyricOffsetLabel(value),
                        style: Theme.of(sheetContext).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                    ),
                    Slider(
                      value: value.toDouble().clamp(-2000, 2000),
                      min: -2000,
                      max: 2000,
                      divisions: 40,
                      label: '${value}ms',
                      onChanged: (v) => setSheetState(() => value = v.round()),
                    ),
                    Row(
                      children: [
                        TextButton(
                          onPressed: () => setSheetState(() => value = 0),
                          child: const Text('重置'),
                        ),
                        const Spacer(),
                        FilledButton(
                          onPressed: () {
                            player.setLyricOffsetMs(value);
                            Navigator.of(sheetContext).pop();
                          },
                          child: const Text('保存'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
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
        return _CacheManagementSheet(cache: cache, downloads: downloads);
      },
    );
  }

  Future<void> _editApiBaseUrl(BuildContext context) async {
    final controller = TextEditingController(
      text: AppConfig.customBaseUrl ?? '',
    );
    String? errorText;

    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) => AlertDialog(
            title: const Text('API 服务器地址'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '仅用于酷狗主站，留空使用默认地址，保存后立即生效。网易云使用独立代理。',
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
                  onChanged: (_) {
                    if (errorText != null) {
                      setDialogState(() => errorText = null);
                    }
                  },
                  decoration: InputDecoration(
                    hintText: 'https://example.com/api',
                    labelText: 'Base URL',
                    errorText: errorText,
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
                    style: TextStyle(
                      color: Theme.of(dialogContext).colorScheme.error,
                    ),
                  ),
                ),
              FilledButton(
                onPressed: () {
                  final validationError = AppConfig.validateCustomBaseUrl(
                    controller.text,
                  );
                  if (validationError != null) {
                    setDialogState(() => errorText = validationError);
                    return;
                  }
                  Navigator.of(dialogContext).pop(controller.text);
                },
                child: const Text('保存'),
              ),
            ],
          ),
        );
      },
    );
    controller.dispose();

    if (result == null || !context.mounted) return;

    try {
      await AppConfig.saveCustomBaseUrl(result);
    } on FormatException catch (error) {
      if (context.mounted) Toast.error(error.message);
      return;
    }
    if (!context.mounted) return;

    Toast.success(
      AppConfig.hasCustomBaseUrl
          ? '已切换到 ${AppConfig.customBaseUrl}，已立即生效'
          : '已恢复默认 API 地址，已立即生效',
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

  Future<void> _changeDownloadDir(String? path) async {
    final downloads = widget.downloads;
    if (downloads == null) return;
    try {
      await downloads.setCustomDownloadDir(path);
      await _loadSizes();
      if (!mounted) return;
      if (downloads.partialScan) {
        Toast.info('目录已保存，部分文件无法读取');
      } else {
        Toast.success(path == null ? '已恢复默认下载目录' : '已更改下载目录');
      }
    } catch (_) {
      if (mounted) Toast.error('未能保存下载目录');
    }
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

  Future<void> _selectFileNameOrder(BuildContext context) async {
    final downloads = widget.downloads;
    if (downloads == null) return;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (sheetContext) {
        final selected = downloads.downloadTitleFirst;
        Widget option(bool titleFirst, String title, String sample) {
          final checked = titleFirst == selected;
          return ListTile(
            leading: Icon(
              checked
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_off_rounded,
            ),
            title: Text(title),
            subtitle: Text(sample),
            onTap: () async {
              await downloads.setDownloadTitleFirst(titleFirst);
              if (sheetContext.mounted) Navigator.of(sheetContext).pop();
              if (mounted) setState(() {});
            },
          );
        }

        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '下载文件名格式',
                    style: Theme.of(sheetContext).textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w900),
                  ),
                ),
              ),
              option(false, '歌手 - 歌曲名', '周杰伦-晴天[高品]-KG_HASH.mp3'),
              option(true, '歌曲名 - 歌手', '晴天-周杰伦[高品]-KG_HASH.mp3'),
              const SizedBox(height: 12),
            ],
          ),
        );
      },
    );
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
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900),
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
            if (widget.downloads != null) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainer,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.drive_file_rename_outline_rounded,
                      size: 22,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '下载文件名格式',
                            style: Theme.of(context).textTheme.bodyLarge
                                ?.copyWith(fontWeight: FontWeight.w600),
                          ),
                          Text(
                            widget.downloads!.downloadTitleFirst
                                ? '歌曲名 - 歌手'
                                : '歌手 - 歌曲名',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurfaceVariant,
                                ),
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: () => _selectFileNameOrder(context),
                      child: const Text('修改'),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: Theme.of(
                  context,
                ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.folder_outlined,
                        size: 20,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '下载存储目录',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const Spacer(),
                      if (_customDownloadDir != null)
                        TextButton(
                          onPressed: () async {
                            await _changeDownloadDir(null);
                          },
                          child: const Text(
                            '恢复默认',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      TextButton(
                        onPressed: () async {
                          final selected = await PlatformFileDialog.pickDirectory(
                            dialogTitle: '选择下载目录',
                          );
                          if (selected != null && selected.isNotEmpty) {
                            await _changeDownloadDir(selected);
                          }
                        },
                        child: const Text(
                          '更改目录',
                          style: TextStyle(fontSize: 12),
                        ),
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
              onClear:
                  widget.downloads != null &&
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
                  Icon(
                    Icons.rule_rounded,
                    size: 22,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '播放缓存上限',
                          style: Theme.of(context).textTheme.bodyLarge
                              ?.copyWith(fontWeight: FontWeight.w600),
                        ),
                        Text(
                          _formatLimit(widget.downloads?.playCacheLimit),
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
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
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: colorScheme.primary.withValues(alpha: .10),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, size: 19, color: colorScheme.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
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
              child: Text('清理', style: TextStyle(color: colorScheme.error)),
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
        SettingsTile(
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
