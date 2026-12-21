package com.hoilai.mm.music

import android.content.Context
import android.graphics.BlurMaskFilter
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Rect
import android.graphics.Shader
import android.util.AttributeSet
import android.util.TypedValue
import android.view.MotionEvent
import android.view.View
import android.view.ViewConfiguration
import android.widget.OverScroller
import kotlin.math.abs
import kotlin.math.roundToInt

/**
 * 车机全屏歌词视图 —— 严格复刻酷我原生 [cn.kuwo.base.uilib.DrawLyricView] 的渲染纪律：
 * 纯 [android.view.View] + HWUI/Skia，卡拉OK 高亮 = `clipRect` + `drawText`（零 `saveLayer`、
 * 零离屏混合、零 dstIn），逐字推进只 `invalidate` 当前行那一小条脏矩形，让 HWUI 做
 * damage-based 局部栅格化；非播放时不申请 vsync、GPU 可 idle。
 *
 * 之所以用它替换 flutter_lyric：Flutter 只要该层脏就重栅格【整块歌词层】并把整面 buffer
 * 交给系统合成器，弱车机 GPU 上这会持续满载、饿死并发的第三方浮窗视频；原生 HWUI 只刷
 * 一小条带，与酷我同路。
 *
 * 数据来源：Dart 侧经 per-view MethodChannel 传 `setLyrics`（行 + 逐字时间）与逐帧 `setProgress`（ms）。
 *
 * 视口上下边缘的「淡入淡出」直接作用在文字画笔上：每支画笔挂一条覆盖整视图高度的
 * 纵向 LinearGradient（透明 → 原色 → 原色 → 透明），drawText 时按字形像素的 y 取 alpha，
 * 因此只有文字渐隐，没有任何矩形遮罩/离屏混合，背景与封面渐变完全不受影响。
 */
