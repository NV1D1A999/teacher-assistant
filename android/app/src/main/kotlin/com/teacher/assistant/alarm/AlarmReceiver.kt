package com.teacher.assistant.alarm

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.RingtoneManager
import android.os.Build
import androidx.core.app.NotificationCompat
import com.teacher.assistant.MainActivity

// 第四阶段 — 闹钟触发时发通知。内容由 Flutter 侧拼好放进 extras，
// 含课程名、上课时间、班级、教室与全部待准备材料（未准备的也列出）。
// 点击通知打开 MainActivity 并带 occurrenceId，应用内跳到对应课程。
class AlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val title = intent.getStringExtra(AlarmScheduler.EXTRA_TITLE) ?: "上课提醒"
        val body = intent.getStringExtra(AlarmScheduler.EXTRA_BODY) ?: ""
        val occurrenceId = intent.getIntExtra(AlarmScheduler.EXTRA_OCCURRENCE_ID, -1)
        val requestCode = intent.getIntExtra(AlarmScheduler.EXTRA_REQUEST_CODE, 0)

        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val channelId = "lesson_reminders"
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            // v1.0.4：提醒必须能听见。2026-12-02 22:00 真机测试：通知到了但没声音没震动。
            // 通知渠道建好后系统不让改设置，所以先删旧渠道再重建，把声音+震动写死进去
            // （之前只依赖默认值，在 ColorOS 上没响）。删掉重建会重置用户对该渠道的手动设置，
            // 对上课提醒来说可以接受。
            nm.deleteNotificationChannel(channelId)
            val soundUri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
            val audioAttrs = AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_NOTIFICATION)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build()
            val channel = NotificationChannel(
                channelId, "上课提醒",
                NotificationManager.IMPORTANCE_HIGH,
            ).apply {
                description = "课前提醒与每晚明日课程汇总"
                setSound(soundUri, audioAttrs)
                vibrationPattern = longArrayOf(0, 500, 200, 500, 200, 500)
                enableVibration(true)
            }
            nm.createNotificationChannel(channel)
        }
        val openIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra(AlarmScheduler.EXTRA_OCCURRENCE_ID, occurrenceId)
        }
        val pi = PendingIntent.getActivity(
            context, requestCode, openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val notification = NotificationCompat.Builder(context, channelId)
            .setSmallIcon(android.R.drawable.ic_dialog_info)
            .setContentTitle(title)
            .setContentText(body.lines().firstOrNull() ?: body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setSound(RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION))
            .setVibrate(longArrayOf(0, 500, 200, 500, 200, 500))
            .setDefaults(NotificationCompat.DEFAULT_ALL)
            .setAutoCancel(true)
            .setContentIntent(pi)
            .build()
        nm.notify(requestCode, notification)
    }
}
