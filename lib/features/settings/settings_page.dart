// 设置：学期、提醒提前分钟数（5/10/15/30/45/60/90/120，默认 60）、
// 每晚明日汇总开关与时间（默认 20:00）、声音震动、通知优先级、
// 权限引导（通知 / 精确闹钟 / 电池优化 / 后台运行 / 自启动 / 开机恢复）、
// JSON 备份与恢复、Excel 导出。权限引导与备份恢复在第四、五阶段接通。
import 'package:flutter/material.dart';

import 'permission_guide_page.dart';
import 'reminder_diagnostics_page.dart';
import 'semester_form_page.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('设置')),
      body: ListView(
        children: [
          ListTile(
            title: const Text('学期设置'),
            subtitle: const Text('开始日期、结束日期、总周数、第一周日期'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const SemesterFormPage()),
              );
            },
          ),
          const ListTile(title: Text('提醒设置'), subtitle: Text('默认提前 60 分钟，可选 5–120 分钟')),
          ListTile(
            title: const Text('提醒诊断'),
            subtitle: const Text('精确闹钟是否可用、已安排的提醒、今天有没有课'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                    builder: (_) => const ReminderDiagnosticsPage()),
              );
            },
          ),
          const ListTile(title: Text('明日汇总'), subtitle: Text('默认每晚 20:00，可关闭、可改时间')),
          ListTile(
            title: const Text('权限引导'),
            subtitle: const Text('通知、精确闹钟、电池优化、后台运行、自启动'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const PermissionGuidePage()),
              );
            },
          ),
          const ListTile(title: Text('备份与恢复'), subtitle: Text('JSON 备份 / 恢复，恢复前先校验格式')),
          const ListTile(title: Text('关于'), subtitle: Text('完全本地运行，不联网、不登录、不收集数据')),
        ],
      ),
    );
  }
}
