# Демонстрация Link Tracker

Проект сохраняет ссылки на GitHub и Stack Overflow, группирует их по тегам и доставляет уведомления об изменениях. Исходные Java-сервисы сохранены. Для очной защиты добавлены отдельный Nginx-фронтенд и профиль Bot `web`, не требующий Telegram. Веб-режим — одна рабочая область с Basic Auth; он предназначен для локальной демонстрации.

## Запуск и сборка

Требуются Docker Engine с Compose v2 на Linux (либо Linux VM Docker Desktop), OpenSSL, Python 3 и доступ к сети при первой сборке. Желательно выделить Docker не менее 6 ГБ RAM; сборка тоже требует памяти.

```sh
sh scripts/start.sh
# Внутри: init.sh, docker compose up -d --build --wait --wait-timeout 240
```

Открыть http://localhost:8080. Логин `demo`, пароль находится в `.env` (`WEB_PASSWORD`). `init.sh` генерирует случайные пароли и не перезаписывает существующие настройки. Порт меняется через `WEB_PORT` в `.env`. Java и Maven на хосте не нужны: сборка выполняется внутри Docker на Java 23 / Maven 3.9.9.

```sh
docker compose ps
docker compose logs --tail=80 bot scrapper
python3 scripts/smoke.py
```

Не используйте `down -v`, если нужны данные: это удаляет тома. Обычная остановка: `docker compose stop`; запуск сохранённого состояния: `docker compose start`. После переключения БД сначала выполните процедуру возврата узла ниже, прежде чем запускать все контейнеры.

## Архитектура

```mermaid
flowchart LR
    Browser[Браузер localhost:8080] --> Front[Nginx: HTML + JS + Basic Auth]
    Front --> Bot[Bot: Web API / consumer]
    Bot --> Redis[(Redis: кэш и уведомления)]
    Bot --> Firewall[iptables в scrapper-net]
    Firewall --> Scrapper[Scrapper: CRUD / producer / проверка обновлений]
    Scrapper --> Primary[(PostgreSQL primary)]
    Primary --> Standby[(PostgreSQL standby)]
    Scrapper --> Kafka[Kafka: 3 broker/controller]
    Kafka --> Bot
    Scrapper --> External[GitHub / Stack Overflow HTTPS]
```

`dto` содержит общие DTO и валидацию; `report` — Maven-модуль отчётов покрытия, не runtime-сервис. Liquibase применяет `migrations/master.xml` и SQL из `migrations/scripts/`. БД доступна Scrapper под ролью `tracker`, которая имеет CRUD-права, но не права superuser/DDL. Liquibase использует административную роль отдельно.

Веб-API использует фиксированный ID рабочей области 1 и не принимает произвольный ID пользователя. Исходные Telegram-команды остаются в коде; веб-профиль отключает обращения к Telegram. Запуск Telegram вне этого стенда требует токена и доступа в Интернет.

## Соответствие этапам задания

| Этап | Реализация | Что показать |
|---|---|---|
| 1: описание | Этот документ, README и презентация | Назначение, компоненты, схема взаимодействия |
| 2: hello-world | `GET /api/hello` через Nginx → Bot | JSON `Hello from Link Tracker` после входа |
| 2: отдельные front/back/actions | Nginx, Bot, Scrapper | `docker compose ps` и Dockerfile |
| 2: установка зависимостей | Compose: PostgreSQL, Redis, Kafka | Команды build / up и healthcheck |
| 3: INSERT/SELECT/UPDATE/DELETE | Добавление, список, изменение тегов, удаление | Интерфейс и `scripts/smoke.py` |
| 3: SQL-схема | `migrations/scripts/V1__init_schema.sql`, V2 | SQL и журнал Liquibase |
| 3: чтение/запись кэша | Redis `list:1`, TTL 30 секунд, инвалидация при изменении | Повторное чтение списка, `/api/cache` |
| 3: producer/consumer | Scrapper → Kafka → Bot → Redis → UI | Кнопка «Тест события» и уведомление |
| 4: сегментация / firewall | 6 сетей, отдельный namespace iptables | `scripts/firewall-demo.sh` |
| 5: отказ PostgreSQL | Физическая реплика, SIGKILL, ручное promotion | `scripts/db-failover.sh`, затем CRUD |
| 5: отказ брокера | 3 KRaft-узла, RF=3, min ISR=2, acks=all | `scripts/kafka-failover.sh` |
| 5: backup/restore | pg_dump / pg_restore в новую БД | `scripts/backup.sh`, `scripts/restore.sh` |
| 5: показатели обслуживания | Целевые значения и ограничения ниже | Объяснить SLO / MTTR / MTBF / RPO |

