# Teacher Assistant 教师智能课程助手

单人本地离线 Android 课程管理 APP。Flutter + Drift + 原生 AlarmManager。
目标设备：OPPO Reno9 Pro，Android 15，ColorOS 15.0。

## 定位

- 一位老师个人独立使用，无注册登录、无服务器账号、无强制云端同步、无付费订阅。
- 全部核心功能本地运行，离线可看课表、管理材料、接收已安排好的提醒。
- 不收集个人数据，不上传课程与班级资料。

## 三条最高优先级（用户 2026-12-02 钉死）

1. **提醒必须可靠**：Android 原生 AlarmManager 精确闹钟 + BroadcastReceiver 开机恢复 +
   权限检查，不用普通定时器 / Flutter 前台计时器。OPPO 后台限制须实际测试。
   区分普通后台清理 / 进程被系统回收 / 用户主动强制停止——强制停止后不保证闹钟触发。
2. **拍照识别必须允许核对**：模糊的单双周、时间、班级标“待确认”，不擅自猜测，
   不直接写入正式课表。Excel 导入同样先预览、可改、查重复。
3. **每节课的材料必须独立**：材料清单挂在具体日期的课程实例（CourseOccurrence）上，
   不是挂在课程规则上。勾了周一的课本，周三不会自动变已准备。

## 技术栈

Flutter + Dart / Drift + SQLite / AlarmManager + BroadcastReceiver /
本地 OCR（ML Kit）/ Excel-CSV 解析 / Android Notification。

## 开源复用决定（2026-12-02 已核查）

- 不直接复制任何一家代码，只借鉴思路。
- `openpatch/classi`：MIT，可借鉴 Flutter+Drift、规则与实例分离的架构（须保留声明）。
- `psno/buwang-schedule`：MIT 加非商业条款，只参考课表/单双周思路；其提醒是
  `flutter_local_notifications`，不满足原生 AlarmManager 要求。
- `gqetugts-boop/class-reminder-android`：GPL-3.0-or-later，原生 Kotlin，
  **零代码复用**，只参考“展开未来 14 天 + 幂等重排 + 窗口闹钟兜底”的提醒设计。

## 数据表（9 张）

TeacherProfile / Semester / Course / CourseOccurrence / MaterialTemplate /
LessonMaterial / Reminder / ScheduleException / ImportHistory。
规则与实例分离：改某一天只改它的 Occurrence，不波及整学期。

## 阶段

1. 基础架构、数据库、课程录入、周课表 ← 当前
2. 拍照 OCR、Excel 导入导出
3. 教学材料系统
4. Android 原生提醒、开机恢复、OPPO 兼容
5. UI、美化、测试、APK 构建

## 构建

本机 VM 无 Flutter/Android SDK，APK 走 GitHub Actions 云端构建：
`.github/workflows/android.yml`（push 到 main 或手动触发，产物 app-release.apk）。
本地开发需 Flutter 3.24+ / Dart 3.5+ / JDK 17：

```sh
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter analyze
flutter test
flutter build apk --release
```

## 已知限制（第一阶段）

- 首页/周课表/课程管理目前是骨架页面：数据库表与周数逻辑已落盘并有单元测试，
  课程增删改 UI 与 Occurrence 展开写入是第一阶段剩余工作。
- 提醒、OCR、Excel、材料系统尚未接入，Manifest 已预留权限与广播接收器声明。
- 未在真机实测，任何“测试通过”都以 Actions 日志与真机实测记录为准。
