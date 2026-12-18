# ЛР6 — трассировка и стоимость логирования

## Реализация

Для Spring Boot API подключены Micrometer Tracing, мост OpenTelemetry и OTLP exporter. Входящие HTTP-запросы и исходящий `RestClient` получают трассы; Jaeger all-in-one принимает OTLP через `4318` и показывает трейс на `http://localhost:16686`. Флаг `VARGOD_TRACING_ENABLED` включает/выключает tracing, `VARGOD_TRACING_SAMPLE_PROBABILITY` задаёт долю выборки. Уровень прикладного логирования задаётся `VARGOD_LOG_LEVEL`: `INFO` — обычный профиль, `DEBUG` — расширенный. Переключатели находятся в конфигурации окружения, instrumentation не захардкожена в бизнес-логике.

## Сравнение

Скрипт [run-lr6-comparison.sh](../../scripts/run-lr6-comparison.sh) выполняет один и тот же профиль k6 в трёх режимах: baseline (`tracing=false`, `INFO`), tracing (`true`, `INFO`) и расширенный лог (`false`, `DEBUG`). По умолчанию каждый прогон длится 2 минуты при 50 запросах/с. Собираются RPS, ошибки, p50/p95/p99, пропущенные итерации, а также CPU и RAM каждого контейнера. Это сравнение окружений на одной машине; Docker Stats не разделяет CPU логирования и бизнес-операций по стеку.

Один фактический прогон на локальной машине выполнен при 50 RPS в течение 2 минут на профиль. Во всех режимах ошибки и потерянные итерации — 0; ниже — показатели API. RAM выше в более поздних прогонах, а медианный CPU ниже, поэтому отличие в несколько MiB можно показать, но причинный процент накладных расходов эти последовательные одиночные замеры не доказывают.

| Режим | RPS | p50, ms | p95, ms | p99, ms | CPU API median, % | RAM API median, MiB |
|---|---:|---:|---:|---:|---:|---:|
| Baseline (`INFO`, tracing off) | 49.95 | 3.007 | 4.862 | 6.794 | 20.00 | 263.85 |
| Tracing (`INFO`, tracing on) | 49.94 | 2.787 | 4.464 | 6.181 | 16.42 | 275.95 |
| Verbose logging (`DEBUG`, tracing off) | 49.97 | 2.753 | 4.574 | 6.208 | 15.71 | 271.45 |

При включённой трассировке медианная RAM в этом прогоне на 12.1 MiB (4.6%) выше baseline; при DEBUG — на 7.6 MiB (2.9%). p95 не вырос, а CPU в последовательных прогонах снижался — вероятнее всего, здесь видны прогрев и шум окружения, поэтому нельзя утверждать, что включённая диагностика ускоряет API. Для строгой оценки overhead следует повторить прогоны в перемешанном порядке и сравнивать медианы нескольких повторов.

Таблицу [CSV](../../load-results/lr6/lr6-comparison.csv) и график [PNG](../../load-results/lr6/lr6-comparison.png) сформировал скрипт:

```sh
RATE=50 DURATION=2m bash scripts/run-lr6-comparison.sh
```

Отдельные k6 JSON и ресурсы каждого сценария сохраняются в [load-results/lr6](../../load-results/lr6/): `baseline/`, `tracing/`, `verbose-logging/`. Для показа трассы открыть Jaeger `http://localhost:16686`, выбрать service `vargod-api`. Trace `b5a0c1236807bf9e831ea932706de85c` сохранён в [lr6-geolocation-trace.json](artifacts/lr6-geolocation-trace.json): там видны входящий HTTP span endpoint'а и дочерний client span к `http://geolocation-mock:8080/8.8.8.8`. Ещё один пример для `/api/auth/me`: [lr6-auth-me-trace.json](artifacts/lr6-auth-me-trace.json). Для проверки самого collector в каждом resource CSV/JSON также есть CPU/RAM контейнера Jaeger.