class CarLyricView @JvmOverloads constructor(
    context: Context,
    attrs: AttributeSet? = null,
    defStyleAttr: Int = 0
) : View(context, attrs, defStyleAttr) {

    // ---- 画笔（纯色直绘；边缘渐隐靠画笔自身的纵向 alpha 渐变 shader）----
    private val basePaint = antialiasPaint()       // 非当前行（暗色，小字号）
    private val activeBasePaint = antialiasPaint() // 当前行未唱部分（暗色，大字号，与高亮同尺寸对齐）
    private val activePaint = antialiasPaint()     // 当前行已唱部分（高亮，大字号）
    private val transBasePaint = antialiasPaint()
    private val transActivePaint = antialiasPaint()

    private fun antialiasPaint() = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        textAlign = Paint.Align.LEFT
    }

    // ---- 视口上下边缘淡入淡出（只淡文字，不淡窗口）----
    // 每支文字画笔挂一条覆盖整个视图高度的 LinearGradient：上带 透明→原色、
    // 下带 原色→透明，中段完全不透明。drawText 按每个字形像素的 y 取 alpha，
    // 因此文字自身逐像素渐隐；不画任何矩形、不申请离屏 layer，背景/窗口零影响。
    private var fadeCacheKey = ""
    private var fadeShaderBase: LinearGradient? = null
    private var fadeShaderActive: LinearGradient? = null
    private var fadeShaderTrans: LinearGradient? = null

    // ---- 样式（sp/dp 由 Dart 设定，默认对齐现车机横屏样式）----
    private var activeSizeSp = 34f
    private var inactiveSizeSp = 24f
    private var translationSizeSp = 15f
    private var lineGapDp = 16f
    private var paddingHorizontalDp = 24f
    private var paddingVerticalDp = 40f
    /** 非高亮行色相（仅 RGB）：实际 alpha 由 [applyPaints] 按背景亮度自适应算出。 */
    private var baseTint = Color.WHITE
    private var activeColor = Color.WHITE
    /** 译文色相（仅 RGB），alpha 同由 [applyPaints] 算出且低于非高亮主行。 */
    private var transTint = Color.WHITE
    /** 实际绘制色（= 色相 + 自适应 alpha），绘制与上下渐隐 shader 共用。 */
    private var baseColor = Color.WHITE
    private var transBaseColor = Color.WHITE
    private var showTranslation = true

    // ---- 背景自适应：非高亮行对比度 ----
    // 背景 = 模糊封面 + 竖向黑色 scrim，封面明暗差异大：原固定 0.34 白字在深色底上
    // 对比度仅约 3.0~3.1:1（勉强卡 WCAG 大字下限 3:1），浅色封面跌到约 2.2:1 几乎不可见。
    // 改为按「背景有效亮度」在区间内插值 alpha，并叠加黑色文字阴影（深底轻、亮底重）：
    //   高亮行 1.0 ＞ 当前行未唱 / 非高亮行 0.54~0.80 ＞ 译文 0.41~0.61（再叠阴影）。
    private var backdropLuma = DEFAULT_BACKDROP_LUMA

    private var density = resources.displayMetrics.density
    private var spScale = resources.displayMetrics.scaledDensity

    // ---- 非高亮行景深模糊（对应 Flutter 设置「歌词非高亮行高斯模糊」）----
    // 半径随与当前行的距离递增：step 1.4dp/行，上限 6dp，与 Dart 侧
    // blurred_lyric_view.dart 的 blurStep=1.4 / maxBlurSigma=6 对齐。
    // BlurMaskFilter 在硬件加速画布上可能被忽略，开启时本 View 切软件层保证生效；
    // 关闭时回到默认的硬件层，维持「局部脏矩形 + HWUI」的高性能路径。
    private var lyricBlurEnabled = false
    private var blurFilters: Array<BlurMaskFilter?> = emptyArray()

    private val scroller = OverScroller(context)
    private val dirty = Rect()

    // ---- 歌词数据 ----
    private var texts: Array<String> = emptyArray()
    private var translations: Array<String?> = emptyArray()
    private var startsMs: LongArray = LongArray(0)
    private var endsMs: LongArray = LongArray(0)
    private var wordsText: Array<Array<String>> = emptyArray()
    private var wordsStart: Array<LongArray> = emptyArray()
    private var wordsEnd: Array<LongArray> = emptyArray()

    // ---- 运行时布局缓存（按当前激活行字号会变，故脏标记重排）----
    private var activeIndex = -1
    private var currentMs = 0L
    // 逐字高亮上次绘制的整像素宽度：未变则不 invalidate（避免亚像素抖动触发无谓重绘）
    private var lastHighlightPx = Int.MIN_VALUE
    private var lineTop: IntArray = IntArray(0)   // 每行内容顶部相对内容起点
    private var lineHeight: IntArray = IntArray(0)
    private var contentHeight = 0
    private var lastScrolledActive = -2

    private var offsetY = 0f
    private var anchorFraction = 0.32f

    // ---- 触摸交互：点击歌词行 seek + 手动上下拖动滚动 ----
    /** 点击某行时回调其起始时间（ms），由宿主 Activity 转发给 Dart 执行 seek。 */
    var onLineSeek: ((Long) -> Unit)? = null
    /** 用户正在拖动/刚交互过，宿主可据此暂缓自动跟随滚动。 */
    var userInteracting = false
        private set

    private var downX = 0f
    private var downY = 0f
    private var lastY = 0f
    private var downTime = 0L
    private var dragging = false
    private val touchSlop = ViewConfiguration.get(context).scaledTouchSlop

    init {
        applyPaints()
        rebuildBlurFilters()
    }

    private fun rebuildBlurFilters() {
        blurFilters = Array(13) { d ->
            val radius = (1.4f * density * d).coerceAtMost(6.0f * density)
            if (radius < 0.5f) null else BlurMaskFilter(radius, BlurMaskFilter.Blur.NORMAL)
        }
    }

    private fun blurFilterFor(distance: Int): BlurMaskFilter? =
        if (!lyricBlurEnabled || distance <= 0) null
        else blurFilters.getOrNull(distance.coerceAtMost(blurFilters.lastIndex))

    override fun onTouchEvent(event: MotionEvent): Boolean {
        if (texts.isEmpty()) return false
        when (event.actionMasked) {
            MotionEvent.ACTION_DOWN -> {
                downX = event.x; downY = event.y; lastY = event.y
                downTime = System.currentTimeMillis()
                dragging = false
                userInteracting = true
                scroller.abortAnimation()
                parent?.requestDisallowInterceptTouchEvent(true)
                return true
            }
            MotionEvent.ACTION_MOVE -> {
                val dy = event.y - lastY
                lastY = event.y
                if (!dragging && abs(event.y - downY) > touchSlop) dragging = true
                if (dragging) {
                    // 手指向下 → 内容向下（offsetY 减小）；限制在内容范围内
                    val maxScroll = (contentHeight - height + paddingVerticalPx() * 2).coerceAtLeast(0f)
                    offsetY = (offsetY - dy).coerceIn(0f, maxScroll)
                    invalidate()
                }
                return true
            }
            MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> {
                val quick = System.currentTimeMillis() - downTime < 300
                val moved = abs(event.y - downY) > touchSlop || abs(event.x - downX) > touchSlop
                if (event.actionMasked == MotionEvent.ACTION_UP && quick && !moved) {
                    val idx = lineIndexAtY(event.y)
                    if (idx in texts.indices) {
                        val start = startsMs[idx]
                        currentMs = start
                        activeIndex = idx
                        invalidateLayout()
                        scrollToActive(smooth = false)
                        invalidate()
                        onLineSeek?.invoke(start)
                    }
                }
                dragging = false
                // 交互结束后延时交回自动跟随：下一次换行会自然滚回当前行
                postDelayed({ userInteracting = false }, 2500)
                return true
            }
        }
        return super.onTouchEvent(event)
    }

    /** 命中测试：给定屏幕 y 找出对应歌词行（与 onDraw 的坐标换算一致）。 */
    private fun lineIndexAtY(y: Float): Int {
        val padY = paddingVerticalPx()
        val n = texts.size
        for (i in 0 until n) {
            val top = padY + lineTop[i] - offsetY
            val bottom = top + lineHeight[i]
            if (y >= top && y <= bottom) return i
        }
        return -1
    }

    /**
     * 统一应用样式，并按背景亮度推导非高亮行的实际颜色与文字阴影：
     * - t = backdropLuma / BACKDROP_LUMA_FULL（0..1）：背景越亮越靠上限；
     * - 非高亮行 alpha = lerp(BASE_ALPHA_DARK, BASE_ALPHA_BRIGHT, t)；
     * - 译文 alpha = 非高亮行 × TRANS_ALPHA_RATIO（始终更轻，维持次级层次）；
     * - 黑色文字阴影（半径/不透明度同随 t 递增）：深色底几乎不可见、不干扰，
     *   复杂/浅色背景上给字形补暗色轮廓，补偿「透明度提升也压不住浅底」的对比缺口。
     * 高亮行 [activeColor] 保持外部下发的纯白（层次顶端），同样叠阴影保证亮底可读。
     */
    private fun applyPaints() {
        val t = (backdropLuma / BACKDROP_LUMA_FULL).coerceIn(0f, 1f)
        val baseAlpha = BASE_ALPHA_DARK + (BASE_ALPHA_BRIGHT - BASE_ALPHA_DARK) * t
        baseColor = withAlpha(baseTint, baseAlpha)
        transBaseColor = withAlpha(transTint, baseAlpha * TRANS_ALPHA_RATIO)
        val shadowAlpha = SHADOW_ALPHA_DARK + (SHADOW_ALPHA_BRIGHT - SHADOW_ALPHA_DARK) * t
        val shadowRadius =
            (SHADOW_RADIUS_DARK_DP + (SHADOW_RADIUS_BRIGHT_DP - SHADOW_RADIUS_DARK_DP) * t) * density
        val shadowDy = SHADOW_DY_DP * density
        val shadowColor = Color.argb(
            (shadowAlpha * 255f).roundToInt().coerceIn(0, 255), 0, 0, 0
        )

        basePaint.apply {
            color = baseColor
            textSize = inactiveSizeSp * spScale
            isFakeBoldText = true
            setShadowLayer(shadowRadius, 0f, shadowDy, shadowColor)
        }
        activeBasePaint.apply {
            color = baseColor
            textSize = activeSizeSp * spScale
            isFakeBoldText = true
            setShadowLayer(shadowRadius, 0f, shadowDy, shadowColor)
        }
        activePaint.apply {
            color = activeColor
            textSize = activeSizeSp * spScale
            isFakeBoldText = true
            setShadowLayer(shadowRadius, 0f, shadowDy, shadowColor)
        }
        transBasePaint.apply {
            color = transBaseColor
            textSize = translationSizeSp * spScale
            isFakeBoldText = false
            setShadowLayer(shadowRadius, 0f, shadowDy, shadowColor)
        }
        transActivePaint.apply {
            color = activeColor
            textSize = translationSizeSp * spScale
            isFakeBoldText = false
            setShadowLayer(shadowRadius, 0f, shadowDy, shadowColor)
        }
    }

    /** 给色相（RGB）套上指定 alpha，得到 ARGB 绘制色。 */
    private fun withAlpha(tint: Int, alpha: Float): Int = Color.argb(
        (alpha * 255f).roundToInt().coerceIn(0, 255),
        Color.red(tint), Color.green(tint), Color.blue(tint)
    )

    // ------------------------------------------------------------------
    //  Dart -> Native 配置入口
    // ------------------------------------------------------------------

    fun setStyles(map: Map<*, *>) {
        activeSizeSp = (map["activeSizeSp"] as? Number)?.toFloat() ?: activeSizeSp
        inactiveSizeSp = (map["inactiveSizeSp"] as? Number)?.toFloat() ?: inactiveSizeSp
        translationSizeSp = (map["translationSizeSp"] as? Number)?.toFloat() ?: translationSizeSp
        lineGapDp = (map["lineGapDp"] as? Number)?.toFloat() ?: lineGapDp
        paddingHorizontalDp = (map["paddingHorizontalDp"] as? Number)?.toFloat() ?: paddingHorizontalDp
        paddingVerticalDp = (map["paddingVerticalDp"] as? Number)?.toFloat() ?: paddingVerticalDp
        // baseColor / transColor 只取 RGB 作色相：非高亮行与译文的 alpha 由背景亮度自适应决定
        // （见 [applyPaints]），下发的 alpha 不再直接生效，避免固定低透明度在亮背景上不可读。
        (map["baseColor"] as? Number)?.let { baseTint = it.toInt() or 0xFF000000.toInt() }
        (map["activeColor"] as? Number)?.let { activeColor = it.toInt() }
        (map["transColor"] as? Number)?.let { transTint = it.toInt() or 0xFF000000.toInt() }
        (map["showTranslation"] as? Boolean)?.let { showTranslation = it }
        applyPaints()
        rebuildBlurFilters()
        invalidateLayout()
        invalidate()
    }

    /**
     * 背景有效亮度下发入口（0..1，已含黑色 scrim 的折减）：封面切换 / 回退默认背景时
     * 由宿主调用。只重算非高亮行/译文的 alpha 与文字阴影，不动字号等样式字段；
     * 差值 < 0.02 视为抖动直接忽略，避免无谓重绘。
     */
    fun setBackdropLuma(luma: Float) {
        val v = luma.coerceIn(0f, 1f)
        if (abs(v - backdropLuma) < 0.02f) return
        backdropLuma = v
        // 颜色变化会体现在 ensureFadeShaders 的缓存键（含 baseColor/transBaseColor）里，
        // 下一次 onDraw 自动重建上下渐隐 shader，这里无需额外处理。
        applyPaints()
        invalidate()
    }

    /** Flutter 设置「歌词非高亮行高斯模糊」下发入口；仅切换渲染层，不动样式与档位。 */
    fun setLyricBlurEnabled(enabled: Boolean) {
        if (lyricBlurEnabled == enabled) return
        lyricBlurEnabled = enabled
        setLayerType(if (enabled) View.LAYER_TYPE_SOFTWARE else View.LAYER_TYPE_NONE, null)
        if (enabled) {
            rebuildBlurFilters()
        } else {
            basePaint.maskFilter = null
            transBasePaint.maskFilter = null
        }
        invalidate()
    }

    fun setLyrics(lines: List<*>) {
        val n = lines.size
        texts = Array(n) { "" }
        translations = arrayOfNulls(n)
        startsMs = LongArray(n)
        endsMs = LongArray(n)
        wordsText = Array(n) { emptyArray<String>() }
        wordsStart = Array(n) { LongArray(0) }
        wordsEnd = Array(n) { LongArray(0) }

        for (i in 0 until n) {
            val m = lines[i] as? Map<*, *> ?: continue
            texts[i] = (m["text"] as? String) ?: ""
            translations[i] = (m["translation"] as? String)?.takeIf { it.isNotEmpty() }
            startsMs[i] = (m["startMs"] as? Number)?.toLong() ?: 0L
            endsMs[i] = (m["endMs"] as? Number)?.toLong() ?: startsMs[i]
            val ws = m["words"] as? List<*>
            if (ws != null && ws.isNotEmpty()) {
                wordsText[i] = Array(ws.size) { "" }
                wordsStart[i] = LongArray(ws.size)
                wordsEnd[i] = LongArray(ws.size)
                for (j in ws.indices) {
                    val wm = ws[j] as? Map<*, *> ?: continue
                    wordsText[i][j] = (wm["text"] as? String) ?: ""
                    wordsStart[i][j] = (wm["startMs"] as? Number)?.toLong() ?: 0L
                    wordsEnd[i][j] = (wm["endMs"] as? Number)?.toLong() ?: wordsStart[i][j]
                }
            }
        }
        activeIndex = -1
        lastScrolledActive = -2
        lastHighlightPx = Int.MIN_VALUE
        invalidateLayout()
        invalidate()
    }

    fun setProgress(ms: Long) {
        if (texts.isEmpty()) return
        // 缓冲/暂停时上游锚点冻结：ms 不变则逐字高亮也不会变，整次重绘都是无谓的。
        if (currentMs == ms && lastHighlightPx != Int.MIN_VALUE) return
        currentMs = ms
        val idx = findActiveIndex(ms)
        if (idx != activeIndex) {
            activeIndex = idx
            invalidateLayout()
            scrollToActive(smooth = lastScrolledActive in 0 until texts.size)
            lastScrolledActive = idx
            lastHighlightPx = Int.MIN_VALUE
        }
        if (activeIndex !in texts.indices) return
        // 逐字高亮按整像素变化才重绘：进度推进不足 1px 时画面完全一样，不必栅格化。
        val hl = highlightX(texts[activeIndex], activeIndex).toInt()
        if (hl == lastHighlightPx) return
        lastHighlightPx = hl
        // 只刷当前行那一小条脏矩形（HWUI 局部栅格化）
        val band = bandRect(activeIndex)
        if (band != null) invalidate(band) else invalidate()
    }

    // ------------------------------------------------------------------
    //  布局 / 滚动
    // ------------------------------------------------------------------

    private fun invalidateLayout() {
        val n = texts.size
        if (n == 0) {
            lineTop = IntArray(0); lineHeight = IntArray(0); contentHeight = 0
            return
        }
        lineTop = IntArray(n)
        lineHeight = IntArray(n)
        val gap = (lineGapDp * density).roundToInt()
        // 译文高度与间距必须与 drawTranslation 使用同一套字体度量/常量，
        // 否则行块高度和译文基线会各算各的，出现译文压在原歌词上。
        val transFm = transActivePaint.fontMetrics
        val transHeight = (transFm.descent - transFm.ascent).roundToInt()
        val transGap = translationGapPx()
        var y = 0
        for (i in 0 until n) {
            val paint = if (i == activeIndex) activePaint else basePaint
            val fm = paint.fontMetrics
            var h = (fm.descent - fm.ascent).roundToInt()
            if (hasTranslation(i)) {
                h += transHeight + transGap
            }
            lineHeight[i] = h
            lineTop[i] = y
            y += h + gap
        }
        contentHeight = y
    }

    private fun scrollToActive(smooth: Boolean) {
        if (activeIndex !in texts.indices) return
        val anchor = lineTop[activeIndex] - height * anchorFraction
        val maxScroll = (contentHeight - height + paddingVerticalPx() * 2).coerceAtLeast(0f)
        val target = anchor.coerceIn(0f, maxScroll).roundToInt()
        val cur = offsetY.roundToInt()
        if (!smooth || abs(target - cur) > height) {
            offsetY = target.toFloat()
            scroller.abortAnimation()
            return
        }
        val dy = target - cur
        if (dy != 0) {
            scroller.startScroll(0, cur, 0, dy, 380)
            postInvalidateOnAnimation()
        }
    }

    override fun computeScroll() {
        if (scroller.computeScrollOffset()) {
            offsetY = scroller.currY.toFloat()
            postInvalidateOnAnimation()
        }
    }

    private fun paddingVerticalPx() = paddingVerticalDp * density
    private fun paddingHorizontalPx() = paddingHorizontalDp * density

    /**
     * 上下渐隐带高度：不小于上/下内边距（保证静止时首行/末行完整可读），
     * 字号放大档位下随正文字号一同变高，避免渐隐过陡。
     */
    private fun fadeBandPx(): Float =
        maxOf(paddingVerticalPx(), activePaint.textSize * 0.6f)

    /** 主行与译文之间的固定间距（dp），布局与绘制共用，避免两套公式漂移。 */
    private fun translationGapPx() = (6f * density).roundToInt()

    /** 该行是否需要绘制译文（数据非空且当前开启译文）。 */
    private fun hasTranslation(index: Int): Boolean =
        showTranslation && !translations.getOrNull(index).isNullOrEmpty()

    private fun bandRect(idx: Int): Rect? {
        if (idx !in texts.indices) return null
        val top = (paddingVerticalPx() + lineTop[idx] - offsetY).roundToInt()
        val bottom = top + lineHeight[idx]
        if (bottom < 0 || top > height) return null
        val pad = (4 * density).roundToInt()
        return Rect(0, top - pad, width, (bottom + pad).coerceAtMost(height + pad))
    }

    // ------------------------------------------------------------------
    //  绘制
    // ------------------------------------------------------------------

    override fun onDraw(canvas: Canvas) {
        super.onDraw(canvas)
        val n = texts.size
        if (n == 0) return
        if (lineTop.size != n) invalidateLayout()

        ensureFadeShaders()
        val padX = paddingHorizontalPx()
        val padY = paddingVerticalPx()

        for (i in 0 until n) {
            val top = padY + lineTop[i] - offsetY
            val bottom = top + lineHeight[i]
            if (bottom < 0 || top > height) continue // 视口外，跳过
            val line = texts[i]
            if (line.isEmpty()) continue

            val withTrans = hasTranslation(i)
            if (i == activeIndex) {
                val hl = highlightX(line, i)
                // 有译文时主行贴行块顶部，译文紧随其后；无译文时仍在整块内垂直居中。
                val baseline = mainBaseline(activePaint, top, lineHeight[i], withTrans)
                // 底：整行按当前行字号（大）暗色，保证与高亮部分逐字对齐
                canvas.drawText(line, padX, baseline, activeBasePaint)
                // 高亮：clip 到已唱宽度后重画一次亮色（酷我 clipRect+drawText，无 saveLayer）
                if (hl > 0f) {
                    val save = canvas.save()
                    canvas.clipRect(padX, top, padX + hl, bottom)
                    canvas.drawText(line, padX, baseline, activePaint)
                    canvas.restoreToCount(save)
                }
                if (withTrans) drawTranslation(canvas, translations[i], padX, top, lineHeight[i], hl, activePaint)
            } else {
                // 非当前行：按距离递增的景深模糊（开关关闭时 filter 为 null，零开销）
                val filter = blurFilterFor(abs(i - activeIndex))
                basePaint.maskFilter = filter
                transBasePaint.maskFilter = filter
                canvas.drawText(line, padX, mainBaseline(basePaint, top, lineHeight[i], withTrans), basePaint)
                if (withTrans) drawTranslation(canvas, translations[i], padX, top, lineHeight[i], -1f, basePaint)
            }
        }
    }

    /**
     * 给每支文字画笔装配「上下边缘透明、中间原色」的纵向渐变 shader。
     * 渐变只改 alpha（RGB 保持原色，避免透明端出现黑边），缓存键含视图高度、
     * 渐隐带宽度与三种文字颜色，任何一项变化才重建。
     */
    private fun ensureFadeShaders() {
        val band = fadeBandPx()
        val h = height
        val key = "$h|$band|${baseColor}|${activeColor}|${transBaseColor}"
        if (key == fadeCacheKey) return
        fadeCacheKey = key
        if (band <= 0f || band * 2f >= h) {
            fadeShaderBase = null
            fadeShaderActive = null
            fadeShaderTrans = null
        } else {
            val bh = h.toFloat()
            fun gradientFor(color: Int): LinearGradient {
                val transparent = Color.argb(0, Color.red(color), Color.green(color), Color.blue(color))
                return LinearGradient(
                    0f, 0f, 0f, bh,
                    intArrayOf(transparent, color, color, transparent),
                    floatArrayOf(0f, band / bh, 1f - band / bh, 1f),
                    Shader.TileMode.CLAMP
                )
            }
            fadeShaderBase = gradientFor(baseColor)
            fadeShaderActive = gradientFor(activeColor)
            fadeShaderTrans = gradientFor(transBaseColor)
        }
        basePaint.shader = fadeShaderBase
        activeBasePaint.shader = fadeShaderBase
        activePaint.shader = fadeShaderActive
        transBasePaint.shader = fadeShaderTrans
        transActivePaint.shader = fadeShaderActive
    }

    private fun drawTranslation(
        canvas: Canvas, text: String?, padX: Float, lineTopPx: Float, blockHeight: Int, hl: Float, mainPaint: Paint
    ) {
        if (text.isNullOrEmpty()) return
        // 主行在 hasTranslation 行里是贴顶绘制的，译文基线 = 主行字形下沿 + 固定间距。
        val mainFm = mainPaint.fontMetrics
        val mainH = (mainFm.descent - mainFm.ascent).roundToInt()
        val transFm = transActivePaint.fontMetrics
        val ty = lineTopPx + mainH + translationGapPx() - transFm.ascent
        canvas.drawText(text, padX, ty, transBasePaint)
        if (hl > 0f) {
            val save = canvas.save()
            // 垂直覆盖整行块（含主行+译文）区域，只做水平"已唱宽度"裁剪
            canvas.clipRect(padX, lineTopPx, padX + hl, lineTopPx + blockHeight)
            canvas.drawText(text, padX, ty, transActivePaint)
            canvas.restoreToCount(save)
        }
    }

    /** 让文字在该行块内垂直居中后的基线 y。 */
    private fun baselineIn(paint: Paint, top: Float, blockHeight: Int): Float {
        val fm = paint.fontMetrics
        val textH = fm.descent - fm.ascent
        val centerY = top + blockHeight / 2f
        return centerY - textH / 2f - fm.ascent
    }

    /**
     * 主行基线。带译文的行块 = 主行 + 间距 + 译文，主行必须贴顶，
     * 才能给下方译文留出空间；若继续按整块居中，主行会下移约半个译文块，
     * 与译文重叠。无译文的行维持原来的居中视觉。
     */
    private fun mainBaseline(
        paint: Paint,
        top: Float,
        blockHeight: Int,
        withTranslation: Boolean
    ): Float {
        if (!withTranslation) return baselineIn(paint, top, blockHeight)
        return top - paint.fontMetrics.ascent
    }

    /** 已唱到的像素宽度（相对文本起点），逐字优先，无逐字则整行线性填充。按当前行字号测量。 */
    private fun highlightX(line: String, idx: Int): Float {
        val ws = wordsText.getOrNull(idx)
        val totalWidth = activePaint.measureText(line)
        if (ws == null || ws.isEmpty()) {
            val s = startsMs[idx]
            val e = endsMs[idx]
            if (e <= s) return if (currentMs >= s) totalWidth else 0f
            val p = (currentMs - s).toFloat() / (e - s)
            return (totalWidth * p.coerceIn(0f, 1f))
        }
        val wStart = wordsStart[idx]
        val wEnd = wordsEnd[idx]
        var x = 0f
        for (j in ws.indices) {
            val w = ws[j]
            val wWidth = activePaint.measureText(w)
            val s = wStart[j]
            val e = wEnd[j].let { if (it <= s) s + 1 else it }
            if (currentMs >= e) {
                x += wWidth
            } else if (currentMs <= s) {
                return x
            } else {
                val p = (currentMs - s).toFloat() / (e - s)
                return x + wWidth * p.coerceIn(0f, 1f)
            }
        }
        return x.coerceAtMost(totalWidth)
    }

    private fun findActiveIndex(ms: Long): Int {
        val n = texts.size
        if (n == 0) return -1
        var idx = -1
        var lo = 0
        var hi = n - 1
        while (lo <= hi) {
            val mid = (lo + hi) ushr 1
            if (ms >= startsMs[mid]) {
                idx = mid
                lo = mid + 1
            } else {
                hi = mid - 1
            }
        }
        return idx
    }

    override fun onSizeChanged(w: Int, h: Int, oldw: Int, oldh: Int) {
        super.onSizeChanged(w, h, oldw, oldh)
        density = resources.displayMetrics.density
        spScale = resources.displayMetrics.scaledDensity
        if (texts.isNotEmpty()) {
            invalidateLayout()
            scrollToActive(smooth = false)
        }
    }

    companion object {
        /** 未收到背景亮度时（如 Flutter 内嵌 PlatformView 路线）的折中默认：略偏暗。 */
        const val DEFAULT_BACKDROP_LUMA = 0.18f

        /** 有效背景亮度达到该值即视为极亮背景，非高亮行取上限。 */
        private const val BACKDROP_LUMA_FULL = 0.35f

        // 非高亮行 alpha 区间（深色背景 → 极亮背景）。
        // 深色底 0.54 时白字对比约 6.5:1（远超 WCAG AA 4.5:1，原 0.34 仅约 3.0:1）；
        // 上限 0.80 保住与高亮行 1.0 纯白的层次差，又尽量让浅底更实
        // （中灰封面约 6.8:1、白封面中段约 5.0:1；顶部 scrim 最薄处再靠阴影补暗轮廓）。
        private const val BASE_ALPHA_DARK = 0.54f
        private const val BASE_ALPHA_BRIGHT = 0.80f

        /** 译文相对非高亮主行的层次比：始终更轻，不抢主行。 */
        private const val TRANS_ALPHA_RATIO = 0.76f

        // 黑色文字阴影：深色底轻量（几乎不打扰），亮/复杂底加权（给字形补暗轮廓）。
        private const val SHADOW_ALPHA_DARK = 0.24f
        private const val SHADOW_ALPHA_BRIGHT = 0.72f
        private const val SHADOW_RADIUS_DARK_DP = 1.2f
        private const val SHADOW_RADIUS_BRIGHT_DP = 3.6f
        private const val SHADOW_DY_DP = 0.8f
    }
}
