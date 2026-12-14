# Link Tracker

Приложение Сторожева Юрия Игоревича для отслеживания ссылок GitHub и Stack Overflow, созданное в рамках Академии Бэкенда. Для защиты по «Безопасности ВС» добавлены простой веб-интерфейс и воспроизводимый Docker-стенд.

## Быстрый запуск

Нужны Docker с Compose v2 и OpenSSL. Java 23 и Maven устанавливаются внутри сборочного контейнера.

```sh
sh scripts/start.sh
```

Откройте **http://localhost:8080**. Логин **demo**, случайный пароль — значение `WEB_PASSWORD` в локальном `.env`. Секреты генерируются при первом запуске и исключены из Git. Порт можно изменить через `WEB_PORT`.

В интерфейсе можно добавлять/удалять ссылки, менять теги, фильтровать список и отправлять тестовые события через настоящий Kafka. Telegram-токен для веб-режима не нужен.

![Веб-интерфейс](docs/screenshots/web-desktop.png)

## Что входит в стенд

- **Front:** Nginx и обычные HTML/CSS/JavaScript, без npm и фронтенд-фреймворков.
- **Bot:** существующий Spring Boot сервис с веб-API, Redis-кэшем и Kafka-consumer.
- **Scrapper:** существующий Spring Boot сервис с PostgreSQL CRUD, проверкой внешних обновлений и Kafka-producer.
- **PostgreSQL:** primary + физический standby, Liquibase, скрипты переключения и резервного копирования.
- **Kafka:** три KRaft-узла, репликация 3, min ISR 2; **Redis:** кэш и история уведомлений.
- **Сети:** отдельные сегменты и реальный iptables firewall в namespace Scrapper. Опубликован только локальный порт фронтенда.

## Проверка и защита

```sh
python3 scripts/smoke.py                    # CRUD, Redis, Kafka и авторизация
docker build --target test -t link-tracker-tests .  # Unit-тесты на Java 23
sh scripts/verify.sh                       # Также firewall, сбои БД/Kafka и backup/restore
```

Последняя команда намеренно временно прерывает работу учебных узлов. После PostgreSQL failover старый primary возвращается как standby; данные сохраняются. Не запускайте старый primary вручную до `sh scripts/db-rejoin.sh`.

- [Сценарий защиты, требования, сети и показатели надёжности](docs/DEFENSE.md)
- [Презентация в PDF](output/pdf/link-tracker-defense.pdf) · [HTML-версия](docs/defense.html)
- [Результаты выполненных проверок](docs/VERIFICATION.md)

Все подробности ограничений описаны в сценарии: переключение PostgreSQL ручное, репликация асинхронная, SLO/MTTR — целевые значения. Стенд рассчитан на локальную защиту; для публичного сервера потребуются HTTPS и дополнительная аутентификация внутренних сервисов.

Остановка с сохранением данных: `docker compose stop`. **Не используйте `docker compose down -v`, если нужны данные.**

## Исходная архитектура Telegram-режима

Ниже — схемы исходного проекта. Веб-режим расширяет существующие сервисы; актуальная схема развёртывания приведена в [сценарии защиты](docs/DEFENSE.md).

## Схемы

### Приложение

<div align="center">

<img src="meta/Верхнеуровнево.png" alt="Архитектура приложения" width="700"/>
<br/>
<em>Рис. 1. Архитектура приложения</em>

</div>

### Компоненты Bot’а

<div align="center">

<img src="meta/FSM.png" alt="FSM конечного автомата" width="700"/>
<br/>
<em>Рис. 2. Конечный автомат (FSM) команд бота</em>

</div>

<div align="center">

<img src="meta/Работа%20с%20FSM.png" alt="Работа с FSM" width="700"/>
<br/>
<em>Рис. 3. Работа с FSM</em>

</div>

<div align="center">

<img src="meta/Работа%20с%20контекстом.png" alt="Контекст общения" width="700"/>
<br/>
<em>Рис. 4. Получение и хранение контекста диалога</em>

</div>

### Компоненты Scrapper’а

<div align="center">

<img src="meta/БД%20данные.png" alt="ER-диаграмма базы данных" width="700"/>
<br/>
<em>Рис. 5. ER-диаграмма базы данных ссылок</em>

</div>

<div align="center">

<img src="meta/Работа%20с%20данными.png" alt="Слой доступа к данным" width="700"/>
<br/>
<em>Рис. 5. Слой доступа и адаптеры к данным</em>

</div>

<div align="center">

<img src="meta/Работа%20с%20обновлениями.png" alt="Поток обновлений" width="700"/>
<br/>
<em>Рис. 6. Поток обновлений (tracker) Scrapper’а</em>

</div>

