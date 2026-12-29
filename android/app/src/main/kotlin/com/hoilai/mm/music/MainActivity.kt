package com.hoilai.mm.music

import android.content.Intent
import android.os.Build
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : AudioServiceActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // 所有平台通道挂载到共享 FlutterEngine 生命周期，避免 Activity 销毁或重建时
        // 误拆后台播放通道或覆盖新 Activity 的处理器。
        if (!flutterEngine.plugins.has(KaMusicEnginePlugin::class.java)) {
            flutterEngine.plugins.add(KaMusicEnginePlugin())
        }

        // 车机全屏歌词：原生 PlatformView（酷我式 clipRect+drawText、HWUI 局部栅格），
        // 替换 flutter_lyric 的整层重栅格，让出 GPU 给并发浮窗视频。
        flutterEngine.platformViewsController?.registry?.registerViewFactory(
            CarLyricPlatformViewFactory.VIEW_TYPE,
            CarLyricPlatformViewFactory(flutterEngine.dartExecutor.binaryMessenger)
        )

        // 全原生车机播放器桥接：双向 channel，Dart 调 open 拉起 CarPlayerActivity，
        // 传输事件经 ka.car_player/flutter 回传 Dart。
        CarPlayerBridge.init(this, flutterEngine.dartExecutor.binaryMessenger)
    }

    override fun onResume() {
        super.onResume()
        AudioServiceListenerGuard.ensureListenerBound("activity_resumed")
        requestHighestRefreshRate()
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (hasFocus) requestHighestRefreshRate()
    }

    @Suppress("DEPRECATION") // WindowManager.defaultDisplay is needed below API 30.
    private fun requestHighestRefreshRate() {
        val currentDisplay = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            display ?: return
        } else {
            windowManager.defaultDisplay
        }
        val activeMode = currentDisplay.mode
        // Only request a refresh-rate change; keep the user's current resolution.
        val matchingModes = currentDisplay.supportedModes.filter {
            it.physicalWidth == activeMode.physicalWidth &&
                it.physicalHeight == activeMode.physicalHeight
        }
        val fastestMode = matchingModes.maxByOrNull { it.refreshRate }
        val preferredModeId = if (
            fastestMode != null && matchingModes.any { it.refreshRate < fastestMode.refreshRate }
        ) {
            if (activeMode.refreshRate == fastestMode.refreshRate) activeMode.modeId
            else fastestMode.modeId
        } else {
            0 // No higher rate to request; let Android choose the mode.
        }
        val attributes = window.attributes
        if (attributes.preferredDisplayModeId != preferredModeId) {
            attributes.preferredDisplayModeId = preferredModeId
            window.attributes = attributes
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
    }
}
