# Нагрузочные испытания (ЛР4)

Сценарий k6 моделирует логин в setup, чтение каталога/профиля, think-time 1–3 секунды и опционально некорректные операции. `MODE=ramp|stress|soak|errors`. Ошибочная доля задаётся `ERROR_RATE=0.1` или `0.2`.

```sh
docker compose --profile load run --rm k6                       # smoke (1 VU, 5 iterations)
LOAD_MODE=ramp docker compose --profile load run --rm k6       # ступени 10..50 VU
LOAD_MODE=stress docker compose --profile load run --rm k6     # стресс и возврат
LOAD_MODE=soak LOAD_DURATION=30m LOAD_VUS=20 docker compose --profile load run --rm k6
LOAD_MODE=errors ERROR_RATE=0.2 LOAD_DURATION=30m docker compose --profile load run --rm k6
```

Запуск `stress`, `soak` и `errors` аналогичен с нужными env-переменными. Начальная лестница — 10 VU на 1 минуту, затем +10 VU в минуту. После первого уровня с p95 >500 ms/ошибками сокращать шаг до 2 VU. Не записывать пароль в историю shell; передавать его из CI secrets. Для воспроизводимости фиксировать версии образов и Docker CPU/RAM limits. Для локальной первичной оценки дополнительно снимать `docker stats --no-stream`; эти данные не разделяют API/БД и не заменяют Prometheus/cAdvisor. Значения из отчёта следует заполнить по summary и графикам конкретного запуска.
