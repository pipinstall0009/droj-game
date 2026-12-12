# План рефакторинга: сделано и осталось

Документ фиксирует состояние работ по блокам А–З (конфиг/CI, атомарная запись, GPU-снег,
чанк-стример, HUD, JobSystem, аудио, настройки). Обновляется по мере выполнения.

Дата среза: 2026-12-11, ветка `master`.

---

## Сводка

| Блок | Тема | Статус | Коммит |
|---|---|---|---|
| — | Краш при запуске (GDExtension, warnings, локализация) | Готово | `25d6f96` |
| А | Конфиг, CI, инфраструктура запуска | Готово | `7c50f02` |
| Б | `AtomicFileWriter` + миграция `save_service` / `quest_service` | Код готов, **не закоммичен** | — |
| В | GPU-снег: ping-pong буферы + fence вместо per-frame `sync()` | Не начато | — |
| Г | Чанк-стример: work-queue по юнитам + пул чанк-нод | Не начато | — |
| Д | HUD: сигналы вместо поиска игрока в `_process` | Не начато | — |
| Е | C++ `JobSystem`: condvar вместо spin-wait | Не начато | — |
| Ж | `AudioService`: кэш стримов + выбор свободного голоса | Не начато | — |
| З | Тени: широковещание `settings_changed` в чанки | Не начато | — |

---

## Сделано

### 0. Устранение краша при запуске (`25d6f96`)

Реальная причина падения — не warnings и не CSV-переводы, а невалидный GDExtension-стаб:

```
ERROR: GDExtension configuration file must contain a "configuration/entry_symbol" key
ERROR: Can't open GDExtension dynamic library
ERROR: Error loading extension
→ exit code 0xC0000005 (access violation) на шаге "Проверка GDExtensions"
```

Проверено экспериментально на Godot 4.7.2:

- `.gdextension` без `entry_symbol` → краш редактора;
- `.gdextension` с корректным `entry_symbol`, но без собранной библиотеки → `ERR_FILE_NOT_FOUND`
  и **тоже краш редактора** (в режиме запуска игры — не фатально).

Сделано:

- удалён `addons/droj_native/droj_native.gdextension` и его `.uid`;
- добавлен `addons/droj_native/droj_native.gdextension.template` — валидный конфиг
  (`entry_symbol = "droj_native_library_init"`, `reloadable = true`, пути под
  `template_debug` / `template_release` из `native_cpp/SConstruct`) с инструкцией по включению;
- расширение `.template` выбрано намеренно: Godot сканирует все `*.gdextension` в `res://`.

Откат без нативки уже реализован в коде: `src/services/native_cpp_bridge.gd` и
`src_cs/Framework/NativeCppInterop.cs` проверяют `ClassDB.class_exists("DrojNative*")`.

### А. Конфиг, CI, инфраструктура (`7c50f02`)

- `project.godot`: `gdscript/warnings/unused_variable`, `unused_parameter`, `shadowed_variable`,
  `shadowed_global_identifier` возвращены на уровень `1` (Warning), как и остальные.
  Пути локализации указывают на `translation.en.translation` / `translation.ru.translation`
  (бинарные `OptimizedTranslation`, генерируются из `translation.csv` импортёром `csv_translation`).
- `.github/workflows/ci.yml`:
  - `setup-dotnet` → `10.0.x` (в `Droj.csproj` целевая платформа `net10.0`);
  - триггеры расширены на ветку `master` (репозиторий живёт на `master`, а CI слушал только `main`);
  - установка GdUnit4 из `godot-gdunit-labs/gdUnit4` тега `v6.2.3` (репозиторий `MikeSchulze/gdUnit4`
    редиректится, но теги v4.4.0 несовместимы с Godot 4.7);
  - запуск тестов через `res://addons/gdUnit4/bin/GdUnitCmdTool.gd` — файла `runtest.gd` в v6.x нет.
- `launch_godot.ps1`: автопоиск бинарника (`D:\Godot\Godot_v4.7.*_mono_win64\*.exe` → `PATH`),
  параметры `-GodotPath` и `-ExtraArgs` вместо жёстко прописанного пути.

