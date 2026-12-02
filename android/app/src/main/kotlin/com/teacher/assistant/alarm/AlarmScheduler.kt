package com.teacher.assistant.alarm

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build

// 第四阶段 — 原生精确闹钟调度（Flutter 侧通过 MethodChannel 调这里）
// 规则：
//  1. 优先 setExactAndAllowWhileIdle（Doze 下也能响）；
//     若系统拒了精确闹钟（canScheduleExactAlarms()==false），
//     退回 setWindow(窗口 15 分钟)兜底，并在设置页提示用户去开精确闹钟。
//  2. 同一 requestCode 先 cancel 再 schedule，保证幂等，不重复通知。
//  3. 通知内容（课程名/时间/班级/教室/材料）由 Flutter 侧算好放进 Intent extras，
//     Receiver 只负责按 extras 发通知，不读数据库。
object AlarmScheduler {
    const val EXTRA_REQUEST_CODE = "requestCode"
    const val EXTRA_TITLE = "title"
    const val EXTRA_BODY = "body"
    const val EXTRA_OCCURRENCE_ID = "occurrenceId"
    const val EXTRA_TYPE = "type" // lesson / daily_summary

    fun schedule(
        context: Context,
        requestCode: Int,
        triggerAtMillis: Long,
        title: String,
        body: String,
        occurrenceId: Int,
        type: String,
    ) {
        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = Intent(context, AlarmReceiver::class.java).apply {
            putExtra(EXTRA_REQUEST_CODE, requestCode)
            putExtra(EXTRA_TITLE, title)
            putExtra(EXTRA_BODY, body)
            putExtra(EXTRA_OCCURRENCE_ID, occurrenceId)
            putExtra(EXTRA_TYPE, type)
        }
        val pi = PendingIntent.getBroadcast(
            context, requestCode, intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        am.cancel(pi)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            if (am.canScheduleExactAlarms()) {
                am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMillis, pi)
                return
            }
            // 精确闹钟被拒：窗口闹钟兜底（15 分钟窗口），总比不响好。
            am.setWindow(AlarmManager.RTC_WAKEUP, triggerAtMillis, 15 * 60 * 1000L, pi)
        } else {
            am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMillis, pi)
        }
    }

    fun cancel(context: Context, requestCode: Int) {
        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = Intent(context, AlarmReceiver::class.java)
        val pi = PendingIntent.getBroadcast(
            context, requestCode, intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        am.cancel(pi)
        pi.cancel()
    }
}
