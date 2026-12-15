# Ícono de GreenPocket

| Archivo | Uso |
|---|---|
| `icono.svg` | Ícono completo (tarjeta menta con Mochi). Android antiguo y web. |
| `icono_foreground.svg` | Solo Mochi, centrado en la zona segura del ícono adaptativo (Android 8+), que pone el fondo `#A7F3D0`. |
| `icono_ios.svg` | Mochi más grande para iOS, que dibuja sus propias esquinas. |
| `icon_*.png` | Maestros de 1024 px generados a partir de los SVG. |

Para regenerar todo después de cambiar un SVG:

```bash
flutter test branding/render_masters_test.dart   # SVG → PNG maestros (flutter_svg)
python branding/generate_icons.py                # maestros → Android, iOS y web (Pillow)
```

No se usa `flutter_launcher_icons` porque sus dependencias chocan con las de `lottie` y `flutter_svg`.
El splash animado vive en `assets/animations/mochi_splash.json` (ver `lib/features/splash/`).
