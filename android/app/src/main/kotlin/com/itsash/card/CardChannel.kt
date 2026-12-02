package com.itsash.card

import android.app.Activity
import android.content.ClipData
import android.content.ClipDescription
import android.content.ClipboardManager
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PersistableBundle
import android.view.WindowManager
import androidx.fragment.app.FragmentActivity
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

/**
 * MethodChannel `com.itsash.card/native`.
 * Handles FLAG_SECURE, BiometricPrompt, Android Keystore sealing, backup file pick,
 * and sensitive clipboard copy with automatic expiration.
 */
class CardChannel(
    private val activity: FragmentActivity,
    messenger: BinaryMessenger,
) : MethodChannel.MethodCallHandler {

    private val keys = KeystoreKeys(activity)
    private val handler = Handler(Looper.getMainLooper())
    private val worker = Executors.newSingleThreadExecutor()
    private var clearClipboardRunnable: Runnable? = null
    private var lastCopiedSecret: String? = null
    private var pickResult: MethodChannel.Result? = null

    init {
        MethodChannel(messenger, CHANNEL).setMethodCallHandler(this)
    }

    fun dispose() {
        cancelClipboardTimer()
        lastCopiedSecret = null
        worker.shutdown()
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "setSecure" -> {
                val on = call.argument<Boolean>("on") ?: true
                val flag = WindowManager.LayoutParams.FLAG_SECURE
                if (on) activity.window.addFlags(flag) else activity.window.clearFlags(flag)
                result.success(null)
            }
            "biometricStatus" -> result.success(keys.biometricStatus())
            "authenticate" -> {
                val title = call.argument<String>("title") ?: "Unlock Card"
                val subtitle = call.argument<String>("subtitle") ?: "Use fingerprint to view your cards"
                keys.authenticate(title, subtitle) { outcome ->
                    outcome.fold(
                        onSuccess = { result.success(it) },
                        onFailure = {
                            val code = (it as? KeystoreException)?.code ?: "failed"
                            result.error(code, it.message ?: "Authentication failed", null)
                        },
                    )
                }
            }
            "openSecuritySettings" -> {
                keys.openSecuritySettings()
                result.success(null)
            }
            "deviceSeal" -> {
                val data = call.argument<ByteArray>("data")
                if (data == null) {
                    result.error("bad_args", "Missing data.", null)
                    return
                }
                try {
                    result.success(keys.seal(data))
                } catch (e: KeystoreException) {
                    result.error(e.code, e.message, null)
                } catch (e: Exception) {
                    result.error("failed", e.message ?: "Seal failed", null)
                }
            }
            "deviceUnseal" -> {
                val data = call.argument<ByteArray>("data")
                if (data == null) {
                    result.error("bad_args", "Missing data.", null)
                    return
                }
                try {
                    result.success(keys.unseal(data))
                } catch (e: KeystoreException) {
                    result.error(e.code, e.message, null)
                } catch (e: Exception) {
                    result.error("failed", e.message ?: "Unseal failed", null)
                }
            }
            "copySensitive" -> {
                val text = call.argument<String>("text")
                val clearAfterSeconds = call.argument<Int>("clearAfterSeconds") ?: 45
                if (text == null) {
                    result.error("bad_args", "Missing text.", null)
                    return
                }
                copySensitive(text, clearAfterSeconds)
                result.success(null)
            }
            "clearClipboard" -> {
                clearClipboardNow()
                result.success(null)
            }
            "pickBackupBytes" -> pickBackupFile(result)
            else -> result.notImplemented()
        }
    }

    private fun pickBackupFile(result: MethodChannel.Result) {
        if (pickResult != null) {
            result.error("busy", "A picker is already open.", null)
            return
        }
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "*/*"
        }
        pickResult = result
        try {
            activity.startActivityForResult(intent, REQUEST_PICK_BACKUP)
        } catch (e: Exception) {
            pickResult = null
            result.error("failed", e.message ?: "Could not open file picker.", null)
        }
    }

    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != REQUEST_PICK_BACKUP) return
        val res = pickResult ?: return
        pickResult = null
        val uri = if (resultCode == Activity.RESULT_OK) data?.data else null
        if (uri == null) {
            res.success(null)
            return
        }
        worker.execute {
            val outcome = runCatching {
                activity.contentResolver.openInputStream(uri)?.use { it.readBytes() }
                    ?: throw IllegalStateException("Could not read selected file.")
            }
            activity.runOnUiThread {
                outcome.fold(
                    onSuccess = { res.success(it) },
                    onFailure = { res.error("failed", it.message ?: "Read failed.", null) },
                )
            }
        }
    }

    private fun copySensitive(text: String, clearAfterSeconds: Int) {
        val clipboard = activity.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
        val clip = ClipData.newPlainText("Card", text).apply {
            description.extras = PersistableBundle().apply {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    putBoolean(ClipDescription.EXTRA_IS_SENSITIVE, true)
                } else {
                    putBoolean("android.content.extra.IS_SENSITIVE", true)
                }
            }
        }
        clipboard.setPrimaryClip(clip)
        lastCopiedSecret = text
        cancelClipboardTimer()
        if (clearAfterSeconds > 0) {
            val task = Runnable { clearClipboardIfUnchanged(text) }
            clearClipboardRunnable = task
            handler.postDelayed(task, clearAfterSeconds * 1000L)
        }
    }

    private fun clearClipboardIfUnchanged(expected: String) {
        val clipboard = activity.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
        val current = clipboard.primaryClip?.takeIf { it.itemCount > 0 }?.getItemAt(0)?.text?.toString()
        if (current == expected) {
            clearClipboardInternal(clipboard)
        }
        if (lastCopiedSecret == expected) lastCopiedSecret = null
        clearClipboardRunnable = null
    }

    private fun clearClipboardNow() {
        cancelClipboardTimer()
        lastCopiedSecret = null
        val clipboard = activity.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
        clearClipboardInternal(clipboard)
    }

    private fun clearClipboardInternal(clipboard: ClipboardManager) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            clipboard.clearPrimaryClip()
        } else {
            clipboard.setPrimaryClip(ClipData.newPlainText("", ""))
        }
    }

    private fun cancelClipboardTimer() {
        clearClipboardRunnable?.let { handler.removeCallbacks(it) }
        clearClipboardRunnable = null
    }

    private companion object {
        const val CHANNEL = "com.itsash.card/native"
        const val REQUEST_PICK_BACKUP = 4301
    }
}
