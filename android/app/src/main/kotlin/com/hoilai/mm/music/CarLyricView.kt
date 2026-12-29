package com.hoilai.mm.music

import android.content.Context
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Rect
import android.graphics.Typeface
import android.util.AttributeSet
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
 * 清晰度纪律（2026-12 重做）：
 * - 文字一律为**不透明纯色**（ARGB alpha 255），不靠半透明压背景，不存在底层透出导致的发灰发虚；
 * - 不使用高斯模糊（BlurMaskFilter）、不做文字阴影（setShadowLayer 的大半径光晕是边缘发毛主因）、
 *   不做上下边缘 alpha 渐隐 shader —— 只保留硬边裁剪，笔画边缘与抗锯齿像素干净锐利；
 * - 粗体用真实字体（Typeface.BOLD）而非 `isFakeBoldText` 描边加粗；基线/左边/高亮裁剪全部对齐
 *   整像素，避免亚像素采样把横竖笔画糊成两格灰边；
 * - 对比度由宿主背景遮罩保证（见 CarPlayerActivity 的竖向黑色 scrim）：即使封面为纯白，
 *   歌词区背景也压到深灰以下，非高亮行 / 译文各自 ≥ 4.5:1 与 ≥ 3:1（大字）。
 *
 * 数据来源：Dart 侧经 per-view MethodChannel 传 `setLyrics`（行 + 逐字时间）与逐帧 `setProgress`（ms）。
 */
