# 05 · Configuración por Perfil

Personaliza los valores sugeridos del ciclo, los compromisos fijos y el Colchón Verde
según el perfil del usuario. Basado en la propuesta *Configuración Dinámica por Perfil
de Registro*, ajustada al motor que ya existe.

## 1. Perfiles

| Perfil | Duraciones | Montos rápidos | Plan recomendado |
|---|---|---|---|
| Universitario | 7 · **15** días | $45 · $75 · $100 | Suave |
| Profesional | 15 · **30** días | $200 · $350 · $500 | Fin de semana |
| Independiente | 10 · **14** · 30 días | Monto libre (ingresos variables) | Express |

En negrita, la duración que se preselecciona. Todo es una sugerencia: el usuario puede
cambiar monto, duración y plan antes de empezar. El perfil se guarda en cada ciclo
(`budget_cycles.profile`) y el siguiente ciclo lo recuerda.

## 2. Decisiones tomadas

| Tema | Decisión | Por qué |
|---|---|---|
| Planes de compensación | Se mantienen los de `01_VISION_Y_ALCANCE.md`: Fin de semana **protege lunes a viernes y absorbe el déficit en el ocio del fin de semana**; Express recupera en una ventana de 3 días (48–72 h) | Es el alcance acordado y está cubierto por pruebas; la propuesta decía lo contrario para "Finde" |
| Nombres en código | `soft`, `express`, `weekend` (no `suave`/`finde`) | Son las claves guardadas en Drift y Supabase |
| Pago de compromisos | Los compromisos se **apartan al iniciar el ciclo y no se registran como gastos**. Si el usuario dicta o escribe uno (p. ej. "Netflix"), la app le avisa que ya está apartado | Evita descontar dos veces el mismo pago |
| Compromisos diarios (pasaje, almuerzo) | Se apartan `monto × días` igual que los demás | El pasaje queda "intocable" sin lógica especial |
| Ahorro inicial (10–15 %) | Sale del presupuesto **antes** de calcular la cuota | Es dinero que el usuario decidió no gastar |
| Redondeo automático | La diferencia (gasto $3.60 → $0.40) **cuenta como gastada hoy** y suma al Colchón Verde | Si no contara, aparecería dinero "gratis" en el semáforo |
| Colchón Verde | Une el Ahorro Base actual (lo no gastado) con los aportes explícitos; se muestra en `AppColors.savingsPurple` | Un solo nombre y un solo color para la misma idea |
| Ingresos extra (20 % freelance) | Pospuesto | La app no registra ingresos |
| GPS en segundo plano | Pospuesto: el interruptor solo activa o desactiva el aviso actual de Zona de Fuga (al abrir la app y al registrar) | Ubicación permanente gasta batería y Google Play la restringe |

## 3. Fórmula (fase 2)

```
Base diaria = (Presupuesto − Σ Compromisos del ciclo − Ahorro inicial) / Días del ciclo
```

El resto del motor no cambia: el Ahorro Base, el semáforo y la compensación se calculan
sobre esta base. Si los compromisos superan el **40 %** del presupuesto, Mochi pone cara
de preocupación en la configuración y se recomienda el plan Suave. Si lo apartado no cabe
en el presupuesto, el ciclo no se puede crear.

En código: `BudgetCycle.reserved` guarda Σ compromisos (los diarios cuentan monto × días) y
`BudgetCycle.spendable` es lo que el semáforo reparte. El ahorro inicial llega en la fase 3.

## 4. Fases

| Fase | Contenido | Estado |
|---|---|---|
| 1 | Elegir perfil al crear el ciclo; precarga duración, montos y plan; se guarda en el ciclo (Drift v2 + Supabase) | Hecha |
| 2 | Compromisos por perfil con logo (editables con pulsación larga, tabla `cycle_commitments`), fórmula ajustada, aviso del 40 % con Mochi, aviso al registrar un gasto ya apartado, pestaña *Mi ciclo* | Hecha (sin ahorro inicial: fase 3) |
| 3 | Colchón Verde explícito: ahorro inicial y redondeo automático; Mochi celebra cada aporte | Pendiente |
| 4 | Prioridad de categorías por perfil en voz y OCR; alertas tempranas de gastos hormiga | Pendiente |
