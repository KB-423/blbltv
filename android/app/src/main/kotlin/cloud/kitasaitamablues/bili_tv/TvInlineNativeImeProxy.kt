package cloud.kitasaitamablues.bili_tv

import android.app.Activity
import android.content.Context
import android.graphics.Color
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.text.Editable
import android.text.InputType
import android.text.TextWatcher
import android.util.Log
import android.view.KeyEvent
import android.view.View
import android.view.ViewGroup
import android.view.WindowInsets
import android.view.inputmethod.EditorInfo
import android.view.inputmethod.InputMethodManager
import android.widget.EditText
import android.widget.FrameLayout
import io.flutter.embedding.android.FlutterView

/**
 * Invisible 1x1 native Android EditText mounted inside the Activity content root.
 *
 * Keeps a single in-place visual search box in Flutter while giving TV IMEs (such as
 * Sogou TV IME) a genuine Android EditText InputConnection. Supports real-time text sync,
 * IME search submission, and D-pad / Back focus exit back to Flutter.
 */
class TvInlineNativeImeProxy(
    private val activity: Activity,
    private val onTextChanged: (String) -> Unit,
    private val onSubmit: (String) -> Unit,
    private val onExit: (String) -> Unit,
) {
    private val mainHandler = Handler(Looper.getMainLooper())
    private val imm = activity.getSystemService(Context.INPUT_METHOD_SERVICE) as? InputMethodManager
    private var proxyEditText: EditText? = null
    private var isActive = false
    private var isSyncingFromFlutter = false

    /**
     * 预挂载 1x1 透明代理 EditText，避免首次点击搜索框时向 contentRoot 动态 addView
     * 触发整个 FlutterView 宿主重排。
     */
    fun preAttach() {
        if (activity.isFinishing || activity.isDestroyed) return
        ensureEditText()
    }

    fun start(initialText: String): Boolean {
        if (activity.isFinishing || activity.isDestroyed || imm == null) {
            return false
        }
        val input = ensureEditText() ?: return false
        mainHandler.removeCallbacksAndMessages(null)
        isActive = true

        input.visibility = View.VISIBLE
        input.isFocusable = true
        input.isFocusableInTouchMode = true

        isSyncingFromFlutter = true
        input.setText(initialText)
        input.setSelection(initialText.length)
        isSyncingFromFlutter = false

        input.requestFocus()
        scheduleShowIme(input)
        return true
    }

    fun stop() {
        mainHandler.removeCallbacksAndMessages(null)
        val input = proxyEditText
        val wasActive = isActive
        isActive = false
        if (input != null) {
            imm?.hideSoftInputFromWindow(input.windowToken, 0)
            input.clearFocus()
            input.isFocusable = false
            input.isFocusableInTouchMode = false
            input.visibility = View.INVISIBLE
        }
        if (wasActive) {
            restoreFlutterFocus()
        }
    }

    fun dispose() {
        stop()
        val input = proxyEditText
        if (input != null) {
            (input.parent as? ViewGroup)?.removeView(input)
        }
        proxyEditText = null
    }

    private fun ensureEditText(): EditText? {
        proxyEditText?.let { return it }
        val contentRoot = activity.findViewById<ViewGroup>(android.R.id.content) ?: return null
        val input = EditText(activity).apply {
            alpha = 0f
            background = null
            setTextColor(Color.TRANSPARENT)
            setHintTextColor(Color.TRANSPARENT)
            isCursorVisible = false
            isSingleLine = true
            maxLines = 1
            inputType = InputType.TYPE_CLASS_TEXT or InputType.TYPE_TEXT_VARIATION_NORMAL
            imeOptions = EditorInfo.IME_ACTION_SEARCH or EditorInfo.IME_FLAG_NO_EXTRACT_UI
            isFocusable = false
            isFocusableInTouchMode = false
            visibility = View.INVISIBLE

            addTextChangedListener(object : TextWatcher {
                override fun beforeTextChanged(s: CharSequence?, start: Int, count: Int, after: Int) = Unit
                override fun onTextChanged(s: CharSequence?, start: Int, before: Int, count: Int) = Unit
                override fun afterTextChanged(s: Editable?) {
                    if (!isActive || isSyncingFromFlutter) return
                    onTextChanged(s?.toString().orEmpty())
                }
            })

            setOnEditorActionListener { _, actionId, event ->
                val isSubmit = actionId == EditorInfo.IME_ACTION_SEARCH ||
                    actionId == EditorInfo.IME_ACTION_DONE ||
                    actionId == EditorInfo.IME_ACTION_GO ||
                    (event != null && event.keyCode == KeyEvent.KEYCODE_ENTER && event.action == KeyEvent.ACTION_DOWN)
                if (isSubmit && isActive) {
                    val text = text?.toString().orEmpty()
                    stop()
                    onSubmit(text)
                    true
                } else {
                    false
                }
            }

            setOnKeyListener { _, keyCode, event ->
                if (!isActive || event.action != KeyEvent.ACTION_DOWN) {
                    return@setOnKeyListener false
                }
                val direction = when (keyCode) {
                    KeyEvent.KEYCODE_DPAD_UP -> "up"
                    KeyEvent.KEYCODE_DPAD_DOWN -> "down"
                    KeyEvent.KEYCODE_DPAD_LEFT -> "left"
                    KeyEvent.KEYCODE_DPAD_RIGHT -> "right"
                    KeyEvent.KEYCODE_BACK -> "back"
                    else -> null
                }
                if (direction != null) {
                    stop()
                    onExit(direction)
                    true
                } else {
                    false
                }
            }
        }

        contentRoot.addView(
            input,
            FrameLayout.LayoutParams(1, 1),
        )
        proxyEditText = input
        return input
    }

    private fun scheduleShowIme(input: EditText) {
        mainHandler.postDelayed(
            {
                if (!isActive || activity.isFinishing || activity.isDestroyed) return@postDelayed
                input.requestFocus()
                val implicit = imm?.showSoftInput(input, InputMethodManager.SHOW_IMPLICIT) == true
                Log.i(TAG, "inline showSoftInput(SHOW_IMPLICIT) accepted=$implicit active=${imm?.isActive(input)}")
                if (!implicit) {
                    mainHandler.postDelayed(
                        {
                            if (!isActive || activity.isFinishing || activity.isDestroyed) return@postDelayed
                            if (!isImeVisible(input)) {
                                input.requestFocus()
                                val forced = imm?.showSoftInput(input, InputMethodManager.SHOW_FORCED) == true
                                Log.i(TAG, "inline showSoftInput(SHOW_FORCED) accepted=$forced active=${imm?.isActive(input)}")
                            }
                        },
                        FORCED_FALLBACK_DELAY_MS,
                    )
                }
            },
            INITIAL_SHOW_DELAY_MS,
        )
    }

    private fun restoreFlutterFocus() {
        val contentRoot = activity.findViewById<View>(android.R.id.content) ?: return
        findFlutterView(contentRoot)?.requestFocus()
    }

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

    companion object {
        private const val TAG = "TvInlineNativeIme"
        private const val INITIAL_SHOW_DELAY_MS = 100L
        private const val FORCED_FALLBACK_DELAY_MS = 260L
    }
}
