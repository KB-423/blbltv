package cloud.kitasaitamablues.bili_tv

import android.app.Activity
import android.graphics.Color
import android.os.Handler
import android.os.Looper
import android.util.Log
import android.view.Gravity
import android.view.SurfaceHolder
import android.view.SurfaceView
import android.view.View
import android.view.ViewGroup
import android.widget.FrameLayout
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.lang.reflect.Method
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

/**
 * Android 原生 HDR SurfaceView 管理器。
 *
 * 位于透明 FlutterView 下层，仅在播放 HDR10 / HLG / 杜比视界内容时激活显示。
 * 通过 MediaKitAndroidHelper.newGlobalObjectRef(surface) 将原生 Surface 指针 (--wid)
 * 透传给 libmpv，配合 vo=mediacodec_embed 实现 MediaCodec 10-bit HDR 硬件零拷贝直通送显。
 */
class TvHdrVideoSurfaceManager(
    private val activity: Activity,
    private val channel: MethodChannel
) : SurfaceHolder.Callback, MethodChannel.MethodCallHandler {

    companion object {
        private const val TAG = "TvHdrVideoSurface"
        private const val WID_RELEASE_DELAY_MS = 5000L

        private val newGlobalObjectRefMethod: Method? by lazy {
            try {
                val clazz = Class.forName("com.alexmercerind.mediakitandroidhelper.MediaKitAndroidHelper")
                clazz.getDeclaredMethod("newGlobalObjectRef", Any::class.java).apply {
                    isAccessible = true
                }
            } catch (e: Throwable) {
                Log.e(TAG, "Failed to reflect MediaKitAndroidHelper.newGlobalObjectRef", e)
                null
            }
        }

        private val deleteGlobalObjectRefMethod: Method? by lazy {
            try {
                val clazz = Class.forName("com.alexmercerind.mediakitandroidhelper.MediaKitAndroidHelper")
                clazz.getDeclaredMethod("deleteGlobalObjectRef", Long::class.javaPrimitiveType).apply {
                    isAccessible = true
                }
            } catch (e: Throwable) {
                Log.e(TAG, "Failed to reflect MediaKitAndroidHelper.deleteGlobalObjectRef", e)
                null
            }
        }
    }

    private val mainHandler = Handler(Looper.getMainLooper())
    private val containerLayout: FrameLayout = FrameLayout(activity).apply {
        setBackgroundColor(Color.BLACK)
        visibility = View.GONE
        isFocusable = false
        isFocusableInTouchMode = false
    }

    private val surfaceView: SurfaceView = SurfaceView(activity).apply {
        isFocusable = false
        isFocusableInTouchMode = false
        holder.addCallback(this@TvHdrVideoSurfaceManager)
    }

    private var currentWid: Long = 0L
    private var surfaceWidth: Int = 0
    private var surfaceHeight: Int = 0
    private var videoWidth: Int = 0
    private var videoHeight: Int = 0
    private var fitMode: String = "contain"
    private var isVisible: Boolean = false
    private var isAttached: Boolean = false

    init {
        val lp = FrameLayout.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT,
            ViewGroup.LayoutParams.MATCH_PARENT,
            Gravity.CENTER
        )
        containerLayout.addView(surfaceView, lp)
        containerLayout.addOnLayoutChangeListener { _, _, _, _, _, _, _, _, _ ->
            if (isVisible && videoWidth > 0 && videoHeight > 0) {
                updateSurfaceLayout()
            }
        }
        channel.setMethodCallHandler(this)
    }

    /**
     * 将原生视频容器插入 Activity 根布局最底层（FlutterView 正下方）。
     */
    fun attachToActivity() {
        val contentView = activity.findViewById<ViewGroup>(android.R.id.content) ?: return
        if (containerLayout.parent == contentView) return
        (containerLayout.parent as? ViewGroup)?.removeView(containerLayout)
        val lp = FrameLayout.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT,
            ViewGroup.LayoutParams.MATCH_PARENT
        )
        contentView.addView(containerLayout, 0, lp)
        isAttached = true
        Log.i(TAG, "attachToActivity: attached behind FlutterView (children=${contentView.childCount})")
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "setVisible" -> {
                val visible = call.argument<Boolean>("visible") ?: false
                setVisible(visible)
                result.success(true)
            }
            "setVideoSize" -> {
                val w = call.argument<Int>("width") ?: 0
                val h = call.argument<Int>("height") ?: 0
                val fit = call.argument<String>("fitMode") ?: "contain"
                setVideoSize(w, h, fit)
                result.success(true)
            }
            "getSurfaceInfo" -> {
                result.success(
                    mapOf(
                        "wid" to currentWid,
                        "width" to surfaceWidth,
                        "height" to surfaceHeight,
                        "isVisible" to isVisible
                    )
                )
            }
            else -> result.notImplemented()
        }
    }

    private fun setVisible(visible: Boolean) {
        mainHandler.post {
            if (!isAttached) {
                attachToActivity()
            }
            if (isVisible == visible) return@post
            isVisible = visible
            Log.i(TAG, "setVisible: $visible")
            containerLayout.visibility = if (visible) View.VISIBLE else View.GONE
            if (visible && videoWidth > 0 && videoHeight > 0) {
                updateSurfaceLayout()
            }
        }
    }

    private fun setVideoSize(width: Int, height: Int, fit: String) {
        mainHandler.post {
            videoWidth = width
            videoHeight = height
            fitMode = fit
            updateSurfaceLayout()
        }
    }

    private fun updateSurfaceLayout() {
        val cw = containerLayout.width
        val ch = containerLayout.height
        if (cw <= 0 || ch <= 0 || videoWidth <= 0 || videoHeight <= 0) {
            val lp = surfaceView.layoutParams as? FrameLayout.LayoutParams ?: return
            if (lp.width != ViewGroup.LayoutParams.MATCH_PARENT ||
                lp.height != ViewGroup.LayoutParams.MATCH_PARENT
            ) {
                lp.width = ViewGroup.LayoutParams.MATCH_PARENT
                lp.height = ViewGroup.LayoutParams.MATCH_PARENT
                lp.gravity = Gravity.CENTER
                surfaceView.layoutParams = lp
            }
            return
        }

        val scaleX = cw.toDouble() / videoWidth.toDouble()
        val scaleY = ch.toDouble() / videoHeight.toDouble()
        val scale = if (fitMode == "cover") max(scaleX, scaleY) else min(scaleX, scaleY)

        val targetW = (videoWidth * scale).roundToInt().coerceAtLeast(1)
        val targetH = (videoHeight * scale).roundToInt().coerceAtLeast(1)

        val lp = surfaceView.layoutParams as? FrameLayout.LayoutParams ?: return
        if (lp.width != targetW || lp.height != targetH) {
            lp.width = targetW
            lp.height = targetH
            lp.gravity = Gravity.CENTER
            surfaceView.layoutParams = lp
        }
    }

    override fun surfaceCreated(holder: SurfaceHolder) {
        val surface = holder.surface
        if (surface == null || !surface.isValid) return
        val newWid = createGlobalRef(surface)
        if (newWid != 0L) {
            val oldWid = currentWid
            currentWid = newWid
            if (oldWid != 0L && oldWid != newWid) {
                scheduleDeleteGlobalRef(oldWid)
            }
            val frame = holder.surfaceFrame
            surfaceWidth = frame.width()
            surfaceHeight = frame.height()
            notifySurfaceAvailable()
        }
    }

    override fun surfaceChanged(holder: SurfaceHolder, format: Int, width: Int, height: Int) {
        surfaceWidth = width
        surfaceHeight = height
        if (currentWid == 0L && holder.surface != null && holder.surface.isValid) {
            currentWid = createGlobalRef(holder.surface)
        }
        if (currentWid != 0L) {
            notifySurfaceAvailable()
        }
    }

    override fun surfaceDestroyed(holder: SurfaceHolder) {
        val widToRelease = currentWid
        currentWid = 0L
        surfaceWidth = 0
        surfaceHeight = 0
        mainHandler.post {
            channel.invokeMethod("onSurfaceDestroyed", null)
        }
        if (widToRelease != 0L) {
            scheduleDeleteGlobalRef(widToRelease)
        }
    }

    private fun notifySurfaceAvailable() {
        val wid = currentWid
        val w = surfaceWidth
        val h = surfaceHeight
        mainHandler.post {
            channel.invokeMethod(
                "onSurfaceAvailable",
                mapOf(
                    "wid" to wid,
                    "width" to w,
                    "height" to h
                )
            )
        }
    }

    private fun createGlobalRef(obj: Any): Long {
        return try {
            (newGlobalObjectRefMethod?.invoke(null, obj) as? Long) ?: 0L
        } catch (e: Throwable) {
            Log.e(TAG, "createGlobalRef failed", e)
            0L
        }
    }

    private fun scheduleDeleteGlobalRef(ref: Long) {
        mainHandler.postDelayed({
            try {
                deleteGlobalObjectRefMethod?.invoke(null, ref)
            } catch (e: Throwable) {
                Log.e(TAG, "deleteGlobalRef failed", e)
            }
        }, WID_RELEASE_DELAY_MS)
    }

    fun dispose() {
        channel.setMethodCallHandler(null)
        surfaceView.holder.removeCallback(this)
        if (currentWid != 0L) {
            scheduleDeleteGlobalRef(currentWid)
            currentWid = 0L
        }
        if (isAttached) {
            (containerLayout.parent as? ViewGroup)?.removeView(containerLayout)
            isAttached = false
        }
    }
}