### Б. `AtomicFileWriter` (код готов, не закоммичен)

Новый файл `src/services/atomic_file_writer.gd` — единственная точка ответственности за
атомарность записи:

- `write_text(path, content) -> Error`, `write_bytes(path, content) -> Error`;
- `read_text_with_fallback(path) -> Dictionary` / `read_bytes_with_fallback(path) -> Dictionary` —
  читают основной файл, при отсутствии или пустом содержимом откатываются на `.bak`;
- `file_exists_anywhere(path) -> bool`;
- внутренняя схема: `make_dir_recursive` → запись в `<path>.tmp` → удаление устаревшего `.bak` →
  `<path>` в `.bak` → `<path>.tmp` в `<path>`; при сбое переименования `.bak` возвращается на место,
  `.tmp` удаляется.

Мигрировано:

- `src/services/save_service.gd`:
  - `save_slot` пишет через `AtomicFileWriter.write_text` (без сжатия) или `write_bytes`
    (Zlib-заголовок `DROJZLIB:` + u32 длина + deflate) — ручной блок `tmp → bak → rename` удалён;
  - `load_slot` читает через `read_bytes_with_fallback`, поэтому битый слот восстанавливается из `.bak`
    (раньше при повреждённом JSON возвращалась ошибка без попытки отката);
  - `has_any_save` учитывает `.bak`;
  - удалён приватный `_atomic_replace`.
- `src/services/quest_service.gd`:
  - удалены `SAVE_TMP_PATH`, `SAVE_BAK_PATH`, `_try_read_snapshot`;
  - `save_atomic()` → `AtomicFileWriter.write_text`, `load_atomic()` → `read_text_with_fallback`;
  - попутно устранён баг: старый код не удалял существующий `.bak` перед `rename` на Windows,
    из-за чего `rename_absolute` падал и сохранение квестов молча не происходило.

**Незакрытые пункты по блоку Б:**

1. Закоммитить изменения.
2. `tools/_tmp_atomic_check.gd` — временный скрипт ручной проверки, **удалить** либо перенести
   в `tests/unit/test_atomic_file_writer.gd` в виде GdUnit4-сьюта.
3. Прогнать проверку и существующие тесты `tests/unit/test_save_and_mod_security.gd`,
   `tests/unit/test_save_migration_v2.gd` (локально `gdlint`/`gdformat` отсутствуют —
   линт выполнится только в CI).

---

## Осталось

### В. GPU-снег: убрать блокировку main thread

Файлы: `src/game/visual/gpu_compute_snow_driver.gd`, `shaders/compute/blizzard_particles.glsl`.

Текущая проблема: `_dispatch_gpu_blizzard` делает `compute_list_end() → submit() → sync()`
каждый кадр, то есть main thread ждёт GPU. Плюс `_sync_multimesh_transforms()` продолжает
рисовать из CPU-массива `_snow_positions`, который в GPU-режиме не обновляется, — картинка
не соответствует симуляции.

План:

1. Два storage-буфера `_positions_buffers[2]`, индекс кадра `_current_buffer_idx`.
2. `_dispatch_gpu_blizzard` пишет в текущий буфер, вызывает `submit()` и **не** вызывает `sync()`.
3. Отдельный `_collect_previous_frame()`: `fence_wait` на fence предыдущего кадра, чтение второго
   буфера, `buffer_get_data`, раскладка в MultiMesh, создание нового fence, смена индекса.
4. `_exit_tree` — единственное место с `sync()`.
5. Шейдер: заменить жёстко привязанный `binding = 0` на два uniform-сета (по одному на буфер)
   или на push-constant с индексом; иначе ping-pong невозможен.
6. Проверить, что `active_particle_budget < PARTICLE_COUNT` не рассинхронизирует
   `visible_instance_count` и размер буфера.

Ожидаемый эффект: снятие per-frame stall, прирост fps на метели; цена — задержка частиц в 1 кадр.

### Г. Чанк-стример: суб-чанковая гранулярность и пулинг

