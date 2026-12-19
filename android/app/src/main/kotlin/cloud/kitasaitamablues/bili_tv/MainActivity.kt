package cloud.kitasaitamablues.bili_tv

import android.content.Context
import android.content.pm.ActivityInfo
import android.graphics.drawable.ColorDrawable
import android.media.MediaCodecInfo
import android.media.MediaCodecList
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.view.Display
import android.view.View
import android.view.ViewGroup
import android.view.WindowInsets
import android.view.inputmethod.InputMethodManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.android.FlutterView
import io.flutter.embedding.android.TransparencyMode
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val IME_CHANNEL = "cloud.kitasaitamablues.bili_tv/ime"
    private val DISPLAY_CHANNEL = "cloud.kitasaitamablues.bili_tv/display"
    private val CODEC_CHANNEL = "cloud.kitasaitamablues.bili_tv/codec"
    private val MEDIA3_PLAYER_CHANNEL = "cloud.kitasaitamablues.bili_tv/media3_player"
    private val MEDIA3_EVENT_CHANNEL = "cloud.kitasaitamablues.bili_tv/media3_events"
    private val LIFECYCLE_CHANNEL = "cloud.kitasaitamablues.bili_tv/lifecycle"

    private var media3PlayerManager: TvMedia3PlayerManager? = null
    private var lifecycleChannel: MethodChannel? = null
    private var inlineImeProxy: TvInlineNativeImeProxy? = null
    private val imeHandler = Handler(Looper.getMainLooper())

    private fun findFlutterView(root: View?): FlutterView? {
        if (root == null) return null
        if (root is FlutterView) return root
        if (root is ViewGroup) {
            for (i in 0 until root.childCount) {
                findFlutterView(root.getChildAt(i))?.let { return it }
            }
        }
        return null
    }

    private fun isImeVisible(view: View): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            return view.rootWindowInsets?.isVisible(WindowInsets.Type.ime()) == true
        }
        val visibleFrame = android.graphics.Rect()
        view.getWindowVisibleDisplayFrame(visibleFrame)
        val rootHeight = view.rootView.height
        return rootHeight > 0 && rootHeight - visibleFrame.bottom > rootHeight * 0.15
    }

    override fun getTransparencyMode(): TransparencyMode {
        return TransparencyMode.transparent
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // 统一深色窗口底色，避免透明 FlutterSurfaceView 在输入法弹出/窗口过渡帧露出白色底板
        window.setBackgroundDrawable(ColorDrawable(0xFF090907.toInt()))
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            window.colorMode = ActivityInfo.COLOR_MODE_HDR
        }
    }

    // 缓存硬件解码器能力，避免每次请求重复扫描系统编解码器列表
    private val hardwareVideoCapabilities = mutableMapOf<String, MutableList<MediaCodecInfo.VideoCapabilities>>()
    private var isCapabilitiesInitialized = false

    private fun initHardwareCodecCapabilities() {
        if (isCapabilitiesInitialized) return
        try {
            val codecList = MediaCodecList(MediaCodecList.REGULAR_CODECS)
            for (info in codecList.codecInfos) {
                if (info.isEncoder) continue
                val isHardware = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    info.isHardwareAccelerated
                } else {
                    val name = info.name.lowercase()
                    !name.startsWith("omx.google.") &&
                    !name.startsWith("c2.android.") &&
                    !name.contains("sw")
                }
                if (!isHardware) continue

                for (type in info.supportedTypes) {
                    if (type.startsWith("video/", ignoreCase = true)) {
                        try {
                            val caps = info.getCapabilitiesForType(type)
                            val vCaps = caps.videoCapabilities
                            if (vCaps != null) {
                                val list = hardwareVideoCapabilities.getOrPut(type.lowercase()) { mutableListOf() }
                                list.add(vCaps)
                            }
                        } catch (_: Exception) {}
                    }
                }
            }
            isCapabilitiesInitialized = true
        } catch (e: Exception) {
            e.printStackTrace()
        }
    }

    private fun isStreamSupported(mime: String, width: Int, height: Int, frameRate: Double): Boolean {
        initHardwareCodecCapabilities()
        val capsList = hardwareVideoCapabilities[mime.lowercase()] ?: return false
        if (capsList.isEmpty()) return false

        for (vCaps in capsList) {
            try {
                if (frameRate > 0.0) {
                    if (vCaps.areSizeAndRateSupported(width, height, frameRate)) {
                        return true
                    }
                } else {
                    if (vCaps.isSizeSupported(width, height)) {
                        return true
                    }
                }
            } catch (_: Exception) {}
        }
        return false
    }

    private fun getDecoderCapabilities(): Map<String, Any> {
        initHardwareCodecCapabilities()
        var maxOverallWidth = 0
        var maxOverallHeight = 0
        var maxOverallFps = 0.0
        var supports4k = false
        var supports8k = false
        var supports4k60 = false
        var supports4k120 = false
        for ((_, list) in hardwareVideoCapabilities) {
            for (vCaps in list) {
                try {
                    val w = vCaps.supportedWidths.upper
                    val h = vCaps.supportedHeights.upper
                    val fps = vCaps.supportedFrameRates.upper.toDouble()

                    if (w > maxOverallWidth) maxOverallWidth = w
                    if (h > maxOverallHeight) maxOverallHeight = h
                    if (fps > maxOverallFps) maxOverallFps = fps

                    if (vCaps.isSizeSupported(3840, 2160)) {
                        supports4k = true
                        if (vCaps.areSizeAndRateSupported(3840, 2160, 60.0)) {
                            supports4k60 = true
                        }
                        if (vCaps.areSizeAndRateSupported(3840, 2160, 120.0)) {
                            supports4k120 = true
                        }
                    }

                    if (vCaps.isSizeSupported(7680, 4320)) {
                        supports8k = true
                    }
                } catch (_: Exception) {}
            }
        }

        return mapOf(
            "maxOverallWidth" to maxOverallWidth,
            "maxOverallHeight" to maxOverallHeight,
            "maxOverallFps" to maxOverallFps,
            "supports4k" to supports4k,
            "supports8k" to supports8k,
            "supports4k60" to supports4k60,
            "supports4k120" to supports4k120
        )
    }

    private fun checkTracksSupport(tracks: List<Map<String, Any>>): List<Boolean> {
        initHardwareCodecCapabilities()
        val results = mutableListOf<Boolean>()
        for (track in tracks) {
            val mime = track["mime"] as? String ?: ""
            val width = (track["width"] as? Number)?.toInt() ?: 0
            val height = (track["height"] as? Number)?.toInt() ?: 0
            val fps = (track["frameRate"] as? Number)?.toDouble() ?: 0.0

            if (width <= 0 || height <= 0) {
                results.add(true)
                continue
            }

            val supported = isStreamSupported(mime, width, height, fps)
            results.add(supported)
        }
        return results
    }

    override fun onPostCreate(savedInstanceState: Bundle?) {
        super.onPostCreate(savedInstanceState)
        media3PlayerManager?.attachToActivity()
        inlineImeProxy?.preAttach()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // 1. 输入法软键盘通道
        val imeChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, IME_CHANNEL)
        inlineImeProxy?.dispose()
        inlineImeProxy = TvInlineNativeImeProxy(
            activity = this,
            onTextChanged = { text ->
                imeChannel.invokeMethod("onInlineTextChanged", text)
            },
            onSubmit = { text ->
                imeChannel.invokeMethod("onInlineSubmit", text)
            },
            onExit = { direction ->
                imeChannel.invokeMethod("onInlineExit", direction)
            },
        )
        imeChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "startInlineIme" -> {
                    val initialText = call.argument<String>("initialText").orEmpty()
                    val started = inlineImeProxy?.start(initialText) == true
                    result.success(started)
                }
                "stopInlineIme" -> {
                    inlineImeProxy?.stop()
                    result.success(true)
                }
                "showIme" -> {
                    imeHandler.removeCallbacksAndMessages(null)
                    imeHandler.postDelayed({
                        val imm = getSystemService(Context.INPUT_METHOD_SERVICE) as? InputMethodManager
                        if (imm == null) {
                            result.success(false)
                            return@postDelayed
                        }

                        val contentRoot = findViewById<View>(android.R.id.content)
                        val view: View = findFlutterView(contentRoot) ?: currentFocus ?: window.decorView
                        if (!view.hasFocus() && view.isFocusable) {
                            view.requestFocus()
                        }

                        var replied = false
                        fun replyOnce(visible: Boolean) {
                            if (replied) return
                            replied = true
                            result.success(visible)
                        }

                        if (!imm.isActive(view)) {
                            imm.restartInput(view)
                        }
                        val firstAccepted = imm.showSoftInput(view, InputMethodManager.SHOW_FORCED)
                        android.util.Log.i(
                            "TvImeBridge",
                            "showIme target=${view.javaClass.simpleName} focused=${view.hasFocus()} " +
                                "active=${imm.isActive(view)} accepted=$firstAccepted visible=${isImeVisible(view)}"
                        )

                        fun pollVisibility(remainingAttempts: Int) {
                            if (isFinishing || isDestroyed) {
                                replyOnce(false)
                                return
                            }
                            if (isImeVisible(view)) {
                                android.util.Log.i("TvImeBridge", "showIme visible after polling")
                                replyOnce(true)
                                return
                            }
                            if (remainingAttempts <= 0) {
                                android.util.Log.w(
                                    "TvImeBridge",
                                    "showIme timed out target=${view.javaClass.simpleName} " +
                                        "focused=${view.hasFocus()} active=${imm.isActive(view)}"
                                )
                                replyOnce(false)
                                return
                            }
                            // Re-issue SHOW_FORCED once midway for slow-starting TV IMEs (e.g. Sogou TV ~1.5s)
                            if (remainingAttempts == 12) {
                                if (!view.hasFocus() && view.isFocusable) {
                                    view.requestFocus()
                                }
                                if (!imm.isActive(view)) {
                                    imm.restartInput(view)
                                }
                                imm.showSoftInput(view, InputMethodManager.SHOW_FORCED)
                            }
                            imeHandler.postDelayed(
                                { pollVisibility(remainingAttempts - 1) },
                                120
                            )
                        }

                        imeHandler.postDelayed({ pollVisibility(18) }, 120)
                    }, 120)
                }
                "hideIme" -> {
                    imeHandler.removeCallbacksAndMessages(null)
                    val imm = getSystemService(Context.INPUT_METHOD_SERVICE) as? InputMethodManager
                    val contentRoot = findViewById<View>(android.R.id.content)
                    val view: View = findFlutterView(contentRoot) ?: currentFocus ?: window.decorView
                    if (imm == null) {
                        result.success(false)
                    } else {
                        val hidden = imm.hideSoftInputFromWindow(view.windowToken, 0)
                        result.success(hidden || !isImeVisible(view))
                    }
                }
                "openImeDiagnostics" -> {
                    try {
                        startActivity(
                            android.content.Intent(
                                this,
                                ImeDiagnosticsActivity::class.java
                            )
                        )
                        result.success(true)
                    } catch (error: Exception) {
                        android.util.Log.e(
                            "TvImeBridge",
                            "Unable to open native IME diagnostics",
                            error
                        )
                        result.success(false)
                    }
                }
                else -> result.notImplemented()
            }
        }

        // 2. 显示屏幕与硬件 HDR / 杜比视界能力探测通道
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, DISPLAY_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "getHdrCapabilities" -> {
                    try {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                            val display = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                                display ?: windowManager.defaultDisplay
                            } else {
                                @Suppress("DEPRECATION")
                                windowManager.defaultDisplay
                            }

                            val hdrCaps = display?.hdrCapabilities
                            val supportedTypes = hdrCaps?.supportedHdrTypes ?: intArrayOf()
                            var hasHdr10 = false
                            var hasDolbyVision = false
                            var hasHlg = false

                            for (type in supportedTypes) {
                                when (type) {
                                    Display.HdrCapabilities.HDR_TYPE_HDR10 -> hasHdr10 = true
                                    Display.HdrCapabilities.HDR_TYPE_DOLBY_VISION -> hasDolbyVision = true
                                    Display.HdrCapabilities.HDR_TYPE_HLG -> hasHlg = true
                                    4 -> { // HDR_TYPE_HDR10_PLUS (API 29+)
                                        hasHdr10 = true
                                    }
                                }
                            }

                            val maxLum = hdrCaps?.desiredMaxLuminance?.toDouble() ?: 0.0

                            result.success(
                                mapOf(
                                    "isHdrSupported" to supportedTypes.isNotEmpty(),
                                    "hasHdr10" to hasHdr10,
                                    "hasDolbyVision" to hasDolbyVision,
                                    "hasHlg" to hasHlg,
                                    "maxLuminance" to maxLum
                                )
                            )
                        } else {
                            result.success(
                                mapOf(
                                    "isHdrSupported" to false,
                                    "hasHdr10" to false,
                                    "hasDolbyVision" to false,
                                    "hasHlg" to false,
                                    "maxLuminance" to 0.0
                                )
                            )
                        }
                    } catch (e: Exception) {
                        result.success(
                            mapOf(
                                "isHdrSupported" to false,
                                "hasHdr10" to false,
                                "hasDolbyVision" to false,
                                "hasHlg" to false,
                                "maxLuminance" to 0.0
                            )
                        )
                    }
                }
                else -> result.notImplemented()
            }
        }

        // 3. 硬件视频编解码能力动态探测通道
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CODEC_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "getDecoderCapabilities" -> {
                    try {
                        result.success(getDecoderCapabilities())
                    } catch (e: Exception) {
                        result.success(
                            mapOf(
                                "maxOverallWidth" to 3840,
                                "maxOverallHeight" to 2160,
                                "maxOverallFps" to 60.0,
                                "supports4k" to true,
                                "supports8k" to false,
                                "supports4k60" to true,
                                "supports4k120" to false
                            )
                        )
                    }
                }
                "checkTracksSupport" -> {
                    try {
                        @Suppress("UNCHECKED_CAST")
                        val tracks = call.argument<List<Map<String, Any>>>("tracks") ?: emptyList()
                        result.success(checkTracksSupport(tracks))
                    } catch (e: Exception) {
                        result.error("ERROR", e.message, null)
                    }
                }
                else -> result.notImplemented()
            }
        }

        // 4. 原生 Media3 (ExoPlayer) 视频播放通道（透明 FlutterView 正下方 SurfaceView）
        val media3MethodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, MEDIA3_PLAYER_CHANNEL)
        val media3EventChannel = EventChannel(flutterEngine.dartExecutor.binaryMessenger, MEDIA3_EVENT_CHANNEL)
        media3PlayerManager?.dispose()
        media3PlayerManager = TvMedia3PlayerManager(this, media3MethodChannel, media3EventChannel)
        window.decorView.post {
            media3PlayerManager?.attachToActivity()
        }

        // 5. 应用退出生命周期兜底通知通道
        lifecycleChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, LIFECYCLE_CHANNEL)
    }

    override fun onStart() {
        super.onStart()
        media3PlayerManager?.onAppForeground()
        try {
            lifecycleChannel?.invokeMethod("onAppForeground", null)
        } catch (_: Exception) {}
    }

    override fun onStop() {
        if (!isChangingConfigurations) {
            media3PlayerManager?.onAppBackground()
            try {
                lifecycleChannel?.invokeMethod("onAppBackground", null)
            } catch (_: Exception) {}
        }
        super.onStop()
    }

    override fun onDestroy() {
        if (isFinishing || !isChangingConfigurations) {
            try {
                lifecycleChannel?.invokeMethod("onAppDestroy", null)
            } catch (_: Exception) {}
        }
        imeHandler.removeCallbacksAndMessages(null)
        inlineImeProxy?.dispose()
        inlineImeProxy = null
        lifecycleChannel = null
        media3PlayerManager?.dispose()
        media3PlayerManager = null
        super.onDestroy()
    }
}
