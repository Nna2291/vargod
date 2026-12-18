# ЛР7 — статический анализ Kotlin

## Проверки и порог

- Detekt проверяет Kotlin-код; правило `CyclomaticComplexMethod` настроено с порогом **10** в [detekt.yml](../../config/detekt/detekt.yml). HTML/XML отчёты Gradle сохраняются в `**/build/reports/detekt/`.
- ktlint-gradle проверяет единый Kotlin style по `.editorconfig`.
- [code_metrics.py](../../scripts/code_metrics.py) считает для функций и файлов Halstead `n1`, `n2`, `N1`, `N2`, словарь, длину, объём `V = N·log2(n)`, сложность `D = (n1/2)·(N2/n2)` и трудоёмкость `E = V·D`. Правила лексического разбиения зафиксированы в скрипте; Cyclomatic Complexity окончательно проверяет Detekt.
- JSON-таблица метрик строится в `static-analysis/halstead-metrics.json`; первые функции по цикломатической сложности печатаются в stdout. Чтобы увидеть конкретные места, открыть Detekt HTML report.

## Результаты текущего исходного кода

Проанализированы 141 Kotlin-файл и 501 тело функции для токенизированных метрик. У Detekt — 0 нарушений порога CC=10 и 0 code smells. В `code_metrics.py` цикломатическая сложность для ранжирования считается лексически как `1 + число ветвлений` (`if`, циклы, `catch`, `when`, короткие логические условия); в CI этот приближённый показатель дополняет статический анализ Detekt.

| Функция | CC по лексическому счётчику | Halstead V | D | E |
|---|---:|---:|---:|---:|
| `MainLoop.dispatch` | 8 | 336.885 | 3.852 | 1,297.632 |
| `RuleParamsSchema.validate` | 8 | 249.982 | 14.500 | 3,624.746 |
| `RangeRule.validateParams` | 8 | 232.793 | 17.050 | 3,969.118 |
| `GeolocationService.isIpAddress` | 7 | 293.884 | 10.500 | 3,085.781 |

Halstead считает различные операторы `n1`, различные операнды `n2`, общее число операторов `N1` и операндов `N2`; затем `V = (N1+N2)·log2(n1+n2)`, `D = (n1/2)·(N2/n2)`, `E = V·D`. Для наибольшего объёма в текущем коде `CompositionRoot.bootstrap`: `V=1,654.187`, `D=4.393`, `E=7,266.056`. Это оценки сложности исходного текста по явно зафиксированному lexer-правилу, не runtime-профилирование.

## Запуск

```sh
./scripts/install-hooks.sh
./gradlew --no-daemon detekt ktlintCheck
python3 scripts/code_metrics.py --check
```

Hook `.githooks/pre-commit` запускает те же проверки перед коммитом. Его можно обойти стандартным `git commit --no-verify`. В GitHub Actions quality job выполняет Detekt, ktlint и расчёт метрик до backend tests; результаты прикладываются артефактом `static-analysis-lr7`.

Для сдачи показать отмеченные функции в исходниках, Detekt HTML/XML, таблицу Halstead JSON и job `Kotlin quality gates (LR7)` в `.github/workflows/ci.yml`. Порог 10 задаётся в `config/detekt/detekt.yml`; качество проверяется перед backend job через `needs: [quality]`.
