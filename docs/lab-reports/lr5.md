# ЛР5 — BDD для аутентификации

**Язык приложения:** Kotlin. В проекте уже работает регистрация и вход email+пароль, BCrypt, JWT, роли и stateless-аутентификация. Технический ADMIN создаётся из `VARGOD_ADMIN_EMAIL` / `VARGOD_ADMIN_PASSWORD`; CI получает секреты через GitHub Actions Secrets, а в репозитории тестовые пароли не хранятся.

Для существующего пути написана исполняемая Cucumber/JUnit BDD-спецификация [authentication.feature](../../api/src/test/resources/features/authentication.feature): регистрация → логин → защищённый `/me`, а также неверный пароль → HTTP 401. Оба сценария прошли в `bdd-runner` против поднятого Docker API. Серверный WARN об отказе сохранён в [lr2-e2e.log](artifacts/lr2-e2e.log).

**Ограничение:** обязательные для ЛР5 сценарии второго фактора, блокировки после лимита ошибок, восстановления блокировки и плановой смены пароля сейчас не реализованы в приложении. В Gherkin они отмечены `@pending-product-capabilities` и отображаются как skipped; поэтому считать ЛР5 завершённой нельзя. Секреты ADMIN защищены GitHub Secrets, временные учётные записи E2E удаляются после теста. Исполняемый BDD-отчёт: [bdd-tests/index.html](../../test-artifacts/bdd-tests/index.html); запуск: `docker compose --profile test run --rm bdd-runner`.

## Что показать по секретам

- В GitHub открыть **Settings → Secrets and variables → Actions**. Секрет `E2E_PASSWORD` читается в workflow как `${{ secrets.E2E_PASSWORD }}` и передаётся процессу Compose через окружение шага E2E; в репозитории хранится только имя секрета. При запуске API для admin-bootstrap можно передать `VARGOD_ADMIN_PASSWORD` тем же способом.
- В `.github/workflows/ci.yml` показать шаг `E2E smoke`: объявление `E2E_PASSWORD` в `env` и запуск `docker compose`. Значение секрета не выводится в лог.
- Для запуска BDD из IntelliJ IDEA сначала поднять стенд: `docker compose up -d --build db geolocation-mock api`. В Gradle Run Configuration выбрать `:api:test` и задать Environment variables `E2E_PASSWORD`, `VARGOD_BASE_URL=http://localhost:8080`, `APP_DB_URL=jdbc:postgresql://localhost:5432/vargod`, `APP_DB_USER`, `APP_DB_PASSWORD`, `CUCUMBER_TAGS=@e2e`. Секрет задаётся в Run Configuration локально и не коммитится; в BDD-тестах он читается из окружения. Если `E2E_PASSWORD` не задан, тест создаёт временный случайный пароль только для текущего прогона.

Это демонстрирует передачу секрета и интеграцию BDD в CI. Само по себе хранение секрета не реализует обязательные для задания MFA, лимит попыток, восстановление доступа и плановую смену пароля.
