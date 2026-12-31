package cloud.kitasaitamablues.bili_tv

import android.app.Activity
import android.graphics.Color
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.util.Log
import android.view.Gravity
import android.view.SurfaceHolder
import android.view.SurfaceView
import android.view.TextureView
import android.view.View
import android.view.ViewGroup
import android.view.WindowManager
import android.widget.FrameLayout
import androidx.media3.common.AudioAttributes
import androidx.media3.common.C
import androidx.media3.common.Format
import androidx.media3.common.MediaItem
import androidx.media3.common.PlaybackException
import androidx.media3.common.Player
import androidx.media3.common.VideoSize
import androidx.media3.common.util.UnstableApi
import androidx.media3.datasource.DefaultDataSource
import androidx.media3.datasource.DefaultHttpDataSource
import androidx.media3.exoplayer.DefaultLoadControl
import androidx.media3.exoplayer.DefaultRenderersFactory
import androidx.media3.exoplayer.DecoderCounters
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.exoplayer.SeekParameters
import androidx.media3.exoplayer.analytics.AnalyticsListener
import androidx.media3.exoplayer.source.DefaultMediaSourceFactory
import androidx.media3.exoplayer.source.LoadEventInfo
import androidx.media3.exoplayer.source.MediaLoadData
import androidx.media3.exoplayer.source.MergingMediaSource
import androidx.media3.exoplayer.trackselection.DefaultTrackSelector
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

/**
 * Android 原生 Media3 (ExoPlayer) 单例播放内核管理器。
 *
 * 架构特性：
 * - 挂载于透明 FlutterView 正下方的原生 SurfaceView，天然支持 10-bit HDR / Dolby Vision 零拷贝直通；
 * - 使用 MergingMediaSource 原生合并 B 站分离 DASH 音视频流；
 * - 集成网络唤醒锁 (C.WAKE_MODE_NETWORK) 与屏幕常亮 (FLAG_KEEP_SCREEN_ON)；
 * - 与 Activity 前后台生命周期 (onStart/onStop) 同步，切回前台自动重绑 Surface 并从断点续播，杜绝黑屏。
 */
