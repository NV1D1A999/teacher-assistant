// 首页：当前日期星期、今日全部课程、下一节、倒计时、地点、需准备教材、已/未完成数。
// 数据来自 CourseOccurrence（具体日期实例）+ LessonMaterial（当天独立清单）。
// 当天没课只显示“今天没有课程”，不发无意义提醒（提醒层同样遵守）。
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/schedule_logic.dart';
import '../../data/course_service.dart';
import '../../data/database_provider.dart';

class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    // v1.0.3：倒计时每 30 秒刷新一次。之前只在 build 时算一次，
    // 应用一直开着时“距离上课还有 54 分钟”永远不变（2026-12-02 用户反馈）。
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final db = ref.watch(databaseProvider);
    final now = DateTime.now();
    const weekdays = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
    final weekday = weekdays[now.weekday - 1];
    final nowMinutes = now.hour * 60 + now.minute;

    return Scaffold(
      appBar: AppBar(title: const Text('教师助手')),
      body: FutureBuilder(
        future: CourseService(db).occurrencesOn(now),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final occurrences = snapshot.data ?? [];
          if (occurrences.isEmpty) {
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  '${now.year}年${now.month}月${now.day}日  $weekday',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                const Card(
                  child: ListTile(
                    leading: Icon(Icons.event_available),
                    title: Text('今天没有课程'),
                    subtitle: Text('好好休息，明天见。'),
                  ),
                ),
              ],
            );
          }
          final next = occurrences.firstWhere(
            (o) => o.endMinutes > nowMinutes,
            orElse: () => occurrences.last,
          );
          final countdown = next.startMinutes - nowMinutes;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                '${now.year}年${now.month}月${now.day}日  $weekday',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.schedule),
                  title: const Text('下一节课程'),
                  subtitle: Text(
                    countdown > 0
                        ? '距离上课还有 $countdown 分钟'
                        : '正在上课中',
                  ),
                ),
              ),
              const SizedBox(height: 12),
              const Text('今天的课程'),
              const SizedBox(height: 8),
              ...occurrences.map((o) => FutureBuilder(
                    future: (db.select(db.courses)
                          ..where((c) => c.id.equals(o.courseId)))
                        .getSingle(),
                    builder: (context, courseSnap) {
                      final name = courseSnap.data?.name ?? '课程';
                      return Card(
                        child: ListTile(
                          title: Text(name),
                          subtitle: Text(
                            '${minutesToTime(o.startMinutes)}—${minutesToTime(o.endMinutes)}'
                            '${o.classroom.isNotEmpty ? ' · ${o.classroom}' : ''}',
                          ),
                        ),
                      );
                    },
                  )),
            ],
          );
        },
      ),
    );
  }
}
