# ADR-004: Гибридная архитектура GDScript 2.0 + C# (.NET 8) + C++20 (GDExtension)

- **Статус**: Принято
- **Дата**: 2026-12-09

## Контекст
Проект «Дрожь» требует одновременной высокой скорости итерации UI/сцен, строгой типизации доменной и анимационной математики, а также нативной производительности для тяжёлых подсистем (ECS, гидравлическая эрозия, термодинамика метели, Flow-Field, GOAP, аудио DSP).

## Решение
1. **GDScript 2.0 (`src/`)**: сцены, UI, оркестрация сервисов, тонкие адаптеры, полная статическая типизация (`warnings as errors` в `project.godot`).
2. **C# .NET 8 (`src_cs/`, `addons/droj_framework/`)**: доменные сервисы, IK/анимационные солверы, параметрическая генерация мешей, строгий nullable-анализ.
3. **C++20 GDExtension (`native_cpp/`, `addons/droj_native/`)**: чистое ядро `droj_core` без зависимостей от движка (тестируется автономно через `g++`/`CMake`) и обёртки `DrojNativeWorldServer`, `DrojNativeAiDirector`, `DrojNativeCombatServer` для Godot.
4. **Деградация (Graceful Degradation)**: `NativeCppBridge` и `NativeCppInterop` проверяют `ClassDB.class_exists` и при отсутствии скомпилированной `.so`/`.dll` бесшовно переключаются на C#/GDScript-реализацию.
