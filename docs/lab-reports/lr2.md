# ЛР2 — интеграционные и E2E-тесты

**Стек:** backend Kotlin/JVM 17, Spring Boot, PostgreSQL 16; JUnit 5; CI — GitHub Actions.

## Реализация и запуск

- Интеграционные тесты `JdbcExperimentRepositoryTest` используют отдельный PostgreSQL 16 из Compose. Схема инициализируется теми же Flyway-миграциями, что и приложение; перед каждым тестом данные очищаются.
- Тестовая БД не делит состояние с приложением. Compose задаёт `TEST_DB_URL` и тестовые реквизиты только контейнеру `test-runner`.
- Контейнер тестов: [tests/Dockerfile](../../tests/Dockerfile). Контейнер БД и последовательность запуска описаны в [docker-compose.yml](../../docker-compose.yml).
- HTML/XML-отчёты последнего запуска: [business-logic](../../test-artifacts/business-logic-tests/index.html), [data-access](../../test-artifacts/data-access-tests/index.html), [domain](../../test-artifacts/domain-tests/index.html), [BDD](../../test-artifacts/bdd-tests/index.html).
- E2E работает в disposable-контейнере: регистрация → вход → `/api/auth/me` → `GET /api/experiments?scope=mine` → неверный пароль. Ожидаемый отказ возвращает `401`; пароль и JWT не печатаются. Временная учётная запись удаляется trap-обработчиком после прогона. Запуск и загрузка логов при падении настроены в [CI](../../.github/workflows/ci.yml).
- Приложенная схема тестовой БД: [lr2-test-db-schema.sql](artifacts/lr2-test-db-schema.sql). Исходные миграции: [db/migration](../../data-access/src/main/resources/db/migration/).
- Лог API с зафиксированным отклонением неверного пароля: [lr2-e2e.log](artifacts/lr2-e2e.log).
- Демонстрация отказа PostgreSQL: [lr2-db-failure.log](artifacts/lr2-db-failure.log). Во время `SELECT pg_sleep(120)` тестовая БД остановлена в режиме `immediate`; клиент получил разрыв соединения (psql status 2), PostgreSQL записал `received immediate shutdown request` и `database system is shut down`. При последующем старте в логе видны crash recovery и повторная готовность принимать подключения.
- Перегрузка тестовой БД конкурирующими запросами: [lr2-db-overload.log](artifacts/lr2-db-overload.log). Скрипт запускает 48 параллельных соединений против лимита 20, test-db ограничена 0.5 CPU; PostgreSQL пишет длительности запросов и `FATAL: sorry, too many clients already`, затем снова принимает соединения.

## Проверка

Команды:

```bash
./scripts/run-lr2-tests.sh
docker compose up -d --build db api
docker compose --profile test run --rm e2e-runner
```

`run-lr2-tests.sh` удаляет одноразовый `test-db` через `trap` после успеха или ошибки тестов. У контейнера нет постоянного volume, а штатная БД приложения `db` не останавливается.

Чтобы специально показать отказ БД и его запись в server log, запусти `./scripts/demo-lr2-db-failure.sh`. Он завершит активный запрос, сохранит вывод клиента вместе с `docker compose logs test-db` и оставит только тестовую БД остановленной. Стек приложения останется доступен. Для обычного тестового прогона `run-lr2-tests.sh` создаст чистую тестовую БД заново.

Чтобы именно перегрузить БД конкурентной нагрузкой, запусти `./scripts/demo-lr2-db-overload.sh`. Он ограничивает одноразовую БД 20 соединениями и 0.5 CPU, затем запускает 48 клиентов. При превышении лимита запросы получают `FATAL`, это фиксируется в PostgreSQL log; после короткого всплеска проверяется восстановление соединений. Этот вариант оставляет test-db работающей для просмотра логов.

Прогон в тестовом контейнере: 34 unit/integration теста, 34 успешно (15 бизнес-логика, 15 доступ к данным, 4 домен); отдельный Cucumber прогон — 2 сценария успешно, 1 помечен skipped как ещё не реализованный продуктовый сценарий. E2E smoke завершился `PASS`; неверные данные аутентификации дали ожидаемый `401`. Для embedded режима PostgreSQL бинарник отсутствует для ARM64, поэтому тестовая фикстура поддерживает внешний URL тестовой БД; в CI и Compose это отдельный инстанс PostgreSQL.
