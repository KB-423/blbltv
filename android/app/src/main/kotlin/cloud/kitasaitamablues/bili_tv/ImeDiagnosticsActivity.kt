package cloud.kitasaitamablues.bili_tv

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.graphics.drawable.StateListDrawable
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.text.InputType
import android.util.Log
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.view.WindowInsets
import android.view.WindowManager
import android.view.inputmethod.InputMethodManager
import android.widget.Button
import android.widget.EditText
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView

/**
 * Minimal Android-native input test surface.
 *
 * It deliberately avoids Flutter text input and focus handling so the result can distinguish
 * an application input issue from a TV firmware or IME-service failure.
 */
class ImeDiagnosticsActivity : Activity() {
    private val mainHandler = Handler(Looper.getMainLooper())
    private lateinit var inputMethodManager: InputMethodManager
    private lateinit var input: EditText
    private lateinit var statusView: TextView
    private lateinit var detailsView: TextView
    private var lastRequest = "页面打开：等待自动标准唤起"
    private var refreshAttempts = 0

    private val refreshRunnable = object : Runnable {
        override fun run() {
            updateDiagnostics()
            if (refreshAttempts-- > 0) {
                mainHandler.postDelayed(this, STATUS_REFRESH_INTERVAL_MS)
            }
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        inputMethodManager =
            getSystemService(Context.INPUT_METHOD_SERVICE) as InputMethodManager
        configureWindow()
        setContentView(buildContentView())

        input.requestFocus()
        mainHandler.postDelayed(
            {
                if (!isFinishing && !isDestroyed) {
                    showIme(
                        flags = InputMethodManager.SHOW_IMPLICIT,
                        requestLabel = "自动标准唤起 SHOW_IMPLICIT",
                    )
                }
            },
            INITIAL_IME_DELAY_MS,
        )
    }

    override fun onResume() {
        super.onResume()
        if (::statusView.isInitialized) {
            refreshDiagnostics()
        }
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (hasFocus && ::statusView.isInitialized) {
            refreshDiagnostics()
        }
    }

    @Suppress("DEPRECATION")
    override fun onBackPressed() {
        hideIme()
        super.onBackPressed()
    }

    override fun onDestroy() {
        mainHandler.removeCallbacksAndMessages(null)
        super.onDestroy()
    }

    private fun configureWindow() {
        window.setSoftInputMode(WindowManager.LayoutParams.SOFT_INPUT_ADJUST_RESIZE)
        window.statusBarColor = BACKGROUND
        window.navigationBarColor = BACKGROUND
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            window.decorView.systemUiVisibility = 0
        }
    }

