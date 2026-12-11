# 🟢🟡🔴 GreenPocket — Documento de Visión y Alcance

**Asignatura:** Desarrollo de Aplicaciones Móviles (Escuela Politécnica Nacional — Diciembre 2026)  
**Modalidad:** En parejas  
**Integrantes:** Amy Díaz, Carlos Puente  
**Stack Tecnológico:** Flutter, Dart, Provider, Drift (SQLite), Supabase (PostgreSQL), Rive/Lottie, Google ML Kit.

---

## 1. Análisis del Problema
- **Usuarios objetivo:** Estudiantes universitarios, jóvenes profesionales y personas con ingresos o presupuestos limitados por ciclo (semanal, quincenal o mensual).
- **Necesidad:** Los usuarios registran gastos pero desconocen si su ritmo diario es sostenible hasta el cierre del ciclo. Cuando perciben el desbalance, suele ser tarde para ajustar sin comprometer necesidades básicas.
- **Limitaciones actuales:** Las hojas de cálculo exigen mantenimiento manual y las apps tradicionales muestran totales históricos sin traducirlos en una cuota diaria accionable para hoy.

## 2. Propuesta de Valor e Innovación
GreenPocket convierte cada registro de gasto en una decisión visual inmediata mediante:
1. **Semáforo Dinámico:** Evalúa cada transacción frente al margen diario seguro (`Presupuesto Disponible / Días Restantes`) y clasifica el estado en **Verde** (margen seguro), **Amarillo** (alerta moderada) o **Rojo** (exceso).
2. **Motor de Compensación Flexible:** Ante un exceso, calcula automáticamente cuánto ahorrar en los días siguientes ofreciendo tres estrategias:
   - **Modo Suave:** Reparte el déficit equitativamente entre todos los días restantes del ciclo.
   - **Modo Express:** Recupera el equilibrio en 48–72 horas mediante un recorte intensivo.
   - **Modo Fin de Semana:** Protege el presupuesto de lunes a viernes y absorbe el déficit reduciendo el margen de ocio del fin de semana.
3. **Colchón Verde (Rollover Visible):** El saldo diario no gastado se acumula en una reserva que amortigua excesos futuros antes de cambiar el semáforo a Rojo.
4. **Simulador "What-if" (Antes de comprar):** Permite probar un gasto hipotético en tiempo real y visualizar su impacto en el semáforo y la cuota diaria antes de pagar.
5. **Captura sin fricción:** Entrada por texto natural/voz con parser léxico local (`"Almuerzo 3.50"`), escaneo OCR de recibos on-device (`google_mlkit_text_recognition`) y widget nativo de pantalla de inicio (`home_widget`).