Файл: `src/game/world/chunk_streamer.gd` (+ `GameConfigDef`).

Текущая проблема: `_drain_pending_queue` ограничен бюджетом по времени (`chunk_frame_budget_ms`),
но внутри спавнит **целый чанк** — один тяжёлый чанк даёт хитч. `_pending_queue.has(coord)` —
линейный поиск. `queue_free()` + новые ноды на каждом цикле — alloc churn.

План:

1. Работа измеряется в юнитах (`WORK_UNITS_PER_FRAME`, `UNITS_PER_PROP`, `UNITS_PER_CHUNK_SETUP`),
   а не в микросекундах: бюджет детерминирован и не зависит от загрузки машины.
2. `_pending` — `Dictionary[Vector2i, bool]` вместо `Array` (O(1) `has`).
3. `_work_queue: Array[Dictionary]` с полями `coord`, `phase`, `cursor`, `chunk_root`, `rng`, `points`;
   фаза 0 — setup (Node3D + Poisson-точки), далее по одной полосе `_populate_slice` за шаг.
4. `ChunkPool` (`class_name ChunkPool extends RefCounted`): `acquire_chunk_root` / `release_chunk_root`,
   держит до 8 свободных `Node3D`; при освобождении дети `queue_free`.
5. `_refresh_chunk_window` при деспавне возвращает ноду в пул, а не удаляет.

Риски: `_biome_model.get_zone_at` и `get_height_at` вызываются чаще — проверить, что они дешёвые;
порядок фаз должен сохранять детерминизм по `DeterministicRng`.

### Д. HUD: сигналы вместо опроса дерева

Файлы: `src/ui/hud/hud_controller.gd`, `src/core/inventory/quick_slot_model.gd`,
`src/services/event_bus.gd`.

Текущая проблема: `_process` каждый кадр вызывает `get_tree().get_nodes_in_group(&"player")`
и `quick_slots.get_snapshots(...)`, создавая массивы словарей на каждом кадре.

План:

1. `QuickSlotModel`: сигнал `changed`, эмитится в `bind_slot` и после успешного `try_use_slot`.
2. `HudController`: кэш `_player`, привязка при появлении, отписка от всех сигналов при исчезновении.
   `_process` удаляется, `_find_player()` остаётся только для редких действий по вводу
   (крафт, карта).
3. **Важно:** в `EventBus` нет сигналов `player_spawned` / `player_despawned`, на которые ссылается
   исходный патч. Нужно либо добавить их и эмитить из `PlayerController._ready` / `_exit_tree`
   (и из `GameSession`), либо привязаться к существующему `GameSession.app_state_changed`.
4. Кулдаун быстрых слотов тикает внутри модели — без `_process` HUD перерисовка кулдауна
   перестанет происходить. Нужен либо `tick` через `PlayerDomainState`, либо
   `queue_redraw()` из `QuickSlotBarControl` по таймеру, пока `cooldown > 0`.

### Е. C++ `JobSystem`: condvar вместо `yield()`

Файлы: `native_cpp/include/droj/core/job_system.hpp`, `native_cpp/src/core/job_system.cpp`.

Текущая проблема: `wait_for_counter` крутит `try_pop_or_steal` + `std::this_thread::yield()`,
сжигая квант main thread.

План:

1. В `JobCounter` добавить `std::mutex` + `std::condition_variable`; `decrement()` при переходе
   счётчика в 0 делает `notify_all()` под локом.
2. `wait_for_counter` — сначала помочь выполнить задачи (сохранить текущее поведение),
   затем `cv.wait(lk, predicate)`; опционально `wait_for(100us)` как страховка от потерянного
   уведомления.
3. Сохранить существующий API `value()` — на него опираются тесты
   `native_cpp/tests/test_native_core.cpp`.

Проверка: локально нет `g++`/`cmake`, сборка и тесты выполняются только в CI
(`g++ -std=c++20 -Wall -Wextra -Wpedantic -Werror`).

### Ж. `AudioService`: кэш стримов и честный выбор голоса

Файл: `src/services/audio_service.gd`.