Тестовое событие явно помечено: оно не утверждает, что на GitHub действительно произошло обновление. Это воспроизводимый способ проверить реальный брокер без ожидания внешних изменений. Обычный планировщик Scrapper проверяет внешние API раз в 5 часов; GitHub работает без токена с меньшим лимитом, `GITHUB_TOKEN` можно задать для повышения лимита.

## Минимальный показ за 5 минут

1. **0:00–0:40:** назначение, схема, `docker compose ps`, команда сборки (полную первую сборку лучше выполнить заранее; повторная использует кэш).
2. **0:40–1:40:** добавить `https://github.com/spring-projects/spring-boot`, прочитать список, поменять тег, отфильтровать, создать тестовое событие и увидеть уведомление; удалить отдельную тестовую ссылку.
3. **1:40–2:30:** `sh scripts/firewall-demo.sh`: разрешённый порт, запрещённый порт, сегментация, отказ SQL при временном запрете и восстановление.
4. **2:30–3:30:** `sh scripts/db-failover.sh`, `python3 scripts/smoke.py`, затем вернуть старый узел `sh scripts/db-rejoin.sh`.
5. **3:30–4:20:** `sh scripts/kafka-failover.sh`: реальный лидер раздела выключается SIGKILL, публикация и обработка продолжаются.
6. **4:20–5:00:** `sh scripts/backup.sh`; передать напечатанный путь в `sh scripts/restore.sh backups/ИМЯ.dump`, показать восстановленные строки и цели надёжности.

Каждый сценарий можно демонстрировать отдельно. Тайминг зависит от ноутбука; заранее прогоните команды. Отправка презентации и исходников преподавателю выполняется владельцем проекта; публикация или рассылка автоматически не выполняется.

## Сети и firewall

| Сегмент | Подсеть | Участники / разрешения |
|---|---|---|
| edge | 172.30.0.0/24 | Front → Bot:8080 |
| api | 172.30.10.0/24 | Bot (.10) → Scrapper (.20):8081 |
| database | 172.30.20.0/24 | Scrapper → PostgreSQL (.10, .11):5432; репликация; Liquibase |
| cache | 172.30.30.0/24 | Bot → Redis:6379 |
| events | 172.30.40.0/24 | Bot / Scrapper → Kafka:9092; узлы Kafka ↔ 9093 |
| egress | 172.30.50.0/24 | Scrapper → публичный HTTPS:443 |

Сети api, database, cache и events имеют `internal: true`. edge допускает публикацию входного порта, egress — внешние запросы Scrapper. На хост опубликован только Front, только на `127.0.0.1`. Front не состоит в сетях БД, Redis и Kafka. Bot не состоит в сети БД. Если подсети заняты вашей VPN/другим проектом, измените их согласованно в Compose, firewall и проверочных скриптах.

Контейнер `scrapper-net` применяет настоящий iptables firewall в своём network namespace; Scrapper использует этот namespace через `network_mode: service:scrapper-net`. Только firewall получает `NET_ADMIN`; Java-контейнеры запускаются непривилегированным пользователем с `cap_drop: ALL`, read-only rootfs и `no-new-privileges`. До готовности firewall Scrapper не стартует.

Полный набор правил: `docker compose exec scrapper-net iptables-save` и `ip6tables-save`. Входящий трафик: loopback, ответы established/related, Bot → 8081; остальное REJECT. Исходящий: loopback/DNS, ответы, PostgreSQL:5432, Kafka:9092 и публичный HTTPS; приватные адреса и всё остальное запрещены. IPv6 запрещён. `firewall-demo.sh` вставляет временный REJECT **до** ESTABLISHED: ошибка видна даже на уже открытых JDBC-соединениях. `trap` удаляет это правило после проверки.

Это защита локального учебного стенда, не production-конфигурация: внутри сегментов нет TLS/mTLS, Kafka использует PLAINTEXT без SASL, администратор Docker имеет доступ к секретам контейнеров. Basic Auth без TLS допустим здесь только на loopback. Для удалённого размещения нужны HTTPS, управление секретами и аутентификация межсервисного трафика.

## Отказ PostgreSQL

Репликация физическая, **асинхронная**. Перед демонстрацией скрипт ждёт применения текущего WAL на standby, затем завершает primary через SIGKILL и вызывает `pg_promote`. Переключение ручное; это сознательное упрощение учебного стенда. JDBC содержит оба адреса с `targetServerType=primary`, поэтому после promotion новые соединения выбирают записываемый узел. Первые запросы во время переключения могут завершаться ошибкой; повторите их после восстановления пула.

```sh
sh scripts/db-failover.sh
python3 scripts/smoke.py
sh scripts/db-rejoin.sh
```

