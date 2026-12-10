# Бюджеты производительности (Дрожь / DROJ)

- **CPU Frame Time**: <= 8.0 мс (целевой бюджет логики и физики на тике `60 Hz`)
- **GPU Frame Time**: <= 8.0 мс (суммарный кадр <= 16.6 мс при 60+ FPS)
- **RAM**: <= 1024 МБ (рабочий набор клиента в 6 биомах)
- **Draw Calls**: <= 450 (батчинг через `MultiMeshInstance3D` в `ChunkStreamer` и `MeshMergerUtils`)
- **Бюджет генерации чанка**: <= 3.0 мс на кадр (с выносом тяжёлого расчёта в `DrojNativeWorldServer` C++20 / `JobSystem`)
- **Orphan Nodes**: 0 (контролируется `PerfOverlay`, `CombatTelemetryOverlay` и тестами `tests/smoke/test_performance_regression.gd`)
- **Мониторинг**: `Performance.get_monitor()` + кольцевой буфер `p50`/`p95`/`p99` в `TelemetryAndReplayRecorder` (C++20)
