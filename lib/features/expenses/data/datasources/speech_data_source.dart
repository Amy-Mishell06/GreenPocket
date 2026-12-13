import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Micrófono → texto (Innovación 4). Usa el reconocedor del sistema.
class SpeechDataSource {
  final SpeechToText _speech = SpeechToText();
  bool _ready = false;

  /// Callback de la escucha en curso. `initialize` solo acepta un listener
  /// de estado para toda la vida del plugin, así que se redirige aquí.
  void Function()? _onDone;

  bool get isListening => _speech.isListening;

  /// Pide permiso de micrófono la primera vez. Devuelve false si no hay
  /// reconocimiento de voz disponible o el usuario negó el permiso.
  Future<bool> init() async {
    if (_ready) return true;
    _ready = await _speech.initialize(
      onStatus: (status) {
        if (status == SpeechToText.doneStatus ||
            status == SpeechToText.notListeningStatus) {
          _finish();
        }
      },
      // Silencio, sin red, etc.: se corta la escucha sin dejar la UI colgada.
      onError: (_) => _finish(),
    );
    return _ready;
  }

  void _finish() {
    final done = _onDone;
    _onDone = null;
    done?.call();
  }

  /// Empieza a escuchar. [onText] recibe el texto parcial y final;
  /// `isFinal` es true cuando el usuario terminó de hablar.
  /// [onDone] se llama una sola vez cuando la escucha termina por cualquier
  /// motivo (resultado final, silencio, error o [stop]).
  Future<void> listen(
    void Function(String text, bool isFinal) onText, {
    void Function()? onDone,
  }) async {
    if (!await init()) {
      onDone?.call();
      return;
    }
    _onDone = onDone;
    await _speech.listen(
      onResult: (SpeechRecognitionResult r) {
        onText(r.recognizedWords, r.finalResult);
        if (r.finalResult) _finish();
      },
      listenOptions: SpeechListenOptions(
        partialResults: true,
        cancelOnError: true,
        listenMode: ListenMode.confirmation,
      ),
    );
  }

  Future<void> stop() async {
    await _speech.stop();
    _finish();
  }
}
