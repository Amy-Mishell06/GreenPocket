import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Micrófono → texto (Innovación 4). Usa el reconocedor del sistema.
class SpeechDataSource {
  final SpeechToText _speech = SpeechToText();
  bool _ready = false;

  bool get isListening => _speech.isListening;

  /// Pide permiso de micrófono la primera vez. Devuelve false si no hay
  /// reconocimiento de voz disponible o el usuario negó el permiso.
  Future<bool> init({void Function(String status)? onStatus}) async {
    if (_ready) return true;
    _ready = await _speech.initialize(
      onStatus: onStatus,
      onError: (_) {},
    );
    return _ready;
  }

  /// Empieza a escuchar. [onText] recibe el texto parcial y final;
  /// `isFinal` es true cuando el usuario terminó de hablar.
  Future<void> listen(void Function(String text, bool isFinal) onText) async {
    if (!await init()) return;
    await _speech.listen(
      onResult: (SpeechRecognitionResult r) =>
          onText(r.recognizedWords, r.finalResult),
      listenOptions: SpeechListenOptions(
        partialResults: true,
        cancelOnError: true,
        listenMode: ListenMode.confirmation,
      ),
    );
  }

  Future<void> stop() => _speech.stop();
}