@UnstableApi
class TvMedia3PlayerManager(
    private val activity: Activity,
    private val methodChannel: MethodChannel,
    private val eventChannel: EventChannel
) : MethodChannel.MethodCallHandler, EventChannel.StreamHandler, SurfaceHolder.Callback {

    companion object {
        private const val TAG = "TvMedia3Player"
        private const val TICK_INTERVAL_MS = 250L

        internal fun isStandardSurfaceViewResolution(width: Int, height: Int): Boolean {
            return (width == 3840 && height == 2160) ||
                (width == 2560 && height == 1440) ||
                (width == 1920 && height == 1080) ||
                (width == 1280 && height == 720) ||
                (width == 640 && height == 480) ||
                (width == 640 && height == 360)
        }

        internal fun shouldUseTextureView(width: Int, height: Int, useHdr: Boolean): Boolean {
            if (useHdr) return false
            if (width <= 0 || height <= 0) return false
            return !isStandardSurfaceViewResolution(width, height)
        }
    }

    private data class MountParams(
        val epoch: Int,
        val videoUrl: String,
        val audioUrl: String?,
        val videoFallbackUrls: List<String>,
        val audioFallbackUrls: List<String>,
        val headers: Map<String, String>,
        val startPositionMs: Long,
        val autoPlay: Boolean,
        val isLive: Boolean,
        val volume: Double,
        val rate: Double,
        val fit: String,
        val hintWidth: Int,
        val hintHeight: Int,
        val useHdr: Boolean
    )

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
        holder.addCallback(this@TvMedia3PlayerManager)
    }

    private val textureView: TextureView = TextureView(activity).apply {
        isFocusable = false
        isFocusableInTouchMode = false
        isOpaque = true
        visibility = View.GONE
    }

    private var player: ExoPlayer? = null
    private var eventSink: EventChannel.EventSink? = null
    private var isAttached = false
    private var isSurfaceVisible = false
    private var useTextureView = false

    private var currentEpoch: Int = 0
    private var firstFrameEmitted: Boolean = false
    private var isLiveStream: Boolean = false
    private var hasActiveMedia: Boolean = false
    private var isAppInBackground: Boolean = false
    private var wasPlayingBeforeBackground: Boolean = false
    private var backgroundResumePositionMs: Long = 0L
    private var keepScreenOnActive: Boolean = false

    private var behindLiveWindowRetries: Int = 0
    private var decoderRetries: Int = 0
    private var diagnosticBytesLoaded: Long = 0
    private var diagnosticLastBandwidthBps: Long = 0
    private var diagnosticLastLogElapsedMs: Long = 0
    private var lastMountParams: MountParams? = null
    private var videoWidth: Int = 0
    private var videoHeight: Int = 0
    private var videoPixelWidthHeightRatio: Float = 1.0f
    private var fitMode: String = "contain"

    private val tickRunnable = object : Runnable {
        override fun run() {
            emitStateTick()
            val p = player
            if (p != null && (p.isPlaying || p.playbackState == Player.STATE_BUFFERING)) {
                mainHandler.postDelayed(this, TICK_INTERVAL_MS)
            }
        }
    }

    init {
        val lp = FrameLayout.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT,
            ViewGroup.LayoutParams.MATCH_PARENT,
            Gravity.CENTER
        )
        containerLayout.addView(surfaceView, lp)
        val textureLp = FrameLayout.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT,
            ViewGroup.LayoutParams.MATCH_PARENT,
            Gravity.CENTER
        )
        containerLayout.addView(textureView, textureLp)
        containerLayout.addOnLayoutChangeListener { _, _, _, _, _, _, _, _, _ ->
            if (isSurfaceVisible && videoWidth > 0 && videoHeight > 0) {
                updateSurfaceLayout()
            }
        }
        methodChannel.setMethodCallHandler(this)
        eventChannel.setStreamHandler(this)
    }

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

    private fun bindActiveVideoSurface(exo: ExoPlayer) {
        if (useTextureView) {
            exo.setVideoTextureView(textureView)
        } else {
            exo.setVideoSurfaceView(surfaceView)
        }
    }

    private fun applyRenderSurfaceMode(targetUseTexture: Boolean) {
        if (targetUseTexture == useTextureView) {
            surfaceView.visibility = if (useTextureView) View.GONE else View.VISIBLE
            textureView.visibility = if (useTextureView) View.VISIBLE else View.GONE
            return
        }
        player?.let { exo ->
            exo.clearVideoSurface()
            exo.release()
        }
        player = null
        useTextureView = targetUseTexture
        surfaceView.visibility = if (useTextureView) View.GONE else View.VISIBLE
        textureView.visibility = if (useTextureView) View.VISIBLE else View.GONE
        Log.i(
            TAG,
            "render-surface mode=${if (useTextureView) "TextureView(GPU)" else "SurfaceView(HWC)"}"
        )
    }

    override fun surfaceCreated(holder: SurfaceHolder) {
        if (!useTextureView && hasActiveMedia && !isAppInBackground) {
            player?.setVideoSurfaceView(surfaceView)
        }
    }

    override fun surfaceChanged(holder: SurfaceHolder, format: Int, width: Int, height: Int) {
        if (!useTextureView && hasActiveMedia && !isAppInBackground && videoWidth > 0 && videoHeight > 0) {
            updateSurfaceLayout()
        }
    }

    override fun surfaceDestroyed(holder: SurfaceHolder) {
        if (!useTextureView) {
            player?.clearVideoSurfaceHolder(holder)
        }
    }

    private fun updateKeepScreenOn() {
        val shouldKeepOn = !isAppInBackground && hasActiveMedia
        if (keepScreenOnActive == shouldKeepOn) return
        keepScreenOnActive = shouldKeepOn
        mainHandler.post {
            if (shouldKeepOn) {
                activity.window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                containerLayout.keepScreenOn = true
                surfaceView.keepScreenOn = true
                textureView.keepScreenOn = true
            } else {
                activity.window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                containerLayout.keepScreenOn = false
                surfaceView.keepScreenOn = false
                textureView.keepScreenOn = false
            }
        }
    }

    private fun ensurePlayer(): ExoPlayer {
        player?.let { return it }

        val trackSelector = DefaultTrackSelector(activity).apply {
            parameters = buildUponParameters()
                .setAllowMultipleAdaptiveSelections(true)
                .build()
        }

        val loadControl = DefaultLoadControl.Builder()
            // 平衡大屏电视内存与抗抖动：32MB 上限 + 禁用时间覆盖字节阈值 + 0s 后置缓冲，
            // 防止高码率/长视频播放到后半段时堆内存膨胀引发 GC 停顿与解码队列卡顿。
            .setBufferDurationsMs(20_000, 35_000, 1_500, 2_500)
            .setTargetBufferBytes(32 * 1024 * 1024)
            .setPrioritizeTimeOverSizeThresholds(false)
            .setBackBuffer(0, false)
            .build()

        val renderersFactory = DefaultRenderersFactory(activity)
            .setExtensionRendererMode(DefaultRenderersFactory.EXTENSION_RENDERER_MODE_OFF)
            .setEnableDecoderFallback(true)
            .apply {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    // Android 12+ 启用 MediaCodec 异步队列，避免解复用/GC 抖动阻塞视频送帧线程
                    forceEnableMediaCodecAsynchronousQueueing()
                }
            }

        val audioAttributes = AudioAttributes.Builder()
            .setContentType(C.AUDIO_CONTENT_TYPE_MOVIE)
            .setUsage(C.USAGE_MEDIA)
            .build()

        val exo = ExoPlayer.Builder(activity)
            .setTrackSelector(trackSelector)
            .setLoadControl(loadControl)
            .setRenderersFactory(renderersFactory)
            .setAudioAttributes(audioAttributes, true)
            .setHandleAudioBecomingNoisy(true)
            .setWakeMode(C.WAKE_MODE_NETWORK)
            .setSeekParameters(SeekParameters.DEFAULT)
            .build()

        // 禁用 HDMI 自动帧率探测切换，避免部分 4K 电视在 24/25/30/60fps 源连续播放时出现黑/白闪帧
        exo.videoChangeFrameRateStrategy = C.VIDEO_CHANGE_FRAME_RATE_STRATEGY_OFF
        exo.videoScalingMode = C.VIDEO_SCALING_MODE_SCALE_TO_FIT
        bindActiveVideoSurface(exo)
        exo.addAnalyticsListener(object : AnalyticsListener {
            override fun onVideoInputFormatChanged(
                eventTime: AnalyticsListener.EventTime,
                format: Format,
                decoderReuseEvaluation: androidx.media3.exoplayer.DecoderReuseEvaluation?
            ) {
                Log.i(
                    TAG,
                    "diag video-format mime=${format.sampleMimeType} codecs=${format.codecs} " +
                        "size=${format.width}x${format.height} fps=${format.frameRate} " +
                        "bitrate=${format.bitrate}"
                )
            }

            override fun onAudioInputFormatChanged(
                eventTime: AnalyticsListener.EventTime,
                format: Format,
                decoderReuseEvaluation: androidx.media3.exoplayer.DecoderReuseEvaluation?
            ) {
                Log.i(
                    TAG,
                    "diag audio-format mime=${format.sampleMimeType} codecs=${format.codecs} " +
                        "sampleRate=${format.sampleRate} channels=${format.channelCount} " +
                        "bitrate=${format.bitrate}"
                )
            }

            override fun onVideoDecoderInitialized(
                eventTime: AnalyticsListener.EventTime,
                decoderName: String,
                initializedTimestampMs: Long,
                initializationDurationMs: Long
            ) {
                Log.i(
                    TAG,
                    "diag video-decoder name=$decoderName initMs=$initializationDurationMs"
                )
            }

            override fun onDroppedVideoFrames(
                eventTime: AnalyticsListener.EventTime,
                droppedFrames: Int,
                elapsedMs: Long
            ) {
                Log.w(TAG, "diag dropped-frames count=$droppedFrames elapsedMs=$elapsedMs")
            }

            override fun onVideoFrameProcessingOffset(
                eventTime: AnalyticsListener.EventTime,
                totalProcessingOffsetUs: Long,
                frameCount: Int
            ) {
                if (frameCount >= 30 || totalProcessingOffsetUs >= 2_000_000L) {
                    Log.w(
                        TAG,
                        "diag frame-offset totalUs=$totalProcessingOffsetUs frames=$frameCount"
                    )
                }
            }

            override fun onAudioUnderrun(
                eventTime: AnalyticsListener.EventTime,
                bufferSize: Int,
                bufferSizeMs: Long,
                elapsedSinceLastFeedMs: Long
            ) {
                Log.w(
                    TAG,
                    "diag audio-underrun bufferSize=$bufferSize bufferMs=$bufferSizeMs " +
                        "sinceFeedMs=$elapsedSinceLastFeedMs"
                )
            }

            override fun onLoadCompleted(
                eventTime: AnalyticsListener.EventTime,
                loadEventInfo: LoadEventInfo,
                mediaLoadData: MediaLoadData
            ) {
                diagnosticBytesLoaded += loadEventInfo.bytesLoaded
                Log.i(
                    TAG,
                    "diag load-ok host=${loadEventInfo.uri.host} bytes=${loadEventInfo.bytesLoaded} " +
                        "durationMs=${loadEventInfo.loadDurationMs} " +
                        "bufferedMs=${eventTime.totalBufferedDurationMs} " +
                        "trackType=${mediaLoadData.trackType}"
                )
            }

            override fun onLoadError(
                eventTime: AnalyticsListener.EventTime,
                loadEventInfo: LoadEventInfo,
                mediaLoadData: MediaLoadData,
                error: java.io.IOException,
                wasCanceled: Boolean
            ) {
                Log.e(
                    TAG,
                    "diag load-error host=${loadEventInfo.uri.host} canceled=$wasCanceled " +
                        "bufferedMs=${eventTime.totalBufferedDurationMs}",
                    error
                )
            }

            override fun onBandwidthEstimate(
                eventTime: AnalyticsListener.EventTime,
                totalBytesLoaded: Int,
                bitrateEstimate: Long,
                elapsedMs: Long
            ) {
                diagnosticLastBandwidthBps = bitrateEstimate
            }

            override fun onAudioCodecError(
                eventTime: AnalyticsListener.EventTime,
                error: Exception
            ) {
                Log.e(TAG, "diag audio-codec-error", error)
            }

            override fun onVideoCodecError(
                eventTime: AnalyticsListener.EventTime,
                error: Exception
            ) {
                Log.e(TAG, "diag video-codec-error", error)
            }
        })
        exo.addListener(object : Player.Listener {
            override fun onVideoSizeChanged(size: VideoSize) {
                if (size.width > 0 && size.height > 0) {
                    videoWidth = size.width
                    videoHeight = size.height
                    videoPixelWidthHeightRatio =
                        if (size.pixelWidthHeightRatio > 0f) size.pixelWidthHeightRatio else 1.0f
                    val params = lastMountParams
                    if (params != null &&
                        !useTextureView &&
                        shouldUseTextureView(size.width, size.height, params.useHdr)
                    ) {
                        val resumePos = if (!isLiveStream) {
                            player?.currentPosition?.coerceAtLeast(0L) ?: params.startPositionMs
                        } else {
                            0L
                        }
                        val updated = params.copy(
                            hintWidth = size.width,
                            hintHeight = size.height,
                            startPositionMs = resumePos
                        )
                        lastMountParams = updated
                        Log.i(
                            TAG,
                            "render-surface dynamic fallback to TextureView(GPU) for ${size.width}x${size.height}"
                        )
                        mainHandler.post {
                            if (hasActiveMedia && currentEpoch == updated.epoch) {
                                mountMediaInternal(updated)
                            }
                        }
                        return
                    }
                    updateSurfaceLayout()
                    emitStateTick()
                }
            }

            override fun onRenderedFirstFrame() {
                firstFrameEmitted = true
                emitEvent(
                    mapOf(
                        "type" to "firstFrame",
                        "epoch" to currentEpoch,
                        "videoWidth" to videoWidth,
                        "videoHeight" to videoHeight
                    )
                )
                emitStateTick()
            }

            override fun onIsPlayingChanged(isPlaying: Boolean) {
                emitStateTick()
                if (isPlaying) {
                    scheduleTicker()
                }
            }

            override fun onPlaybackStateChanged(playbackState: Int) {
                if (playbackState == Player.STATE_READY) {
                    behindLiveWindowRetries = 0
                    decoderRetries = 0
                }
                emitStateTick()
                if (playbackState == Player.STATE_BUFFERING || playbackState == Player.STATE_READY) {
                    scheduleTicker()
                }
                if (playbackState == Player.STATE_ENDED) {
                    emitEvent(
                        mapOf(
                            "type" to "completed",
                            "epoch" to currentEpoch
                        )
                    )
                }
            }

            override fun onPlayerError(error: PlaybackException) {
                if (error.errorCode == PlaybackException.ERROR_CODE_BEHIND_LIVE_WINDOW &&
                    behindLiveWindowRetries < 5
                ) {
                    behindLiveWindowRetries++
                    Log.w(
                        TAG,
                        "Behind live window (epoch=$currentEpoch), seeking to live edge (retry=$behindLiveWindowRetries)"
                    )
                    exo.seekToDefaultPosition()
                    exo.prepare()
                    exo.playWhenReady = true
                    return
                }
                if ((error.errorCode == PlaybackException.ERROR_CODE_DECODING_FAILED ||
                        error.errorCode == PlaybackException.ERROR_CODE_DECODER_INIT_FAILED) &&
                    decoderRetries < 1 &&
                    lastMountParams != null
                ) {
                    decoderRetries++
                    Log.w(TAG, "Decoder failed (epoch=$currentEpoch), recreating ExoPlayer and retrying")
                    val retryParams = lastMountParams
                    player?.release()
                    player = null
                    if (retryParams != null && currentEpoch == retryParams.epoch) {
                        mountMediaInternal(retryParams)
                    }
                    return
                }
                Log.e(
                    TAG,
                    "ExoPlayer error (epoch=$currentEpoch): ${error.errorCodeName} - ${error.message}",
                    error
                )
                emitEvent(
                    mapOf(
                        "type" to "error",
                        "epoch" to currentEpoch,
                        "code" to error.errorCodeName,
                        "message" to (error.localizedMessage ?: error.message ?: "ExoPlayer error")
                    )
                )
            }
        })

        player = exo
        return exo
    }

    fun onAppBackground() {
        mainHandler.post {
            if (isAppInBackground) return@post
            isAppInBackground = true
            val p = player
            if (hasActiveMedia && p != null) {
                wasPlayingBeforeBackground = p.playWhenReady || p.isPlaying
                if (!isLiveStream && p.currentPosition > 0L) {
                    backgroundResumePositionMs = p.currentPosition
                }
                p.pause()
            } else {
                wasPlayingBeforeBackground = false
            }
            updateKeepScreenOn()
            emitStateTick()
        }
    }

    fun onAppForeground() {
        mainHandler.post {
            if (!isAppInBackground) return@post
            isAppInBackground = false
            updateKeepScreenOn()
            val params = lastMountParams
            if (hasActiveMedia && params != null && currentEpoch == params.epoch) {
                setSurfaceVisible(true)
                val p = player
                if (p == null || p.playbackState == Player.STATE_IDLE || p.playerError != null) {
                    val resumePos = if (!isLiveStream && backgroundResumePositionMs > 0L) {
                        backgroundResumePositionMs
                    } else {
                        params.startPositionMs
                    }
                    mountMediaInternal(
                        params.copy(
                            startPositionMs = resumePos,
                            autoPlay = wasPlayingBeforeBackground
                        )
                    )
                } else {
                    bindActiveVideoSurface(p)
                    if (wasPlayingBeforeBackground) {
                        if (isLiveStream) {
                            p.seekToDefaultPosition()
                            p.prepare()
                        } else if (backgroundResumePositionMs > 0L) {
                            p.seekTo(backgroundResumePositionMs)
                        }
                        p.playWhenReady = true
                        p.play()
                    }
                    scheduleTicker()
                    emitStateTick()
                }
            }
        }
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        eventSink = events
    }

    override fun onCancel(arguments: Any?) {
        eventSink = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "mountMedia" -> {
                val epoch = call.argument<Int>("epoch") ?: 0
                val videoUrl = call.argument<String>("videoUrl") ?: ""
                val audioUrl = call.argument<String>("audioUrl")
                @Suppress("UNCHECKED_CAST")
                val videoFallbackUrls =
                    (call.argument<List<String>>("videoFallbackUrls") ?: emptyList())
                        .filter { it.isNotBlank() }
                @Suppress("UNCHECKED_CAST")
                val audioFallbackUrls =
                    (call.argument<List<String>>("audioFallbackUrls") ?: emptyList())
                        .filter { it.isNotBlank() }
                @Suppress("UNCHECKED_CAST")
                val headers = call.argument<Map<String, String>>("headers") ?: emptyMap()
                val startPositionMs = (call.argument<Number>("startPositionMs")?.toLong()) ?: 0L
                val autoPlay = call.argument<Boolean>("autoPlay") ?: true
                val isLive = call.argument<Boolean>("isLive") ?: false
                val volume = (call.argument<Number>("volume")?.toDouble()) ?: 100.0
                val rate = (call.argument<Number>("rate")?.toDouble()) ?: 1.0
                val fit = call.argument<String>("fitMode") ?: "contain"
                val w = call.argument<Int>("videoWidth") ?: 0
                val h = call.argument<Int>("videoHeight") ?: 0
                val useHdr = call.argument<Boolean>("useHdr") ?: false

                if (videoUrl.isBlank()) {
                    result.error("INVALID_ARGS", "videoUrl cannot be empty", null)
                    return
                }

                mountMedia(
                    MountParams(
                        epoch = epoch,
                        videoUrl = videoUrl,
                        audioUrl = audioUrl,
                        videoFallbackUrls = videoFallbackUrls,
                        audioFallbackUrls = audioFallbackUrls,
                        headers = headers,
                        startPositionMs = startPositionMs,
                        autoPlay = autoPlay,
                        isLive = isLive,
                        volume = volume,
                        rate = rate,
                        fit = fit,
                        hintWidth = w,
                        hintHeight = h,
                        useHdr = useHdr
                    )
                )
                result.success(true)
            }
            "play" -> {
                mainHandler.post {
                    player?.play()
                    scheduleTicker()
                    emitStateTick()
                }
                result.success(true)
            }
            "pause" -> {
                mainHandler.post {
                    player?.pause()
                    emitStateTick()
                }
                result.success(true)
            }
            "stop" -> {
                val hideSurface = call.argument<Boolean>("hideSurface") ?: true
                mainHandler.post {
                    stopPlayback(hideSurface)
                }
                result.success(true)
            }
            "seekTo" -> {
                val posMs = (call.argument<Number>("positionMs")?.toLong()) ?: 0L
                mainHandler.post {
                    player?.seekTo(posMs.coerceAtLeast(0L))
                    emitStateTick()
                }
                result.success(true)
            }
            "setVolume" -> {
                val vol = (call.argument<Number>("volume")?.toDouble()) ?: 100.0
                mainHandler.post {
                    player?.volume = (vol / 100.0).toFloat().coerceIn(0f, 1f)
                }
                result.success(true)
            }
            "setRate" -> {
                val rate = (call.argument<Number>("rate")?.toDouble()) ?: 1.0
                mainHandler.post {
                    player?.setPlaybackSpeed(rate.toFloat().coerceIn(0.25f, 4.0f))
                }
                result.success(true)
            }
            "setSurfaceFit" -> {
                val fit = call.argument<String>("fitMode") ?: "contain"
                mainHandler.post {
                    fitMode = fit
                    updateSurfaceLayout()
                }
                result.success(true)
            }
            "setSurfaceVisible" -> {
                val visible = call.argument<Boolean>("visible") ?: false
                setSurfaceVisible(visible)
                result.success(true)
            }
            "getSnapshot" -> {
                val p = player
                result.success(
                    mapOf(
                        "epoch" to currentEpoch,
                        "positionMs" to (p?.currentPosition ?: 0L).coerceAtLeast(0L),
                        "durationMs" to ((p?.duration ?: C.TIME_UNSET).let { if (it == C.TIME_UNSET || it < 0) 0L else it }),
                        "isPlaying" to (p?.isPlaying ?: false),
                        "isBuffering" to (p?.playbackState == Player.STATE_BUFFERING),
                        "firstFrameRendered" to firstFrameEmitted,
                        "videoWidth" to videoWidth,
                        "videoHeight" to videoHeight
                    )
                )
            }
            else -> result.notImplemented()
        }
    }

    private fun mountMedia(params: MountParams) {
        mainHandler.post {
            if (!isAttached) attachToActivity()
            Log.i(
                TAG,
                "mountMedia epoch=${params.epoch} isLive=${params.isLive} " +
                    "startMs=${params.startPositionMs} " +
                    "videoHost=${Uri.parse(params.videoUrl).host} " +
                    "videoCandidates=${1 + params.videoFallbackUrls.size} " +
                    "audioCandidates=${if (params.audioUrl.isNullOrBlank()) 0 else 1 + params.audioFallbackUrls.size}"
            )
            currentEpoch = params.epoch
            firstFrameEmitted = false
            isLiveStream = params.isLive
            hasActiveMedia = true
            backgroundResumePositionMs = params.startPositionMs
            wasPlayingBeforeBackground = params.autoPlay
            behindLiveWindowRetries = 0
            decoderRetries = 0
            diagnosticBytesLoaded = 0L
            diagnosticLastBandwidthBps = 0L
            diagnosticLastLogElapsedMs = 0L
            lastMountParams = params
            updateKeepScreenOn()
            mountMediaInternal(params)
        }
    }

    private fun mountMediaInternal(params: MountParams) {
        firstFrameEmitted = false
        fitMode = params.fit
        videoPixelWidthHeightRatio = 1.0f
        val targetUseTexture = shouldUseTextureView(params.hintWidth, params.hintHeight, params.useHdr)
        applyRenderSurfaceMode(targetUseTexture)
        if (params.hintWidth > 0 && params.hintHeight > 0) {
            videoWidth = params.hintWidth
            videoHeight = params.hintHeight
        }
        setSurfaceVisible(true)
        updateSurfaceLayout()

        val exo = ensurePlayer()
        bindActiveVideoSurface(exo)

        val mutableHeaders = params.headers.toMutableMap()
        val uaKey = mutableHeaders.keys.find { it.equals("user-agent", ignoreCase = true) }
        val userAgent = uaKey?.let { mutableHeaders.remove(it) } ?: "Mozilla/5.0"

        val httpFactory = DefaultHttpDataSource.Factory()
            .setAllowCrossProtocolRedirects(true)
            .setConnectTimeoutMs(8_000)
            .setReadTimeoutMs(8_000)
            .setUserAgent(userAgent)
            .setDefaultRequestProperties(mutableHeaders)

        val videoDataFactory = if (params.isLive || params.videoFallbackUrls.isEmpty()) {
            DefaultDataSource.Factory(activity, httpFactory)
        } else {
            DefaultDataSource.Factory(
                activity,
                CdnFailoverDataSource.Factory(
                    candidateUrls = listOf(params.videoUrl) + params.videoFallbackUrls,
                    httpDataSourceFactory = httpFactory,
                    trackType = "video"
                )
            )
        }
        val videoSourceFactory = DefaultMediaSourceFactory(videoDataFactory)

        val videoSource =
            videoSourceFactory.createMediaSource(MediaItem.fromUri(Uri.parse(params.videoUrl)))
        val audioUrl = params.audioUrl
        val finalSource = if (!audioUrl.isNullOrBlank()) {
            val audioDataFactory = DefaultDataSource.Factory(
                activity,
                CdnFailoverDataSource.Factory(
                    candidateUrls = listOf(audioUrl) + params.audioFallbackUrls,
                    httpDataSourceFactory = httpFactory,
                    trackType = "audio"
                )
            )
            val audioSourceFactory = DefaultMediaSourceFactory(audioDataFactory)
            val audioSource =
                audioSourceFactory.createMediaSource(MediaItem.fromUri(Uri.parse(audioUrl)))
            // B 站 DASH 音视频轨道在尾部常存在时长微小差异，启用 adjustPeriodTimeOffsets + clipDurations
            // 避免音频轨提前 EOF 导致视频后段时钟切换与卡顿。
            MergingMediaSource(true, true, videoSource, audioSource)
        } else {
            videoSource
        }

        exo.stop()
        exo.clearMediaItems()
        exo.volume = (params.volume / 100.0).toFloat().coerceIn(0f, 1f)
        exo.setPlaybackSpeed(params.rate.toFloat().coerceIn(0.25f, 4.0f))

        val initialPos = if (!params.isLive && params.startPositionMs > 0L) {
            params.startPositionMs
        } else {
            C.TIME_UNSET
        }
        exo.setMediaSource(finalSource, initialPos)
        exo.playWhenReady = params.autoPlay
        exo.prepare()

        scheduleTicker()
        emitStateTick()
    }

    private fun stopPlayback(hideSurface: Boolean) {
        mainHandler.removeCallbacks(tickRunnable)
        firstFrameEmitted = false
        hasActiveMedia = false
        wasPlayingBeforeBackground = false
        backgroundResumePositionMs = 0L
        lastMountParams = null
        updateKeepScreenOn()
        player?.let { exo ->
            exo.playWhenReady = false
            exo.stop()
            exo.clearMediaItems()
        }
        if (hideSurface) {
            setSurfaceVisible(false)
        }
        emitStateTick()
    }

    private fun setSurfaceVisible(visible: Boolean) {
        mainHandler.post {
            if (!isAttached) attachToActivity()
            if (isSurfaceVisible == visible) return@post
            isSurfaceVisible = visible
            containerLayout.visibility = if (visible) View.VISIBLE else View.GONE
            if (visible && videoWidth > 0 && videoHeight > 0) {
                updateSurfaceLayout()
            }
        }
    }

    private fun updateSurfaceLayout() {
        val activeView: View = if (useTextureView) textureView else surfaceView
        val cw = containerLayout.width
        val ch = containerLayout.height
        if (cw <= 0 || ch <= 0 || videoWidth <= 0 || videoHeight <= 0) {
            val lp = activeView.layoutParams as? FrameLayout.LayoutParams ?: return
            if (lp.width != ViewGroup.LayoutParams.MATCH_PARENT ||
                lp.height != ViewGroup.LayoutParams.MATCH_PARENT
            ) {
                lp.width = ViewGroup.LayoutParams.MATCH_PARENT
                lp.height = ViewGroup.LayoutParams.MATCH_PARENT
                lp.gravity = Gravity.CENTER
                activeView.layoutParams = lp
            }
            return
        }

        val sar = videoPixelWidthHeightRatio.toDouble().coerceIn(0.25, 4.0)
        val displayW = videoWidth.toDouble() * sar
        val displayH = videoHeight.toDouble()
        val scaleX = cw.toDouble() / displayW
        val scaleY = ch.toDouble() / displayH
        val scale = if (fitMode == "cover") max(scaleX, scaleY) else min(scaleX, scaleY)

        var targetW = ((displayW * scale) / 2.0).roundToInt() * 2
        var targetH = ((displayH * scale) / 2.0).roundToInt() * 2
        targetW = targetW.coerceAtLeast(2)
        targetH = targetH.coerceAtLeast(2)
        if (fitMode != "cover") {
            val maxEvenW = (cw / 2) * 2
            val maxEvenH = (ch / 2) * 2
            if (maxEvenW >= 2) targetW = min(targetW, maxEvenW)
            if (maxEvenH >= 2) targetH = min(targetH, maxEvenH)
        }

        val lp = activeView.layoutParams as? FrameLayout.LayoutParams ?: return
        if (lp.width != targetW || lp.height != targetH) {
            lp.width = targetW
            lp.height = targetH
            lp.gravity = Gravity.CENTER
            activeView.layoutParams = lp
        }
    }

    private fun scheduleTicker() {
        mainHandler.removeCallbacks(tickRunnable)
        mainHandler.postDelayed(tickRunnable, TICK_INTERVAL_MS)
    }

    private fun emitStateTick() {
        val p = player ?: return
        val rawDur = p.duration
        val durationMs = if (rawDur == C.TIME_UNSET || rawDur < 0L) 0L else rawDur
        val posMs = p.currentPosition.coerceAtLeast(0L)
        val bufMs = p.bufferedPosition.coerceAtLeast(0L)
        val stateName = when (p.playbackState) {
            Player.STATE_BUFFERING -> "buffering"
            Player.STATE_READY -> "ready"
            Player.STATE_ENDED -> "ended"
            else -> "idle"
        }

        val nowElapsedMs = SystemClock.elapsedRealtime()
        if (nowElapsedMs - diagnosticLastLogElapsedMs >= 5_000L) {
            diagnosticLastLogElapsedMs = nowElapsedMs
            val videoFormat = p.videoFormat
            val audioFormat = p.audioFormat
            val videoCounters: DecoderCounters? = p.videoDecoderCounters
            val audioCounters: DecoderCounters? = p.audioDecoderCounters
            Log.i(
                TAG,
                "diag state state=$stateName posMs=$posMs durationMs=$durationMs " +
                    "bufferedMs=$bufMs bufferedAheadMs=${bufMs - posMs} " +
                    "video=${videoFormat?.width}x${videoFormat?.height} " +
                    "fps=${videoFormat?.frameRate} bitrate=${videoFormat?.bitrate} " +
                    "videoCodec=${videoFormat?.codecs} " +
                    "audio=${audioFormat?.sampleMimeType} audioBitrate=${audioFormat?.bitrate} " +
                    "loadedBytes=$diagnosticBytesLoaded bandwidthBps=$diagnosticLastBandwidthBps " +
                    "videoQueued=${videoCounters?.queuedInputBufferCount} " +
                    "videoRendered=${videoCounters?.renderedOutputBufferCount} " +
                    "videoSkipped=${videoCounters?.skippedOutputBufferCount} " +
                    "videoDropped=${videoCounters?.droppedBufferCount} " +
                    "videoMaxConsecutiveDropped=${videoCounters?.maxConsecutiveDroppedBufferCount} " +
                    "videoFrameOffsetUs=${videoCounters?.totalVideoFrameProcessingOffsetUs} " +
                    "videoFrameOffsetCount=${videoCounters?.videoFrameProcessingOffsetCount} " +
                    "audioQueued=${audioCounters?.queuedInputBufferCount} " +
                    "audioRendered=${audioCounters?.renderedOutputBufferCount} " +
                    "audioDropped=${audioCounters?.droppedBufferCount}"
            )
        }

        emitEvent(
            mapOf(
                "type" to "state",
                "epoch" to currentEpoch,
                "positionMs" to posMs,
                "durationMs" to durationMs,
                "bufferedMs" to bufMs,
                "isPlaying" to p.isPlaying,
                "isBuffering" to (p.playbackState == Player.STATE_BUFFERING),
                "playbackState" to stateName,
                "videoWidth" to videoWidth,
                "videoHeight" to videoHeight,
                "firstFrameRendered" to firstFrameEmitted
            )
        )
    }

    private fun emitEvent(payload: Map<String, Any?>) {
        mainHandler.post {
            eventSink?.success(payload)
        }
    }

    fun dispose() {
        mainHandler.removeCallbacks(tickRunnable)
        hasActiveMedia = false
        lastMountParams = null
        updateKeepScreenOn()
        surfaceView.holder.removeCallback(this)
        methodChannel.setMethodCallHandler(null)
        eventChannel.setStreamHandler(null)
        eventSink = null
        player?.release()
        player = null
        if (isAttached) {
            (containerLayout.parent as? ViewGroup)?.removeView(containerLayout)
            isAttached = false
        }
    }
}
