package com.teacher.assistant

import android.app.AlarmManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import com.teacher.assistant.alarm.AlarmScheduler

// 第四阶段 — MethodChannel 桥：Dart 侧 ReminderService 调原生 AlarmManager。
// 方法：scheduleAlarm / cancelAlarm / canScheduleExactAlarms / openExactAlarmSettings。
class MainActivity : FlutterActivity() {
    private val channelName = "teacher_assistant/alarm"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "scheduleAlarm" -> {
                        val requestCode = call.argument<Int>("requestCode") ?: 0
                        val triggerAt = call.argument<Long>("triggerAtMillis") ?: 0L
                        val title = call.argument<String>("title") ?: "上课提醒"
                        val body = call.argument<String>("body") ?: ""
                        val occurrenceId = call.argument<Int>("occurrenceId") ?: -1
                        val type = call.argument<String>("type") ?: "lesson"
                        AlarmScheduler.schedule(
                            applicationContext, requestCode, triggerAt,
                            title, body, occurrenceId, type,
                        )
                        result.success(null)
                    }
                    "cancelAlarm" -> {
                        val requestCode = call.argument<Int>("requestCode") ?: 0
                        AlarmScheduler.cancel(applicationContext, requestCode)
                        result.success(null)
                    }
                    "canScheduleExactAlarms" -> {
                        val am = getSystemService(Context.ALARM_SERVICE) as AlarmManager
                        val can = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                            am.canScheduleExactAlarms()
                        } else true
                        result.success(can)
                    }
                    "openExactAlarmSettings" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                            val intent = Intent(
                                Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM,
                                Uri.parse("package:$packageName"),
                            )
                            startActivity(intent)
                        }
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
