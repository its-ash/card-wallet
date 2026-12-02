package com.itsash.card

import android.content.Intent
import android.os.Build
import android.provider.Settings
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import androidx.biometric.BiometricManager
import androidx.biometric.BiometricPrompt
import androidx.core.content.ContextCompat
import androidx.fragment.app.FragmentActivity
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

class KeystoreException(val code: String, message: String) : Exception(message)

/**
 * Hardware-backed Android Keystore AES-256-GCM sealing + BiometricPrompt gate.
 *
 * The Vault Master Key (VMK) is wrapped by a non-exportable Android Keystore key
 * so encrypted files copied off the phone cannot be decrypted externally.
 * Access to the app always passes through Android BiometricPrompt (fingerprint).
 */
class KeystoreKeys(private val activity: FragmentActivity) {
    private val keyStore: KeyStore = KeyStore.getInstance(PROVIDER).apply { load(null) }

    fun biometricStatus(): String {
        val manager = BiometricManager.from(activity)
        val bio = manager.canAuthenticate(
            BiometricManager.Authenticators.BIOMETRIC_STRONG or
                BiometricManager.Authenticators.BIOMETRIC_WEAK,
        )
        return when (bio) {
            BiometricManager.BIOMETRIC_SUCCESS -> "available"
            BiometricManager.BIOMETRIC_ERROR_NONE_ENROLLED -> {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R &&
                    manager.canAuthenticate(BiometricManager.Authenticators.DEVICE_CREDENTIAL) ==
                    BiometricManager.BIOMETRIC_SUCCESS
                ) {
                    "credential_only"
                } else {
                    "none_enrolled"
                }
            }
            else -> {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R &&
                    manager.canAuthenticate(BiometricManager.Authenticators.DEVICE_CREDENTIAL) ==
                    BiometricManager.BIOMETRIC_SUCCESS
                ) {
                    "credential_only"
                } else {
                    "unavailable"
                }
            }
        }
    }

    fun authenticate(title: String, subtitle: String, done: (Result<Boolean>) -> Unit) {
        val status = biometricStatus()
        if (status == "none_enrolled" || status == "unavailable") {
            done(Result.failure(KeystoreException("not_enrolled", "Enroll a fingerprint or screen lock in Android Settings.")))
            return
        }

        val callback = object : BiometricPrompt.AuthenticationCallback() {
            override fun onAuthenticationSucceeded(result: BiometricPrompt.AuthenticationResult) {
                done(Result.success(true))
            }

            override fun onAuthenticationError(errorCode: Int, errString: CharSequence) {
                val cancelled = errorCode == BiometricPrompt.ERROR_USER_CANCELED ||
                    errorCode == BiometricPrompt.ERROR_NEGATIVE_BUTTON ||
                    errorCode == BiometricPrompt.ERROR_CANCELED
                val notEnrolled = errorCode == BiometricPrompt.ERROR_NO_BIOMETRICS ||
                    errorCode == BiometricPrompt.ERROR_NO_DEVICE_CREDENTIAL
                val code = when {
                    cancelled -> "cancelled"
                    notEnrolled -> "not_enrolled"
                    else -> "failed"
                }
                done(Result.failure(KeystoreException(code, errString.toString())))
            }
        }

        val builder = BiometricPrompt.PromptInfo.Builder()
            .setTitle(title)
            .setSubtitle(subtitle)
            .setConfirmationRequired(false)

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            builder.setAllowedAuthenticators(
                BiometricManager.Authenticators.BIOMETRIC_STRONG or
                    BiometricManager.Authenticators.BIOMETRIC_WEAK or
                    BiometricManager.Authenticators.DEVICE_CREDENTIAL,
            )
        } else {
            @Suppress("DEPRECATION")
            builder.setDeviceCredentialAllowed(true)
        }

        try {
            BiometricPrompt(activity, ContextCompat.getMainExecutor(activity), callback)
                .authenticate(builder.build())
        } catch (e: Exception) {
            done(Result.failure(KeystoreException("failed", e.message ?: "Biometric prompt failed.")))
        }
    }

    fun openSecuritySettings() {
        val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            Intent(Settings.ACTION_BIOMETRIC_ENROLL).apply {
                putExtra(
                    Settings.EXTRA_BIOMETRIC_AUTHENTICATORS_ALLOWED,
                    BiometricManager.Authenticators.BIOMETRIC_STRONG or
                        BiometricManager.Authenticators.BIOMETRIC_WEAK,
                )
            }
        } else {
            Intent(Settings.ACTION_SECURITY_SETTINGS)
        }
        try {
            activity.startActivity(intent)
        } catch (_: Exception) {
            activity.startActivity(Intent(Settings.ACTION_SECURITY_SETTINGS))
        }
    }

    fun seal(plain: ByteArray): ByteArray {
        if (!keyStore.containsAlias(DEVICE_ALIAS)) createDeviceKey()
        val cipher = Cipher.getInstance(TRANSFORMATION).apply {
            init(Cipher.ENCRYPT_MODE, secretKey(DEVICE_ALIAS))
        }
        return pack(cipher.iv, cipher.doFinal(plain))
    }

    fun unseal(sealed: ByteArray): ByteArray {
        try {
            val (iv, body) = unpack(sealed)
            val cipher = Cipher.getInstance(TRANSFORMATION).apply {
                init(Cipher.DECRYPT_MODE, secretKey(DEVICE_ALIAS), GCMParameterSpec(TAG_BITS, iv))
            }
            return cipher.doFinal(body)
        } catch (_: Exception) {
            throw KeystoreException("device_key", "The device key could not unlock the card vault.")
        }
    }

    private fun createDeviceKey() {
        val spec = KeyGenParameterSpec.Builder(
            DEVICE_ALIAS,
            KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT,
        )
            .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
            .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
            .setKeySize(256)
            .build()
        KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, PROVIDER)
            .apply { init(spec) }
            .generateKey()
    }

    private fun secretKey(alias: String): SecretKey =
        (keyStore.getKey(alias, null) as? SecretKey)
            ?: throw KeystoreException("device_key", "Missing vault key.")

    private fun pack(iv: ByteArray, body: ByteArray): ByteArray =
        byteArrayOf(iv.size.toByte()) + iv + body

    private fun unpack(blob: ByteArray): Pair<ByteArray, ByteArray> {
        val ivLength = blob[0].toInt() and 0xFF
        return blob.copyOfRange(1, 1 + ivLength) to blob.copyOfRange(1 + ivLength, blob.size)
    }

    private companion object {
        const val PROVIDER = "AndroidKeyStore"
        const val DEVICE_ALIAS = "card_device_v1"
        const val TRANSFORMATION = "AES/GCM/NoPadding"
        const val TAG_BITS = 128
    }
}
