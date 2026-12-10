# ADR-002: Форматы данных (.tres для контента, JSON v2 для сохранений)

- **Решение**: Баланс, оружие, предметы и квесты — в `.tres` (`ContentRegistry` + `tools/audit_resources.gd`). Сохранения и настройки — строго JSON с версией `SaveSchema.CURRENT_SCHEMA_VERSION = 2` и атомарной записью.
