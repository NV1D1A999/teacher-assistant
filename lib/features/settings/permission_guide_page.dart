// 第四阶段 — OPPO / ColorOS 15 权限引导页
// 逐项检查并引导：通知权限（Android 13+）、精确闹钟（Android 12+）、
// 电池优化（忽略电池优化）、后台运行、自启动（系统支持时）、开机恢复。
// 必须如实区分三种情况，不向用户保证强制停止后闹钟仍触发：
//  1. 普通后台清理（划掉应用）：AlarmManager 已安排的闹钟不受影响，会响。
//  2. 进程被系统回收（内存不足）：同上，已安排的闹钟由系统保管，会响。
//  3. 用户主动“强制停止”：系统会清除全部闹钟与广播，直到下次手动打开应用才恢复。
//     这是 Android 的行为，本应用绕不过。
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

class PermissionGuidePage extends StatefulWidget {
  const PermissionGuidePage({super.key});

  @override
  State<PermissionGuidePage> createState() => _PermissionGuidePageState();
}

class _PermissionGuidePageState extends State<PermissionGuidePage> {
  bool _notification = false;
  bool _batteryIgnored = false;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final n = await Permission.notification.status;
    final b = await Permission.ignoreBatteryOptimizations.status;
    setState(() {
      _notification = n.isGranted;
      _batteryIgnored = b.isGranted;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('权限引导')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SwitchListTile(
            title: const Text('通知权限'),
            subtitle: const Text('不给就收不到任何提醒（Android 13 及以上必须授权）'),
            value: _notification,
            onChanged: (_) async {
              await Permission.notification.request();
              await _refresh();
            },
          ),
          SwitchListTile(
            title: const Text('忽略电池优化'),
            subtitle: const Text('OPPO 省电策略可能推迟闹钟，忽略后更稳'),
            value: _batteryIgnored,
            onChanged: (_) async {
              await Permission.ignoreBatteryOptimizations.request();
              await _refresh();
            },
          ),
          const ListTile(
            title: Text('精确闹钟权限'),
            subtitle: Text('本应用安装时系统已自动授予精确闹钟权限，无需手动开启，也不会出现在系统“闹钟与提醒”列表里——找不到是正常的。如果以后提醒总是晚几分钟，说明走了 15 分钟窗口闹钟兜底。'),
          ),
          const ListTile(
            title: Text('后台运行与自启动（OPPO）'),
            subtitle: Text('设置 → 应用 → 教师助手 → 耗电管理 → 允许后台运行；自启动管理里允许自启动（系统支持时才有此项）。'),
          ),
          const ListTile(
            title: Text('开机后恢复提醒'),
            subtitle: Text('重启手机后，应用会在开机时自动重新安排未来 14 天的提醒，无需手动打开。'),
          ),
          const Card(
            child: Padding(
              padding: EdgeInsets.all(12),
              child: Text(
                '重要说明：普通后台清理和系统回收内存不会影响已安排的闹钟；'
                '但如果你在系统设置里点了“强制停止”，系统会清除全部闹钟，'
                '直到你下次手动打开应用才会恢复。这是 Android 的规定，任何应用都绕不过，'
                '请不要用强制停止来关应用。',
              ),
            ),
          ),
          FilledButton(
            onPressed: _refresh,
            child: const Text('重新检查'),
          ),
        ],
      ),
    );
  }
}
