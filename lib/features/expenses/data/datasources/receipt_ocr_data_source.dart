import 'package:flutter/foundation.dart';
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
      imageQuality: 90,
      maxWidth: 2000,
    );
    if (photo == null) return null;

    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final result =
          await recognizer.processImage(InputImage.fromFilePath(photo.path));

      // Cada línea con su posición: así se sabe qué monto está a la altura
      // de la palabra TOTAL aunque ML Kit los ponga en bloques distintos.
      final lines = [
        for (final block in result.blocks)
          for (final line in block.lines)
            OcrLine(
              line.text,
              top: line.boundingBox.top,
              bottom: line.boundingBox.bottom,
              left: line.boundingBox.left,
              right: line.boundingBox.right,
            ),
      ];

      final total = _extractor.extractLines(lines);
      _logForTests(lines, total, photo.path);
      return OcrResult(total: total, rawText: result.text);
    } finally {
      await recognizer.close();
    }
  }

  /// Solo en modo debug: imprime en la consola lo que leyó el OCR, para
  /// copiar los recibos que fallan y convertirlos en pruebas (tarea A3).
  /// `tool/ocr_logcat_to_fixtures.py` pasa este bloque a
  /// `test/fixtures/receipts/`. Incluye el alto de cada línea porque el
  /// extractor lo usa para saber qué monto está en la fila del TOTAL.
  void _logForTests(List<OcrLine> lines, double? total, String photoPath) {
    if (!kDebugMode) return;
    debugPrint('===== OCR recibo (total detectado: $total) =====');
    debugPrint('foto: $photoPath');
    final sorted = [...lines]..sort((a, b) => a.top.compareTo(b.top));
    for (final l in sorted) {
      debugPrint("line('${l.text.replaceAll("'", "")}', ${l.top.round()}, "
          'x: ${l.left.round()}, width: ${(l.right - l.left).round()}, '
          'height: ${(l.bottom - l.top).round()}),');
    }
    debugPrint('===== fin OCR =====');
  }
}