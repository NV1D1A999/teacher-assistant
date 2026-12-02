// 第二阶段 — 本地 OCR（ML Kit Text Recognition，离线，不上传图片）
// 流程：拍照 / 相册选图 -> ML Kit 识别文字 -> parseOcrText 按行解析
// -> 全部进核对页（ImportReviewPage），用户逐行确认/修改后才入库。
// 注意：ML Kit 的 latin/chinese 识别需设备支持；识别不到文字时明确报错，不编结果。
import 'dart:io';

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import '../../core/import_parsing.dart';

class OcrService {
  final _recognizer = TextRecognizer(script: TextRecognitionScript.chinese);

  Future<List<CandidateCourse>> recognizeFile(File image) async {
    final input = InputImage.fromFile(image);
    final result = await _recognizer.processImage(input);
    final text = result.blocks.map((b) => b.text).join('\n');
    if (text.trim().isEmpty) {
      throw StateError('没有识别到文字：请换一张更清晰、光线更好的课表照片再试。');
    }
    return parseOcrText(text);
  }

  Future<void> dispose() async => _recognizer.close();
}