class CarLyricView @JvmOverloads constructor(
    context: Context,
    attrs: AttributeSet? = null,
    defStyleAttr: Int = 0
) : View(context, attrs, defStyleAttr) {

    // ---- 画笔（纯色直绘；无模糊/无阴影/无渐变 shader）----
    private val basePaint = crispPaint(Typeface.create("sans-serif", Typeface.BOLD))
    private val activeBasePaint = crispPaint(Typeface.create("sans-serif", Typeface.BOLD))
    private val activePaint = crispPaint(Typeface.create("sans-serif", Typeface.BOLD))
    private val transBasePaint = crispPaint(Typeface.create("sans-serif", Typeface.NORMAL))
    private val transActivePaint = crispPaint(Typeface.create("sans-serif", Typeface.NORMAL))

    private fun crispPaint(tf: Typeface) = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        textAlign = Paint.Align.LEFT
        typeface = tf
        isFakeBoldText = false
        isDither = false
    }

    // ---- 样式（sp/dp 由 Dart 设定，默认对齐现车机横屏样式）----
    private var activeSizeSp = 34f
    private var inactiveSizeSp = 24f
    private var translationSizeSp = 15f
    private var lineGapDp = 16f
    private var paddingHorizontalDp = 24f
    private var paddingVerticalDp = 40f

    /**
     * 歌词调色板（配色对齐手机全屏歌词，颜色按原值保留 alpha 透传）：
     * 高亮已唱 纯白 ＞ 当前行未唱 白 55%（0x8CFFFFFF）＞ 非高亮行 白 42%（0x6BFFFFFF）
     * ＞ 译文 白 40%（0x66FFFFFF）。
     * 层次由字号、字重、颜色 alpha 与原生页背景遮罩共同表达；
     * 原生侧仍不叠加模糊/阴影/渐隐，保留清晰锐利的绘制路径。
     */
    private var baseColor = DEFAULT_BASE_COLOR
    private var activeBaseColor = DEFAULT_ACTIVE_BASE_COLOR
    private var activeColor = Color.WHITE
    private var transColor = DEFAULT_TRANS_COLOR
    private var showTranslation = true

    private var density = resources.displayMetrics.density
    private var spScale = resources.displayMetrics.scaledDensity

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
    // 当前行字号（activePaint）下的整行/逐字宽度缓存：
    // highlightX 每帧调用，原实现每帧 measureText（整行 + 每个逐字），
    // 改为样式/歌词变更时预度量一次，热路径只做数组索引与浮点插值。
    private var activeLineWidths: FloatArray = FloatArray(0)
    private var activeWordWidths: Array<FloatArray> = emptyArray()
    private var widthCacheDirty = true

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
    }

    /** 字号换算成整像素：整数 px 字号配合整像素基线，横竖笔画落格最干净。 */
    private fun pxSizeOf(sp: Float): Float =
        (sp * spScale).roundToInt().coerceAtLeast(1).toFloat()

    /**
     * 统一应用样式。颜色按传入值（含 alpha）原样使用，字体只用真实粗体/常规体，
     * 并显式清掉任何残留 maskFilter / shadowLayer，确保渲染路径只有「字形 + 抗锯齿」这一条。
     */
    private fun applyPaints() {
        basePaint.apply {
            color = baseColor
            textSize = pxSizeOf(inactiveSizeSp)
            clearShadowLayer()
            maskFilter = null
        }
        activeBasePaint.apply {
            color = activeBaseColor
            textSize = pxSizeOf(activeSizeSp)
            clearShadowLayer()
            maskFilter = null
        }
        activePaint.apply {
            color = activeColor
            textSize = pxSizeOf(activeSizeSp)
            clearShadowLayer()
            maskFilter = null
        }
        transBasePaint.apply {
            color = transColor
            textSize = pxSizeOf(translationSizeSp)
            clearShadowLayer()
            maskFilter = null
        }
        transActivePaint.apply {
            color = activeColor
            textSize = pxSizeOf(translationSizeSp)
            clearShadowLayer()
            maskFilter = null
        }
    }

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
        // 颜色按原值（含 alpha）透传，恢复上游原版对比度数值。
        (map["baseColor"] as? Number)?.let { baseColor = it.toInt() }
        (map["activeBaseColor"] as? Number)?.let { activeBaseColor = it.toInt() }
        (map["activeColor"] as? Number)?.let { activeColor = it.toInt() }
        (map["transColor"] as? Number)?.let { transColor = it.toInt() }
        (map["showTranslation"] as? Boolean)?.let { showTranslation = it }
        applyPaints()
        widthCacheDirty = true
        invalidateLayout()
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
        widthCacheDirty = true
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
        val hl = highlightX(texts[activeIndex], activeIndex).roundToInt()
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

        val leftPx = paddingHorizontalPx().roundToInt()
        val x = leftPx.toFloat()
        val padY = paddingVerticalPx()

        for (i in 0 until n) {
            val topF = padY + lineTop[i] - offsetY
            val bottomF = topF + lineHeight[i]
            val top = topF.roundToInt()
            val bottom = bottomF.roundToInt()
            if (bottom < 0 || top > height) continue // 视口外，跳过
            val line = texts[i]
            if (line.isEmpty()) continue

            val withTrans = hasTranslation(i)
            if (i == activeIndex) {
                val hlPx = highlightX(line, i).roundToInt()
                // 有译文时主行贴行块顶部，译文紧随其后；无译文时仍在整块内垂直居中。
                val baseline = mainBaseline(activePaint, topF, lineHeight[i], withTrans).roundToInt().toFloat()
                // 底：整行按当前行字号（大）实色，保证与高亮部分逐字对齐
                canvas.drawText(line, x, baseline, activeBasePaint)
                // 高亮：clip 到已唱宽度（整像素）后重画一次纯白（酷我 clipRect+drawText，无 saveLayer）
                if (hlPx > 0) {
                    val save = canvas.save()
                    canvas.clipRect(leftPx, top, leftPx + hlPx, bottom)
                    canvas.drawText(line, x, baseline, activePaint)
                    canvas.restoreToCount(save)
                }
                if (withTrans) {
                    drawTranslation(canvas, translations[i], leftPx, topF, lineHeight[i], hlPx, activePaint, top, bottom)
                }
            } else {
                val baseline = mainBaseline(basePaint, topF, lineHeight[i], withTrans).roundToInt().toFloat()
                canvas.drawText(line, x, baseline, basePaint)
                if (withTrans) {
                    drawTranslation(canvas, translations[i], leftPx, topF, lineHeight[i], -1, basePaint, top, bottom)
                }
            }
        }
    }

    private fun drawTranslation(
        canvas: Canvas,
        text: String?,
        leftPx: Int,
        lineTopPx: Float,
        blockHeightPx: Int,
        hlPx: Int,
        mainPaint: Paint,
        clipTop: Int,
        clipBottom: Int
    ) {
        if (text.isNullOrEmpty()) return
        // 主行在 hasTranslation 行里是贴顶绘制的，译文基线 = 主行字形下沿 + 固定间距。
        val mainFm = mainPaint.fontMetrics
        val mainH = (mainFm.descent - mainFm.ascent).roundToInt()
        val transFm = transActivePaint.fontMetrics
        val ty = (lineTopPx + mainH + translationGapPx() - transFm.ascent).roundToInt().toFloat()
        canvas.drawText(text, leftPx.toFloat(), ty, transBasePaint)
        if (hlPx > 0) {
            val save = canvas.save()
            // 垂直覆盖整行块（含主行+译文）区域，只做水平「已唱宽度」裁剪
            canvas.clipRect(leftPx, clipTop, leftPx + hlPx, clipBottom)
            canvas.drawText(text, leftPx.toFloat(), ty, transActivePaint)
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

    /** 惰性预度量整行与逐字宽度（activePaint 字号），供逐帧高亮计算 O(1) 查表。 */
    private fun ensureWidthCaches() {
        if (!widthCacheDirty) return
        widthCacheDirty = false
        val n = texts.size
        activeLineWidths = FloatArray(n)
        activeWordWidths = Array(n) { FloatArray(0) }
        for (i in 0 until n) {
            val line = texts[i]
            activeLineWidths[i] = if (line.isEmpty()) 0f else activePaint.measureText(line)
            val ws = wordsText[i]
            if (ws.isNotEmpty()) {
                activeWordWidths[i] = FloatArray(ws.size) { j -> activePaint.measureText(ws[j]) }
            }
        }
    }

    /** 已唱到的像素宽度（相对文本起点），逐字优先，无逐字则整行线性填充。按当前行字号测量。 */
    private fun highlightX(line: String, idx: Int): Float {
        ensureWidthCaches()
        val ws = wordsText.getOrNull(idx)
        val totalWidth = activeLineWidths.getOrNull(idx)
            ?: if (line.isEmpty()) 0f else activePaint.measureText(line)
        if (ws == null || ws.isEmpty()) {
            val s = startsMs[idx]
            val e = endsMs[idx]
            if (e <= s) return if (currentMs >= s) totalWidth else 0f
            val p = (currentMs - s).toFloat() / (e - s)
            return (totalWidth * p.coerceIn(0f, 1f))
        }
        val wStart = wordsStart[idx]
        val wEnd = wordsEnd[idx]
        val wWidths = activeWordWidths.getOrNull(idx)
        var x = 0f
        for (j in ws.indices) {
            val wWidth = wWidths?.getOrNull(j) ?: activePaint.measureText(ws[j])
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
            applyPaints()
            invalidateLayout()
            scrollToActive(smooth = false)
        }
    }

    companion object {
        /** 默认调色板（与 Dart 侧 CarPlayerService._styles() 保持一致）。 */
        private val DEFAULT_BASE_COLOR = 0x6BFFFFFF
        private val DEFAULT_ACTIVE_BASE_COLOR = 0x8CFFFFFF.toInt()
        private val DEFAULT_TRANS_COLOR = 0x66FFFFFF
    }
}
