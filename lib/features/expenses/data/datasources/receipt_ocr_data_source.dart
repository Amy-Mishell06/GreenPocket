import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/utils/receipt_total_extractor.dart';

class OcrResult {
  final double? total;
  final String rawText;

  const OcrResult({required this.total, required this.rawText});
}

/// Cámara → texto → TOTAL del recibo, todo en el dispositivo (Innovación 2).
class ReceiptOcrDataSource {
  final ImagePicker _picker = ImagePicker();
  final ReceiptTotalExtractor _extractor = const ReceiptTotalExtractor();

  /// Devuelve null si el usuario cancela la foto.
  Future<OcrResult?> scanReceipt({bool fromGallery = false}) async {
    final photo = await _picker.pickImage(
      source: fromGallery ? ImageSource.gallery : ImageSource.camera,
      imageQuality: 85,
      maxWidth: 1600,
    );
    if (photo == null) return null;

    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final result =
          await recognizer.processImage(InputImage.fromFilePath(photo.path));
      final lines = [
        for (final block in result.blocks)
          for (final line in block.lines) line.text,
      ];
      return OcrResult(total: _extractor.extract(lines), rawText: result.text);
    } finally {
      await recognizer.close();
    }
  }
}