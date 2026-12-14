# Проверка 13 декабря 2026 года

Проверено на этом ноутбуке, Linux / Docker Engine 28.3.1 / Compose 2.38.1.

| Проверка | Результат |
|---|---|
| `docker compose build` | Java 23 / Maven 3.9.9: оба Java-сервиса, Nginx и firewall успешно собраны |
| Unit-stage `docker build --target test` | **24 теста, 0 ошибок, 0 пропусков** (14 Bot + 10 Scrapper) |
| HTTP smoke | Без авторизации 401; hello-world; INSERT/SELECT/UPDATE/DELETE; невалидный URL 400; дубликат 409 |
| Redis | Запись списка, повторное чтение с десериализацией, TTL и инвалидация после изменения |
| Kafka | Подтверждённая публикация и получение именно нового события consumer-ом |
| Браузер | Добавление, изменение тегов, отправка и получение события; desktop 1280 px и mobile 390 px; нет JS-ошибок и горизонтального overflow |
| Firewall | PostgreSQL:5432 разрешён; Kafka controller:9093 запрещён; Bot не подключается к сети БД |
| Отключение нужного правила | REJECT на БД приводит к HTTP 500 при некэшированном SELECT; после удаления правила SELECT успешен |
| PostgreSQL SIGKILL | `postgres-primary` выключен; `postgres-standby` promoted; новый CRUD и Kafka smoke успешны |
| Возврат старой БД | Старый каталог сохранён; новый basebackup; старый узел вернулся в `streaming:async` |
| Kafka SIGKILL | Выключен kafka-2, лидер раздела 0; новым лидером стал kafka-3; новое событие успешно доставлено |
| Финальное состояние | Все 10 работающих контейнеров healthy; ISR каждого Kafka-раздела снова содержит 3 узла |
| Backup/restore | Реальный дамп восстановлен в `restore_20261213_154125`; сохранена ссылка с тегами `{java,защита}` |

После прогона роли БД поменялись: **postgres-standby — текущий primary, postgres-primary — standby**. Имена контейнеров не являются источником истины; проверяется `pg_is_in_recovery()`. Демо-ссылка Spring Boot оставлена для показа. Старые Docker-тома исходного Kafka-кластера сохранены; новый KRaft-кластер использует `kraft-*-data`.

Полный вывод: [сценарии развёртывания](evidence/deployment.txt), [unit-тесты](evidence/unit-tests.txt). Скриншоты: [desktop](screenshots/web-desktop.png), [mobile](screenshots/web-mobile.png).

Время самого promotion в скрипте попало в одну секунду часов; это не измерение полного MTTR приложения. Долговременные SLO/MTBF не измерялись. Полная исходная Testcontainers-suite не запускалась; выполнены unit-тесты и отдельные сквозные проверки реального развёрнутого стека. Первая сборка и конфигурация сети исправлялись до успешного прогона.
