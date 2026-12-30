package com.raff.raff

import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val channelName = "com.raff.reader/focus"
    private var previousInterruptionFilter: Int? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                when (call.method) {
                    "hasDndPermission" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                            result.success(nm.isNotificationPolicyAccessGranted)
                        } else {
                            result.success(false)
                        }
                    }
                    "openDndSettings" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                            val intent = Intent(Settings.ACTION_NOTIFICATION_POLICY_ACCESS_SETTINGS)
                            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            startActivity(intent)
                        }
                        result.success(null)
                    }
                    "setDnd" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: false
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M &&
                            nm.isNotificationPolicyAccessGranted
                        ) {
                            if (enabled) {
                                // Capture user's existing filter so we restore it faithfully
                                if (previousInterruptionFilter == null) {
                                    previousInterruptionFilter = nm.currentInterruptionFilter
                                }
                                nm.setInterruptionFilter(
                                    NotificationManager.INTERRUPTION_FILTER_PRIORITY
                                )
                                result.success(true)
                            } else {
                                val restoreFilter = previousInterruptionFilter
                                previousInterruptionFilter = null
                                if (restoreFilter != null) {
                                    nm.setInterruptionFilter(restoreFilter)
                                    result.success(true)
                                } else {
                                    result.success(false)
                                }
                            }
                        } else {
                            result.success(false)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
