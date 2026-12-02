package com.teacher.assistant.alarm

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor

// 第四阶段 — 开机 / 时间 / 时区变化 / 应用更新后恢复提醒。
// 做法：起一个无界面 FlutterEngine，跑 Dart 入口，
// 由 Dart 侧读 Drift 数据库、重新算未来 14 天的提醒并调 AlarmScheduler 安排。
// 诚实说明：用户主动“强制停止”应用后，系统会停掉本广播与已安排的闹钟，
// 直到用户下次手动打开应用才会恢复——这是 Android 的行为，应用绕不过，
// 设置页必须如实写，不作保证。
class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.action
        if (action != Intent.ACTION_BOOT_COMPLETED &&
            action != Intent.ACTION_TIME_CHANGED &&
            action != Intent.ACTION_TIMEZONE_CHANGED &&
            action != Intent.ACTION_MY_PACKAGE_REPLACED
        ) return
        try {
            val engine = FlutterEngine(context)
            engine.dartExecutor.executeDartEntrypoint(
                DartExecutor.DartEntrypoint.createDefault(),
            )
            // Dart 侧 main() 启动时会调 ReminderService.rescheduleAll()；
            // 为避免常驻引擎，3 秒后销毁；若超时，下次打开应用时 main() 还会再跑一次。
            android.os.Handler(android.os.Looper.getMainLooper()).postDelayed(
                { engine.destroy() },
                3000,
            )
        } catch (_: Exception) {
            // 开机恢复失败不崩溃：下次打开应用时 main() 会重新安排。
        }
    }
}
