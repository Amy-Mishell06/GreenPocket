# Arquitectura y Esquema de Base de Datos — GreenPocket

## 1. Estructura de Carpetas (`lib/`)

```text
lib/
├── core/
│   ├── constants/        # Umbrales de semáforo, claves de configuración
│   ├── database/         # Definición de tablas Drift y DAOs
│   ├── network/          # Cliente Supabase, monitor de red y SyncWorker
│   ├── theme/            # AppColors, AppTheme (Glassmorphism Dark)
│   └── utils/            # RegEx parser, formateadores de moneda y fechas
├── features/
│   ├── traffic_engine/   # Semáforo, motor de compensación, colchón verde y What-if
│   │   ├── domain/
│   │   │   ├── entities/       # TrafficStatus, CompensationPlan, CycleSummary
│   │   │   ├── repositories/   # IBudgetRepository
│   │   │   └── usecases/       # EvaluateTrafficStatus, CalculateRecovery, SimulateWhatIf
│   │   ├── data/
│   │   │   ├── datasources/    # BudgetLocalDataSource, BudgetRemoteDataSource
│   │   │   ├── models/         # CycleModel, CushionLedgerModel
│   │   │   └── repositories/   # BudgetRepositoryImpl
│   │   └── presentation/
│   │       ├── providers/      # TrafficEngineProvider
│   │       ├── screens/        # DashboardScreen, WhatIfSheet
│   │       └── widgets/        # GlassCard, TrafficLightWidget, CompensationBanner
│   ├── expenses/         # Registro rápido, historial, OCR ML Kit, exportación CSV/PDF
│   └── cycle_plan/       # Configuración de presupuesto base, gastos fijos y misiones
└── main.dart