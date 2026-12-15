# El plugin google_mlkit_text_recognition referencia los reconocedores de
# chino, devanagari, japonés y coreano, pero la app solo incluye el latino
# (recibos en español). R8 no debe fallar por esas clases opcionales.
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**
