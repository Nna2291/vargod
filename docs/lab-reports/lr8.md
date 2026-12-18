# ЛР8 — интеграция с внешним сервисом и mock

## Внешний контракт и адаптер

В качестве внешнего «чёрного ящика» используется ipwho.is: `GET https://ipwho.is/{ip}`. Ответ содержит IP, город/регион, код и название страны, координаты и вложенный объект часового пояса. Копия минимальной спецификации OpenAPI лежит в [geolocation-provider.openapi.yaml](../contracts/geolocation-provider.openapi.yaml); формат и лимит бесплатного API описаны в [официальной документации](https://ipwhois.io/documentation).

API проекта предоставляет защищённый JWT endpoint `GET /api/integrations/geolocation/{ip}`. `GeolocationService` отделяет формат ответа внешней службы от DTO Vargod; адрес проверяется до сетевого вызова. Режим переключается только конфигурацией: `VARGOD_GEOLOCATION_BASE_URL=http://geolocation-mock:8080` для mock и `VARGOD_GEOLOCATION_BASE_URL=https://ipwho.is` для реального API.

## Mock, E2E и нагрузка

WireMock собирается из [Dockerfile](../../tests/geolocation-mock/Dockerfile), mapping `tests/geolocation-mock/mappings/geolocation-8.8.8.8.json` даёт воспроизводимый ответ для `8.8.8.8`. Compose публикует mock на `localhost:8088`; API обращается к контейнеру по `geolocation-mock:8080`. BDD сценарии проверяют mock-ответ, невалидный IP и отдельный реальный вызов. Запуск обеих версий:

```sh
bash scripts/run-lr8-e2e.sh
```

Реальный сценарий требует исходящего интернета и обращается к публичному API; для учебного/CI прогона с фиксированными данными применяется mock. CI запускает BDD с mock и затем real-mode проверку.

## Что реализовано и проверено

- Внешний сервис — **ipwho.is**, контракт вызова и примера ответа зафиксирован в OpenAPI YAML; адаптер преобразует ответ провайдера в DTO приложения.
- Mock собран Docker из `tests/geolocation-mock/Dockerfile`, запускается как Compose service `geolocation-mock`, образ называется `vargod-geolocation-mock:1.0`. Он стабильно возвращает тестовую запись для `8.8.8.8`. В нагрузочном режиме WireMock запускается с `--no-request-journal`: стандартный request journal хранит все входящие запросы в памяти и может исчерпать heap ([WireMock docs](https://wiremock.org/docs/standalone/java-jar/)).
- BDD по mock проверил HTTP 200 и тело ответа; отдельный сценарий подтвердил HTTP 400 для неверного IP до обращения к провайдеру. Третий BDD сценарий выполнил реальный защищённый запрос к ipwho.is и проверил двухбуквенный код страны. Все три сценария проходили в отдельных mock/real прогонах.
- Повторный mock BDD с отключённым request journal прошёл: 2 сценария, 0 ошибок. Лог: [lr8-mock-bdd.log](../../test-artifacts/lr8-mock-bdd.log). Отдельный прогон реального сценария к ipwho.is также завершился успешно: [lr8-real-bdd.log](../../test-artifacts/lr8-real-bdd.log).
- Mock тесты: `CUCUMBER_TAGS='@e2e and @lr8-mock'`; реальный тест: `CUCUMBER_TAGS='@e2e and @lr8-real'`. Скрипт переключает endpoint конфигурацией и возвращает API к mock режиму: [run-lr8-e2e.sh](../../scripts/run-lr8-e2e.sh). BDD HTML/XML сохраняются Gradle в `api/build/reports/tests/test/` и CI artifact `bdd-reports`.
- Нагрузочный `LOAD_MODE=geo` выполняет один geolocation запрос на итерацию; k6 ограничен `cpus: 1.0`, CPU/RAM API, БД и mock пишет `load/collect-resources.sh`. Для нагрузочного профиля используйте mock, а не публичный endpoint: бесплатный план ipwho.is ограничивает его 1,000 запросами/сутки и не предоставляет SLA ([документация провайдера](https://ipwhois.io/documentation)).
- Фиксированный mock-прогон на 200 RPS и 2 минуты: [summary JSON](../../load-results/lr8-mock/k6-summary.json), [latency/errors](../../load-results/lr8-mock/latency-errors.png), [CPU/RAM](../../load-results/lr8-mock/cpu-memory.png), [ресурсы JSON](../../load-results/lr8-mock/resources-summary.json).

В измерении на 200 RPS получено 24 001 HTTP-запрос (включая setup), 199.89 RPS, p50 — 1.62 ms, p95 — 5.18 ms, p99 — 144.70 ms, max — 479.73 ms; ошибки и dropped iterations — 0. k6 использовал пул из 400 preallocated VU (максимум 520), реально одновременно — до 32 при старте, обычно 1. Контейнер k6 ограничен одним CPU.

| Компонент | CPU min / median / max, % | RAM min / median / max, MiB |
|---|---:|---:|
| API (`cpus: 2.0`) | 15.09 / 26.32 / 49.98 | 399.8 / 408.8 / 409.3 |
| WireMock | 10.28 / 12.79 / 52.00 | 89.12 / 144.20 / 162.50 |
| PostgreSQL | 0 / 0 / 1.60 | 36.31 / 36.31 / 36.40 |
| k6 (`cpus: 1.0`) | 7.55 / 14.82 / 23.55 | 66.07 / 112.90 / 113.40 |

У WireMock RAM выросла при старте, затем после GC вернулась примерно к 145 MiB и держалась на плато на большей части замера; отключение request journal исключает хранение каждого запроса в heap.

Нагрузочный режим `LOAD_MODE=geo` делает ровно один запрос к интеграции на итерацию; k6 ограничен одним CPU. Для двухминутного фиксированного профиля используйте рабочие 200 RPS из ЛР4 (или измеренное значение для другого компьютера):

```sh
docker compose up -d --build db geolocation-mock api
LOAD_MODE=geo LOAD_RATE=200 LOAD_DURATION=2m LOAD_RESULT_NAME=lr8-mock \
  docker compose --profile load run --rm k6
```

`k6-summary.json` содержит RPS, задержки, проверки и ошибки. Ресурсы API, mock, БД и k6 параллельно собираются скриптом `load/collect-resources.sh`; затем графики и min/max/median создаются `load/summarize_resources.py`.
