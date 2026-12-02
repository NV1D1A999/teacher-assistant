// Teacher Assistant 教师智能课程助手 — 入口（第一阶段）
// 五个底部导航页：首页 / 周课表 / 课程管理 / 教学材料 / 设置
// 第一阶段先跑通：首页（今日课程 + 下一节 + 倒计时）、周课表、课程增删改。
// OCR、Excel、材料系统、原生提醒在二、三、四阶段分别接入同一数据库。
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'features/home/home_page.dart';
import 'features/timetable/timetable_page.dart';
import 'features/courses/courses_page.dart';
import 'features/materials/materials_page.dart';
import 'features/settings/settings_page.dart';
import 'data/database_provider.dart';
import 'reminder/reminder_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: TeacherAssistantApp()));
}

// 应用每次启动（包括开机恢复时 BootReceiver 起的无界面引擎）都重排提醒：
// 先取消旧的再按当前课程重算未来 14 天，保证开机/改课/删课后提醒都是最新的。
// 注意：MethodChannel 在无界面引擎里同样可用；若原生侧不可用，catch 后不崩溃，
// 下次正常打开应用时再排一次。
Future<void> rescheduleOnStartup(WidgetRef ref) async {
  try {
    await ReminderService(ref.read(databaseProvider)).rescheduleAll();
  } catch (_) {
    // 提醒重排失败不挡应用启动，设置页会显示权限状态供用户检查。
  }
}

class TeacherAssistantApp extends StatelessWidget {
  const TeacherAssistantApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '教师助手',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF2F6FED)),
        useMaterial3: true,
      ),
      darkTheme: ThemeData.dark(useMaterial3: true).copyWith(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF2F6FED),
          brightness: Brightness.dark,
        ),
      ),
      home: const MainShell(),
    );
  }
}

class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key});

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell>
    with WidgetsBindingObserver {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // 启动即重排未来 14 天提醒（开机恢复、改课、删课后都靠它兜底）。
    Future.microtask(() => rescheduleOnStartup(ref));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // v1.0.1 安全网：从后台回到前台时也重排一次。应用常驻后台时
  // initState 不会重跑，只靠启动重排会漏掉后台期间的改动。
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      Future.microtask(() => rescheduleOnStartup(ref));
    }
  }

  static const _pages = [
    HomePage(),
    TimetablePage(),
    CoursesPage(),
    MaterialsPage(),
    SettingsPage(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _index, children: _pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: '首页'),
          NavigationDestination(icon: Icon(Icons.calendar_view_week_outlined), selectedIcon: Icon(Icons.calendar_view_week), label: '周课表'),
          NavigationDestination(icon: Icon(Icons.edit_note_outlined), selectedIcon: Icon(Icons.edit_note), label: '课程管理'),
          NavigationDestination(icon: Icon(Icons.inventory_2_outlined), selectedIcon: Icon(Icons.inventory_2), label: '教学材料'),
          NavigationDestination(icon: Icon(Icons.settings_outlined), selectedIcon: Icon(Icons.settings), label: '设置'),
        ],
      ),
    );
  }
}