    private fun buildContentView(): View {
        val root = FrameLayout(this).apply {
            setBackgroundColor(BACKGROUND)
        }

        val scrollView = ScrollView(this).apply {
            isFillViewport = true
            clipToPadding = false
            setPadding(dp(56), dp(40), dp(56), dp(40))
        }
        val content = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            layoutParams = ViewGroup.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT,
            )
        }

        content.addView(
            TextView(this).apply {
                text = "输入法诊断"
                setTextColor(Color.WHITE)
                textSize = 34f
                setTypeface(typeface, Typeface.BOLD)
            },
        )
        content.addView(
            TextView(this).apply {
                text = "此页面直接使用 Android 原生 EditText，不经过 Flutter 输入框、焦点树或遥控器按键拦截。"
                setTextColor(SECONDARY_TEXT)
                textSize = 16f
                setLineSpacing(dp(4).toFloat(), 1f)
                setPadding(0, dp(10), 0, dp(24))
            },
        )

        content.addView(
            TextView(this).apply {
                text = "测试输入框"
                setTextColor(SECONDARY_TEXT)
                textSize = 14f
                setTypeface(typeface, Typeface.BOLD)
            },
        )
        input = EditText(this).apply {
            hint = "按确定键或使用下方按钮唤起输入法"
            setHintTextColor(MUTED_TEXT)
            setTextColor(Color.WHITE)
            textSize = 21f
            isSingleLine = true
            inputType =
                InputType.TYPE_CLASS_TEXT or InputType.TYPE_TEXT_FLAG_CAP_SENTENCES
            imeOptions = android.view.inputmethod.EditorInfo.IME_ACTION_DONE
            setPadding(dp(22), dp(18), dp(22), dp(18))
            minHeight = dp(68)
            background = inputBackground(focused = false)
            setOnFocusChangeListener { _, hasFocus ->
                background = inputBackground(focused = hasFocus)
                refreshDiagnostics()
            }
            setOnClickListener {
                showIme(
                    flags = InputMethodManager.SHOW_IMPLICIT,
                    requestLabel = "点击输入框标准唤起 SHOW_IMPLICIT",
                )
            }
        }
        content.addView(
            input,
            LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT,
            ).apply {
                topMargin = dp(10)
                bottomMargin = dp(18)
            },
        )

        content.addView(
            LinearLayout(this).apply {
                orientation = LinearLayout.VERTICAL
                setPadding(dp(22), dp(20), dp(22), dp(20))
                background = roundedBackground(CARD_BACKGROUND, 18, BORDER_COLOR)
                addView(
                    TextView(this@ImeDiagnosticsActivity).apply {
                        text = "键盘状态"
                        setTextColor(SECONDARY_TEXT)
                        textSize = 14f
                        setTypeface(typeface, Typeface.BOLD)
                    },
                )
                statusView = TextView(this@ImeDiagnosticsActivity).apply {
                    text = "正在检查输入法状态"
                    setTextColor(Color.WHITE)
                    textSize = 24f
                    setTypeface(typeface, Typeface.BOLD)
                    setPadding(0, dp(8), 0, dp(14))
                }
                addView(statusView)
                detailsView = TextView(this@ImeDiagnosticsActivity).apply {
                    setTextColor(SECONDARY_TEXT)
                    textSize = 15f
                    setLineSpacing(dp(5).toFloat(), 1f)
                }
                addView(detailsView)
            },
            LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT,
            ).apply {
                bottomMargin = dp(20)
            },
        )

        content.addView(
            actionRow(
                actionButton("标准唤起") {
                    showIme(
                        flags = InputMethodManager.SHOW_IMPLICIT,
                        requestLabel = "手动标准唤起 SHOW_IMPLICIT",
                    )
                },
                actionButton("强制唤起 SHOW_FORCED") {
                    showIme(
                        flags = InputMethodManager.SHOW_FORCED,
                        requestLabel = "强制唤起 SHOW_FORCED",
                    )
                },
            ),
        )
        content.addView(
            actionRow(
                actionButton("隐藏键盘") {
                    hideIme()
                },
                actionButton("系统输入法设置") {
                    openInputMethodSettings()
                },
            ),
            LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT,
            ).apply {
                topMargin = dp(12)
            },
        )

        scrollView.addView(content)
        root.addView(
            scrollView,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.MATCH_PARENT,
            ),
        )
        return root
    }

    private fun showIme(flags: Int, requestLabel: String) {
        input.requestFocus()
        mainHandler.postDelayed(
            {
                if (isFinishing || isDestroyed) return@postDelayed
                val accepted = inputMethodManager.showSoftInput(input, flags)
                lastRequest =
                    "$requestLabel（请求返回 ${if (accepted) "true" else "false"}）"
                Log.i(
                    TAG,
                    "showSoftInput flags=$flags accepted=$accepted " +
                        "visible=${isImeVisible()} focused=${input.hasFocus()}",
                )
                refreshDiagnostics()
            },
            REQUEST_DELAY_MS,
        )
    }

    private fun hideIme() {
        if (!::input.isInitialized || !::inputMethodManager.isInitialized) return
        val hidden =
            inputMethodManager.hideSoftInputFromWindow(input.windowToken, 0)
        lastRequest = "隐藏键盘（请求返回 ${if (hidden) "true" else "false"}）"
        Log.i(TAG, "hideSoftInput returned=$hidden visible=${isImeVisible()}")
        refreshDiagnostics()
    }

    private fun openInputMethodSettings() {
        try {
            startActivity(Intent(Settings.ACTION_INPUT_METHOD_SETTINGS))
            lastRequest = "已打开系统输入法设置"
        } catch (_: ActivityNotFoundException) {
            lastRequest = "当前电视没有可打开的系统输入法设置页"
        } catch (error: Exception) {
            lastRequest = "打开系统输入法设置失败：${error.javaClass.simpleName}"
            Log.w(TAG, "Unable to open input method settings", error)
        }
        refreshDiagnostics()
    }

    private fun refreshDiagnostics() {
        mainHandler.removeCallbacks(refreshRunnable)
        refreshAttempts = STATUS_REFRESH_COUNT
        mainHandler.post(refreshRunnable)
    }

    private fun updateDiagnostics() {
        if (!::statusView.isInitialized) return
        val visible = isImeVisible()
        val focused = input.hasFocus()
        val connected = inputMethodManager.isActive(input)
        val hardwareKeyboard =
            resources.configuration.keyboard != Configuration.KEYBOARD_NOKEYS
        val defaultIme =
            Settings.Secure.getString(
                contentResolver,
                Settings.Secure.DEFAULT_INPUT_METHOD,
            ) ?: "未设置"
        val enabledImeLabels = inputMethodManager.enabledInputMethodList
            .map { "${runCatching { it.loadLabel(packageManager) }.getOrNull() ?: it.id} (${it.id})" }
            .ifEmpty { listOf("无") }

        statusView.text = if (visible) "键盘可见" else "键盘未显示"
        statusView.setTextColor(if (visible) SUCCESS else WARNING)
        detailsView.text = listOf(
            "当前请求：$lastRequest",
            "输入框焦点：${if (focused) "已获得" else "未获得"}",
            "输入连接：${if (connected) "已建立" else "未建立"}",
            "物理键盘：${if (hardwareKeyboard) "系统报告已连接" else "系统报告未连接"}",
            "默认输入法：$defaultIme",
            "已启用输入法：${enabledImeLabels.size} 个",
            enabledImeLabels.joinToString(separator = "\n"),
        ).joinToString(separator = "\n")

        Log.i(
            TAG,
            "diagnostics visible=$visible focused=$focused connected=$connected " +
                "hardware=$hardwareKeyboard default=$defaultIme " +
                "enabled=${enabledImeLabels.size}",
        )
    }

    private fun isImeVisible(): Boolean {
        if (!::input.isInitialized) return false
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            return input.rootWindowInsets?.isVisible(WindowInsets.Type.ime()) == true
        }
        val visibleFrame = android.graphics.Rect()
        input.getWindowVisibleDisplayFrame(visibleFrame)
        val rootHeight = input.rootView.height
        return rootHeight > 0 && rootHeight - visibleFrame.bottom > rootHeight * 0.15
    }

    private fun actionRow(vararg buttons: Button): LinearLayout {
        return LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            buttons.forEachIndexed { index, button ->
                addView(
                    button,
                    LinearLayout.LayoutParams(0, dp(56), 1f).apply {
                        if (index > 0) {
                            marginStart = dp(12)
                        }
                    },
                )
            }
        }
    }

    private fun actionButton(label: String, onClick: () -> Unit): Button {
        return Button(this).apply {
            text = label
            isAllCaps = false
            textSize = 17f
            setTextColor(Color.WHITE)
            background = buttonBackground()
            stateListAnimator = null
            minWidth = 0
            minHeight = 0
            setPadding(dp(18), 0, dp(18), 0)
            setOnClickListener { onClick() }
        }
    }

    private fun inputBackground(focused: Boolean): GradientDrawable {
        return roundedBackground(
            color = if (focused) INPUT_FOCUSED_BACKGROUND else INPUT_BACKGROUND,
            radiusDp = 16,
            strokeColor = if (focused) FOCUS_COLOR else BORDER_COLOR,
            strokeWidthDp = if (focused) 2 else 1,
        )
    }

    private fun buttonBackground(): StateListDrawable {
        return StateListDrawable().apply {
            addState(
                intArrayOf(android.R.attr.state_focused),
                roundedBackground(
                    color = FOCUSED_BUTTON_BACKGROUND,
                    radiusDp = 14,
                    strokeColor = FOCUS_COLOR,
                    strokeWidthDp = 2,
                ),
            )
            addState(
                intArrayOf(android.R.attr.state_pressed),
                roundedBackground(
                    color = PRESSED_BUTTON_BACKGROUND,
                    radiusDp = 14,
                    strokeColor = FOCUS_COLOR,
                    strokeWidthDp = 1,
                ),
            )
            addState(
                intArrayOf(),
                roundedBackground(
                    color = BUTTON_BACKGROUND,
                    radiusDp = 14,
                    strokeColor = BORDER_COLOR,
                    strokeWidthDp = 1,
                ),
            )
        }
    }

    private fun roundedBackground(
        color: Int,
        radiusDp: Int,
        strokeColor: Int,
        strokeWidthDp: Int = 1,
    ): GradientDrawable {
        return GradientDrawable().apply {
            shape = GradientDrawable.RECTANGLE
            setColor(color)
            cornerRadius = dp(radiusDp).toFloat()
            setStroke(dp(strokeWidthDp), strokeColor)
        }
    }

    private fun dp(value: Int): Int {
        return (value * resources.displayMetrics.density).toInt()
    }

    companion object {
        private const val TAG = "TvImeDiagnostics"
        private const val INITIAL_IME_DELAY_MS = 320L
        private const val REQUEST_DELAY_MS = 80L
        private const val STATUS_REFRESH_INTERVAL_MS = 250L
        private const val STATUS_REFRESH_COUNT = 12

        private val BACKGROUND = Color.rgb(7, 8, 12)
        private val CARD_BACKGROUND = Color.rgb(20, 24, 33)
        private val INPUT_BACKGROUND = Color.rgb(18, 21, 29)
        private val INPUT_FOCUSED_BACKGROUND = Color.rgb(30, 40, 60)
        private val BUTTON_BACKGROUND = Color.rgb(30, 35, 46)
        private val FOCUSED_BUTTON_BACKGROUND = Color.rgb(43, 61, 88)
        private val PRESSED_BUTTON_BACKGROUND = Color.rgb(37, 49, 68)
        private val BORDER_COLOR = Color.rgb(63, 70, 86)
        private val FOCUS_COLOR = Color.rgb(138, 180, 255)
        private val SECONDARY_TEXT = Color.rgb(178, 185, 201)
        private val MUTED_TEXT = Color.rgb(126, 134, 151)
        private val SUCCESS = Color.rgb(110, 220, 168)
        private val WARNING = Color.rgb(255, 190, 104)
    }
}
