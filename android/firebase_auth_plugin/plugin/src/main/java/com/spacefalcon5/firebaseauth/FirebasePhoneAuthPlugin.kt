package com.spacefalcon5.firebaseauth

import android.app.Activity
import android.Manifest
import android.content.pm.PackageManager
import android.os.Build
import com.google.firebase.FirebaseApp
import com.google.firebase.FirebaseException
import com.google.firebase.FirebaseOptions
import com.google.firebase.auth.FirebaseAuth
import com.google.firebase.auth.PhoneAuthOptions
import com.google.firebase.auth.PhoneAuthProvider
import com.google.firebase.messaging.FirebaseMessaging
import com.google.firebase.auth.PhoneAuthCredential
import org.godotengine.godot.Godot
import org.godotengine.godot.plugin.GodotPlugin
import org.godotengine.godot.plugin.SignalInfo
import org.godotengine.godot.plugin.UsedByGodot
import java.util.concurrent.TimeUnit

class FirebasePhoneAuthPlugin(godot: Godot) : GodotPlugin(godot) {
    private var verificationId: String = ""

    override fun getPluginName(): String = "FirebasePhoneAuth"

    override fun getPluginSignals(): Set<SignalInfo> = setOf(
        SignalInfo("phone_otp_sent", String::class.java),
        SignalInfo("phone_auth_success", String::class.java, String::class.java, String::class.java),
        SignalInfo("phone_auth_failed", String::class.java),
        SignalInfo("phone_otp_auto_verified", String::class.java),
        SignalInfo("fcm_token_received", String::class.java),
        SignalInfo("fcm_token_failed", String::class.java),
        SignalInfo("fcm_topic_subscribed", String::class.java),
        SignalInfo("fcm_topic_failed", String::class.java)
    )

    private fun firebaseAuth(): FirebaseAuth? {
        val activity: Activity = getActivity() ?: return null
        if (FirebaseApp.getApps(activity).isEmpty()) {
            val options = FirebaseOptions.Builder()
                .setApplicationId("1:682855075226:android:179856d401754f5360be23")
                .setApiKey("AIzaSyCHnyj-fKmb-PwhByP3xW7IjRflsIQYzmM")
                .setProjectId("space-falcon-5")
                .setGcmSenderId("682855075226")
                .setStorageBucket("space-falcon-5.firebasestorage.app")
                .build()
            FirebaseApp.initializeApp(activity, options) ?: return null
        }
        return FirebaseAuth.getInstance()
    }

    @UsedByGodot
    fun subscribeToAllNotifications() {
        val activity = getActivity()
        if (activity == null || firebaseAuth() == null) {
            emitSignal("fcm_topic_failed", "Firebase is not initialized.")
            return
        }
        if (Build.VERSION.SDK_INT >= 33 &&
            activity.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
            activity.requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 7305)
        }
        FirebaseMessaging.getInstance().subscribeToTopic("all_players")
            .addOnSuccessListener { emitSignal("fcm_topic_subscribed", "all_players") }
            .addOnFailureListener { error ->
                emitSignal("fcm_topic_failed", error.localizedMessage ?: "Could not subscribe to notifications.")
            }
    }

    @UsedByGodot
    fun requestFcmToken() {
        val activity = getActivity()
        if (activity == null) {
            emitSignal("fcm_token_failed", "Android activity is not available.")
            return
        }
        if (firebaseAuth() == null) {
            emitSignal("fcm_token_failed", "Firebase is not initialized.")
            return
        }
        FirebaseMessaging.getInstance().token
            .addOnSuccessListener { token ->
                if (token.isNullOrBlank()) {
                    emitSignal("fcm_token_failed", "Firebase returned an empty messaging token.")
                } else {
                    emitSignal("fcm_token_received", token)
                }
            }
            .addOnFailureListener { error ->
                emitSignal("fcm_token_failed", error.localizedMessage ?: "Could not retrieve FCM token.")
            }
    }

    @UsedByGodot
    fun restoreSession() {
        val auth = firebaseAuth()
        val user = auth?.currentUser
        if (user == null) {
            emitSignal("phone_auth_failed", "No saved Firebase phone session was found.")
            return
        }
        user.getIdToken(true).addOnSuccessListener { tokenResult ->
            emitSignal("phone_auth_success", user.uid, tokenResult.token ?: "", "")
        }.addOnFailureListener { error ->
            emitSignal("phone_auth_failed", error.localizedMessage ?: "Could not restore Firebase session.")
        }
    }

    @UsedByGodot
    fun sendPhoneOtp(phoneNumber: String) {
        val activity = getActivity()
        val auth = firebaseAuth()
        if (activity == null || auth == null) {
            emitSignal("phone_auth_failed", "Firebase is not initialized. Check google-services.json and Android Gradle setup.")
            return
        }
        val callbacks = object : PhoneAuthProvider.OnVerificationStateChangedCallbacks() {
            override fun onVerificationCompleted(credential: PhoneAuthCredential) {
                signInWithCredential(credential)
                emitSignal("phone_otp_auto_verified", "Firebase automatically verified this device.")
            }

            override fun onVerificationFailed(error: FirebaseException) {
                emitSignal("phone_auth_failed", error.localizedMessage ?: "Phone verification failed.")
            }

            override fun onCodeSent(id: String, token: PhoneAuthProvider.ForceResendingToken) {
                verificationId = id
                emitSignal("phone_otp_sent", id)
            }
        }
        val options = PhoneAuthOptions.newBuilder(auth)
            .setPhoneNumber(phoneNumber)
            .setTimeout(60L, TimeUnit.SECONDS)
            .setActivity(activity)
            .setCallbacks(callbacks)
            .build()
        PhoneAuthProvider.verifyPhoneNumber(options)
    }

    @UsedByGodot
    fun verifyPhoneOtp(smsCode: String) {
        if (verificationId.isBlank()) {
            emitSignal("phone_auth_failed", "Request a new OTP before verifying.")
            return
        }
        val auth = firebaseAuth()
        if (auth == null) {
            emitSignal("phone_auth_failed", "Firebase is not initialized.")
            return
        }
        val credential = PhoneAuthProvider.getCredential(verificationId, smsCode)
        signInWithCredential(credential)
    }

    private fun signInWithCredential(credential: PhoneAuthCredential) {
        val auth = firebaseAuth()
        if (auth == null) {
            emitSignal("phone_auth_failed", "Firebase is not initialized.")
            return
        }
        auth.signInWithCredential(credential)
            .addOnSuccessListener { result ->
                val user = result.user
                if (user == null) {
                    emitSignal("phone_auth_failed", "Firebase returned no user.")
                    return@addOnSuccessListener
                }
                user.getIdToken(true).addOnSuccessListener { tokenResult ->
                    val idToken = tokenResult.token ?: ""
                    // Firebase SDK manages refresh tokens internally; it does not expose the raw token on FirebaseUser.
                    val refreshToken = ""
                    emitSignal("phone_auth_success", user.uid, idToken, refreshToken)
                }.addOnFailureListener { error ->
                    emitSignal("phone_auth_failed", error.localizedMessage ?: "Could not obtain Firebase ID token.")
                }
            }
            .addOnFailureListener { error ->
                emitSignal("phone_auth_failed", error.localizedMessage ?: "OTP verification failed.")
            }
    }
}
