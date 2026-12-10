# Добавление контента и миграция данных

1. Добавьте `.tres` в `data/stats/`, `data/items/` или `data/quests/` с уникальным ID.
2. Запустите `godot --headless -s tools/audit_resources.gd` для проверки дублей и ссылок.
3. При изменении формата сохранений увеличьте `SaveSchema.CURRENT_SCHEMA_VERSION` и добавьте мигратор.
