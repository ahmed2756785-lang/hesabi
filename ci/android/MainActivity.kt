package com.hesabi.hesabi

import android.app.Activity
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.Build
import android.os.Bundle
import android.telephony.SmsManager
import android.view.WindowManager
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Sends SMS through SmsManager and reports real results back to Flutter:
 * - "send" returns "sent" once the network accepted every part, or "failed".
 * - "delivery" is pushed later when the carrier reports delivery.
 */
class MainActivity : FlutterFragmentActivity() {

    private companion object {
        const val CHANNEL = "hesabi/sms"
        const val ACTION_SENT = "com.hesabi.SMS_SENT"
        const val ACTION_DELIVERED = "com.hesabi.SMS_DELIVERED"
    }

    private class Pending(val result: MethodChannel.Result, val parts: Int) {
        var sentOk = 0
        var sentFailed = 0
        var delivered = 0
        var replied = false
    }

    private lateinit var channel: MethodChannel
    private val pending = HashMap<String, Pending>()
    private var requestSeq = 1000

    private val receiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            val id = intent.getStringExtra("id") ?: return
            val p = pending[id] ?: return
            when (intent.action) {
                ACTION_SENT -> {
                    if (resultCode == Activity.RESULT_OK) p.sentOk++ else p.sentFailed++
                    if (!p.replied && p.sentOk + p.sentFailed == p.parts) {
                        p.replied = true
                        p.result.success(if (p.sentFailed == 0) "sent" else "failed")
                        if (p.sentFailed > 0) pending.remove(id)
                    }
                }
                ACTION_DELIVERED -> {
                    if (resultCode == Activity.RESULT_OK) p.delivered++
                    if (p.delivered == p.parts) {
                        pending.remove(id)
                        channel.invokeMethod("delivery", mapOf("id" to id, "status" to "delivered"))
                    }
                }
            }
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // The screens show customers' debts: block screenshots, screen
        // recording and the preview in the recent-apps list.
        window.setFlags(
            WindowManager.LayoutParams.FLAG_SECURE,
            WindowManager.LayoutParams.FLAG_SECURE
        )
        val filter = IntentFilter().apply {
            addAction(ACTION_SENT)
            addAction(ACTION_DELIVERED)
        }
        ContextCompat.registerReceiver(this, receiver, filter, ContextCompat.RECEIVER_NOT_EXPORTED)
    }

    override fun onDestroy() {
        try {
            unregisterReceiver(receiver)
        } catch (_: Exception) {
        }
        super.onDestroy()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        channel.setMethodCallHandler { call, result ->
            if (call.method == "send") {
                val phone = call.argument<String>("phone")
                val message = call.argument<String>("message")
                val id = call.argument<String>("id")
                if (phone == null || message == null || id == null) {
                    result.error("bad_args", "phone, message and id are required", null)
                } else {
                    send(phone, message, id, result)
                }
            } else {
                result.notImplemented()
            }
        }
    }

    private fun send(phone: String, message: String, id: String, result: MethodChannel.Result) {
        try {
            val sms = smsManager()
            val parts = sms.divideMessage(message)
            val count = parts.size
            val base = requestSeq
            requestSeq += count * 2

            val sentIntents = ArrayList<PendingIntent>()
            val deliveredIntents = ArrayList<PendingIntent>()
            for (i in 0 until count) {
                sentIntents.add(broadcast(ACTION_SENT, id, base + i))
                deliveredIntents.add(broadcast(ACTION_DELIVERED, id, base + count + i))
            }

            pending[id] = Pending(result, count)
            if (count == 1) {
                sms.sendTextMessage(phone, null, message, sentIntents[0], deliveredIntents[0])
            } else {
                sms.sendMultipartTextMessage(phone, null, parts, sentIntents, deliveredIntents)
            }
        } catch (e: Exception) {
            pending.remove(id)
            result.success("failed")
        }
    }

    private fun broadcast(action: String, id: String, code: Int): PendingIntent {
        val intent = Intent(action).setPackage(packageName).putExtra("id", id)
        return PendingIntent.getBroadcast(
            this,
            code,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }

    @Suppress("DEPRECATION")
    private fun smsManager(): SmsManager =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            getSystemService(SmsManager::class.java) ?: SmsManager.getDefault()
        } else {
            SmsManager.getDefault()
        }
}
