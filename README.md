# ДРОЖЬ (DROJ) — Модульный монолит на Godot 4.7

3D Twin-Stick Action-RPG / Survival (одиночный режим, Windows x64 / Linux).

## Основные системы
- **Боевая система**: буфер команд (`DASH > ATTACK > INTERACT`), 3-шаговое комбо, криты, дедупликация ударов, оглушение, статусные эффекты (`FROSTBITE`, `BURN`, `BLEED`).
- **Выживание в зимнем биоме**: терморегуляция (`TemperatureModel`), гипотермия, согревание у костров (`campfires`) и пост-обработка инея (`shaders/post_process.gdshader`).
- **Процедурный мир**: 6 биомов (`BiomeLayoutModel`), алгоритм Бридсона (`PoissonDiskSampler`), потоковый `ChunkStreamer` с бюджетом 3 мс/кадр и `MultiMeshInstance3D`, цикл дня и ночи.
- **Инвентарь, лут и квесты**: слотовый `InventoryModel`, `LootRoller`, `QuestTrackerModel`, таблица локализации `translation.csv`.
- **Надёжность**: атомарная запись сохранений (`SaveService` `.tmp -> .bak -> rename`), схема `SaveSchema` v2 с миграцией v1 -> v2, CLI-аудитор ресурсов (`tools/audit_resources.gd`).

## Команды запуска, проверки и сборки

```bash
# 1. Импорт ресурсов
godot --headless --import .

# 2. Линтер и форматирование
gdlint src tests tools
gdformat --check src tests tools

# 3. Аудит .tres-ресурсов
godot --headless -s tools/audit_resources.gd

# 4. Тесты GdUnit4 (после установки addons/gdUnit4)
godot --headless -s addons/gdUnit4/runtest.gd -a tests/unit -a tests/integration -c --report-directory reports

# 5. Запуск игры
godot --path . res://scenes/main.tscn
```

## Документация
- [Карта модулей](docs/architecture/module_map.md)
- [Бюджеты производительности](docs/guides/performance_budget.md)
- [Добавление контента и миграции](docs/guides/adding_content.md)
- [ADR-001](docs/adr/001-modular-monolith-and-domain-separation.md) | [ADR-002](docs/adr/002-data-format-tres-and-json-saves.md) | [ADR-003](docs/adr/003-deterministic-singleplayer-simulation.md)
- [Ограничения и невыполненное](docs/UNIMPLEMENTED_AND_LIMITATIONS.md)
