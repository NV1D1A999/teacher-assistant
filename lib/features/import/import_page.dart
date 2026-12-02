// 第二阶段 — 导入入口：拍照识别 / 相册选图 / Excel-CSV 文件导入
// 三路都先解析成 CandidateCourse，再进 ImportReviewPage 核对，绝不直写入库。
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'excel_service.dart';
import 'import_review_page.dart';
import 'ocr_service.dart';

class ImportPage extends StatelessWidget {
  const ImportPage({super.key});

  Future<void> _ocr(BuildContext context, ImageSource source) async {
    final picker = ImagePicker();
    final image = await picker.pickImage(source: source);
    if (image == null) return;
    final service = OcrService();
    try {
      final candidates = await service.recognizeFile(File(image.path));
      if (!context.mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => ImportReviewPage(
          candidates: candidates,
          sourceType: 'ocr',
          fileName: image.name,
        ),
      ));
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      await service.dispose();
    }
  }

  Future<void> _file(BuildContext context) async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['xlsx', 'csv'],
    );
    if (result == null || result.files.single.path == null) return;
    final file = File(result.files.single.path!);
    try {
      final candidates = await ExcelService().readFile(file);
      if (!context.mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => ImportReviewPage(
          candidates: candidates,
          sourceType: file.path.endsWith('.csv') ? 'csv' : 'excel',
          fileName: result.files.single.name,
        ),
      ));
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('导入课表')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ListTile(
            leading: const Icon(Icons.camera_alt),
            title: const Text('拍照识别课表'),
            subtitle: const Text('拍纸质课表，识别后先核对再导入'),
            onTap: () => _ocr(context, ImageSource.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library),
            title: const Text('从相册选择课表图片'),
            subtitle: const Text('识别后先核对再导入'),
            onTap: () => _ocr(context, ImageSource.gallery),
          ),
          ListTile(
            leading: const Icon(Icons.table_chart),
            title: const Text('导入 Excel / CSV'),
            subtitle: const Text('支持 .xlsx 与 .csv，.xls 请另存为 .xlsx 后再导入'),
            onTap: () => _file(context),
          ),
          const ListTile(
            title: Text('标准模板'),
            subtitle: Text('模板在 assets/templates/schedule_template.csv，表头与导入格式一致'),
          ),
        ],
      ),
    );
  }
}