Старый primary **нельзя просто запустить**: возможны два независимых primary. Автоперезапуск PostgreSQL отключён. Перед SIGKILL записывается локальный маркер `.secrets/fenced-db`; `start.sh` откажется запускать стенд, пока старый узел не возвращён через `db-rejoin.sh`. `db-rejoin.sh` убеждается, что старый узел остановлен, сохраняет его старый каталог в `.fenced.TIMESTAMP`, выполняет новый `pg_basebackup` с действующего primary и запускает узел как standby. Роли после этого меняются местами. Следующий вызов `db-failover.sh` определяет роли динамически. Старые fenced-каталоги занимают место; удаляйте их вручную только после проверки восстановления и резервной копии.

Оба узла находятся на одном компьютере: отказ всего хоста этот стенд не переживёт. При произвольном внезапном отказе асинхронного primary возможна потеря ещё не переданного WAL; нулевой RPO не обещается.

## Отказ Kafka

Три узла совмещают роли broker/controller. Топики: 3 раздела, replication factor 3, min.insync.replicas 2; producer использует acks=all и idempotence. После потери одного лидера два оставшихся узла сохраняют кворум и избирают нового. Потеря двух узлов останавливает публикацию; это защищает подтверждённые записи от небезопасного выбора отставшей реплики.

`kafka-failover.sh` показывает метаданные, вычисляет лидера раздела 0, завершает его SIGKILL и проверяет публикацию и доставку нового сообщения; затем запускает выключенный узел. Между повторными сценариями дождитесь ISR из трёх узлов. Доставка в приложение как минимум однократная: при сбое между обработкой и commit возможен дубль уведомления.

## Backup / restore и обслуживание

`backup.sh` определяет текущий primary и создаёт `pg_dump -Fc` с закрытыми правами. `restore.sh` создаёт новую БД `restore_TIMESTAMP` и восстанавливает в неё настоящий дамп через `pg_restore --exit-on-error`; существующая рабочая БД не перезаписывается. Проверяйте строки и теги в выводе. Возврат этой БД в обслуживание можно выполнить, изменив имя БД в `SPRING_DATASOURCE_URL` и пересоздав Scrapper; после этого сбросьте кэш Redis. Это отдельная операция восстановления, не часть автоматического демонстрационного скрипта.

| Показатель | Цель / допущение | Обоснование и способ измерения |
|---|---|---|
| SLO | 99% успешных CRUD-запросов за час демонстрации | Учебный стенд на одном хосте; допускает до 36 с ошибок/простоя при равномерных запросах. Измерять долю успешных запросов, исключая ожидаемые 4xx |
| MTTR PostgreSQL | до 60 с при присутствующем операторе | Ручной promotion + обновление JDBC-соединений; секундомер от SIGKILL до успешного нового INSERT |
| MTTR Kafka | до 60 с при отказе одного узла | Выбор лидера и повторы producer/consumer; измерять до доставки нового события |
| MTBF | прогноз не установлен | Для учебного проекта нет достаточной статистики. Считать часы наблюдения / число незапланированных отказов; искусственные отказы учитывать отдельно |
| RPO PostgreSQL | зависит от отставания standby; цель <5 с | Асинхронная репликация. Контролировать replay lag и WAL LSN; не гарантия нулевой потери |
| Backup RPO | до 24 ч при ежедневном запуске backup.sh | Предлагаемый регламент, не установленный cron. Перед защитой сделать отдельный дамп |
| Restore RTO | до 5 мин для маленькой учебной БД | Проверять реальным восстановлением, включая проверку строк |
| Хранение | 7 ежедневных копий + внешняя копия | Локальный том не защищает от потери ноутбука; ротация и внешнее копирование выполняются оператором |

Это **целевые** значения, не заявленные результаты долговременного измерения. Реальные результаты текущего прогона фиксируются отдельно в `VERIFICATION.md`.

Основания настройки: [PostgreSQL 16: standby](https://www.postgresql.org/docs/16/warm-standby.html), [PostgreSQL 16: failover](https://www.postgresql.org/docs/16/warm-standby-failover.html), [Kafka 3.7: KRaft](https://kafka.apache.org/37/operations/kraft/), [Kafka: broker configs / min.insync.replicas](https://kafka.apache.org/37/configuration/broker-configs/).

## Проверки кода

```sh
# Unit tests в том же Java 23 окружении, что и сборка:
docker build --target test -t link-tracker-tests .
# Проверка развёрнутого приложения:
python3 scripts/smoke.py
# При локальной Java 23 все исходные тесты, включая Testcontainers:
./mvnw verify
```

Unit-stage не запускает Testcontainers. `smoke.py` проверяет уже работающий настоящий PostgreSQL / Redis / Kafka и удаляет собственную тестовую подписку; записи URL и уведомления могут оставаться как история тестирования.
