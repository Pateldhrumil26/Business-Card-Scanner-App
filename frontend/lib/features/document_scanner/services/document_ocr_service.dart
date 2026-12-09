import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

class DocumentOcrService {
  static Future<List<String>> extractPagesText(List<String> imagePaths) async {
    if (kIsWeb || imagePaths.isEmpty) {
      return List.filled(imagePaths.length, '');
    }

    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    final results = <String>[];
    try {
      for (final path in imagePaths) {
        try {
          final input = InputImage.fromFilePath(path);
          final recognized = await recognizer.processImage(input);
          results.add(recognized.text.trim());
        } catch (_) {
          results.add('');
        }
      }
    } finally {
      await recognizer.close();
    }
    return results;
  }
}