Текущая проблема: `play_3d` каждый вызов делает `ResourceLoader.exists` + `ResourceLoader.load`;
голос выбирается round-robin (`_next_idx`), из-за чего длинные звуки (ambient, музыка) обрываются.

План:

1. `_stream_cache: Dictionary[StringName, AudioStream]` + `_load_stream(path)` с логом при промахе.
2. Выбор голоса: первый неиграющий, иначе — с минимальной позицией воспроизведения.
3. Заодно исправить `volume_db = linear_to_db(SettingsService.master_volume)`: громкость
   применяется к каждому источнику, а не к шине, поэтому при `master_volume = 0.85`
   каждый звук дополнительно глушится. Правильнее — выставлять громкость шины `Master` один раз.
4. `_synth_cache` не трогать: процедурные эффекты уже кэшированы.

### З. Тени: широковещание изменений настроек

Файлы: `src/services/settings_service.gd`, `src/game/world/chunk_streamer.gd`.

Текущая проблема: `SettingsService.shadows_enabled` читается только при создании чанка
(`_populate_slice`), поэтому переключение настройки в рантайме не применяется к уже
существующим чанкам.

План:

1. `SettingsService`: `signal settings_changed(key: StringName, value: Variant)`; эмитить в
   `apply_quality_preset`, в новых сеттерах `set_shadow_enabled` / `set_snow_enabled`,
   а также после `load_settings`, если значения изменились.
2. `ChunkStreamer`: подписка в `_ready`, `_on_settings_changed` проходит по `_active_chunks`
   и выставляет `cast_shadow` у `MultiMeshInstance3D`.
3. Учесть пул из блока Г: настройки нужно применять и к нодам, которые лежат в пуле.

---

## Проверка (что и как запускать)

```powershell
# 1. Импорт и открытие проекта (ловит ошибки парсинга и GDExtension)
& "D:\Godot\Godot_v4.7.2-stable_mono_win64\Godot_v4.7.2-stable_mono_win64.exe" --headless --editor --quit

# 2. Запуск игры без окна (ловит ошибки автозагрузок и main-сцены)
& "D:\Godot\Godot_v4.7.2-stable_mono_win64\Godot_v4.7.2-stable_mono_win64.exe" --headless --quit

# 3. C#-сборка
dotnet build Droj.csproj --configuration Release

# 4. Тесты (нужен установленный GdUnit4 в addons/gdUnit4)
godot --headless -s res://addons/gdUnit4/bin/GdUnitCmdTool.gd -a tests/unit -a tests/integration -a tests/smoke -c
```

Ожидаемые остаточные сообщения, не являющиеся ошибкой:

- `WARNING: N ObjectDB instances were leaked at exit` и
  `ERROR: N resources still in use at exit` при выходе из редактора — известное поведение
  headless-режима Godot, на запуск не влияет.

Локальное окружение:

- `dotnet` — есть;
- `gdlint`, `gdformat`, `g++`, `cmake`, `cl` — отсутствуют, поэтому линт GDScript и сборка
  C++ проверяются только в CI;
- Godot: `D:\Godot\Godot_v4.7.2-stable_mono_win64\Godot_v4.7.2-stable_mono_win64.exe`.

---

## Порядок коммитов

| # | Коммит | Статус |
|---|---|---|
| 1 | `chore: warning severity, CI на .NET 10 и автопоиск Godot` | `7c50f02` |
| 2 | `feat: AtomicFileWriter + миграция save_service/quest_service` | код готов, не закоммичен |
| 3 | `perf: chunk streamer work-queue + pool` | — |
| 4 | `perf: HUD signal-driven` | — |
| 5 | `perf: gpu snow async fence + ping-pong buffer` | — |
| 6 | `perf: job system condvar` | — |
| 7 | `fix: audio pool + stream cache` | — |
| 8 | `feat: settings change broadcast for shadows` | — |

Порядок выбран так, чтобы каждый коммит был самостоятельно проверяем: сначала инфраструктура,
затем сохранения (данные пользователя), затем производительность.
