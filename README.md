# SkinPulse

Нативное приложение для iPhone и интерактивный Home Screen виджет стоимости CS2-портфелей. Проект рассчитан на **iPhone 15 Pro с iOS 27.2.1**, а минимальная deployment target — **iOS 17.0**, чтобы использовать интерактивные WidgetKit buttons и AppIntents.

> Проект создан в Windows-окружении. Здесь невозможно запустить `xcodebuild`, iOS Simulator, подписание или тест на физическом iPhone. Перед использованием выполните сборку и чек-лист ниже на Mac с актуальным Xcode, который включает SDK iOS 27.2.1.

## Возможности

- Small, medium и large виджеты с тёмным premium-дизайном.
- Динамический зелёный/красный градиент по 24H; индикаторы 24H и 7D окрашиваются независимо.
- Создание, переименование, настройка и удаление локальных ссылок на портфели.
- Импорт списка доступных портфелей из аккаунта провайдера.
- Переключение портфелей стрелками непосредственно в medium/large виджете.
- Синхронизация выбранного портфеля между приложением и виджетом.
- Автоматический TimelineProvider и отдельный ручной `RefreshPortfolioIntent` с реальным сетевым запросом.
- Кэш в App Group, общие API-ключи в Keychain, Keychain Sharing между app/extension.
- Предотвращение одновременных refresh-запросов между процессами.
- Последняя удачная дата обновления, состояние загрузки, stale-индикатор и сохранение валидного кэша после ошибки.
- История и sparkline только из реальных ответов API и сохранённых снимков.
- Unit-тесты расчётов, состояний цвета, декодеров, переключения и сохранения кэша.

В проекте **нет демонстрационных цен, случайных данных или захардкоженных ключей**.

## Требования

1. Mac с актуальной macOS и Xcode, поддерживающим iOS 27.2.1 SDK.
2. iPhone 15 Pro с iOS 27.2.1 и включённым доверием к developer certificate.
3. Apple ID; для личной установки обычно достаточно бесплатной developer provisioning. TestFlight и App Store требуют платный Apple Developer Program.
4. PriceEmpire API key **или** CSFolder personal token. Секреты вводятся в приложении и не добавляются в Git.

## Быстрый запуск

### 1. Настройте идентификаторы

Откройте `Config.xcconfig` и замените все три значения на уникальные для своей команды:

```xcconfig
BUNDLE_IDENTIFIER_PREFIX = com.yourcompany
APP_GROUP_ID = group.com.yourcompany.SkinPulse
KEYCHAIN_ACCESS_GROUP = com.yourcompany.SkinPulse.shared
```

Получатся bundle ID:

- `com.yourcompany.SkinPulse`
- `com.yourcompany.SkinPulse.Widget`
- `com.yourcompany.SkinPulseTests`

`App Group` автоматически подставляется в оба entitlements-файла и оба Info.plist. Keychain access group формируется как `$(AppIdentifierPrefix)$(KEYCHAIN_ACCESS_GROUP)` и явно используется во всех Keychain-запросах приложения и расширения.

### 2. Откройте проект и выберите Team

1. Откройте `SkinPulse.xcodeproj` в Xcode.
2. Для targets **SkinPulse** и **SkinPulseWidget** выберите один и тот же Team в **Signing & Capabilities**.
3. Включите автоматическое управление подписанием.
4. Проверьте, что у обоих targets включены **App Groups** и **Keychain Sharing**, а значения совпадают с `Config.xcconfig`.
5. Не удаляйте существующие entitlements-файлы: Xcode может показать capabilities через UI, но значения уже заданы там.

### 3. Соберите и запустите

- Destination: ваш iPhone 15 Pro.
- Scheme: **SkinPulse**.
- Запустите **Product → Run**.
- Для unit-тестов выберите **Product → Test**.

CLI-проверка на Mac:

```bash
xcodebuild \
  -project SkinPulse.xcodeproj \
  -scheme SkinPulse \
  -configuration Debug \
  -destination 'platform=iOS Simulator,name=iPhone 15 Pro' \
  build test
```

Если в установленном Xcode симулятор называется иначе, подставьте имя из `xcodebuild -showdestinations -project SkinPulse.xcodeproj -scheme SkinPulse`.

### 4. Подключите портфель

1. В приложении откройте **Настройки** и сохраните ключ провайдера либо введите его в форме добавления.
2. Нажмите **+**.
3. Выберите PriceEmpire или CSFolder.
4. Нажмите **Загрузить доступные портфели**, затем выберите нужный. Можно также вручную ввести slug/ID.
5. Сохраните и нажмите кнопку обновления.
6. Добавьте виджет через jiggle mode Home Screen → **+** → **SkinPulse**.

Удаление в приложении удаляет только локальную ссылку и кэш; удалённый портфель у провайдера не изменяется.

## Провайдеры и точные ограничения

### PriceEmpire

Используются официальные endpoint'ы Trader API:

```text
GET https://api.pricempire.com/v4/trader/portfolios
GET https://api.pricempire.com/v4/trader/portfolios/{slug}
Authorization: Bearer YOUR_API_KEY
```

Официальные источники:

- https://pricempire.com/api
- https://pricempire.com/docs
- https://github.com/pricempire/pricempire

Текущая стоимость, валюта и 24H берутся из ответа портфеля. Денежные значения API находятся в minor units (cents). Состав берётся из `items`, `stats.holdings` и `currentPrice`.

**7D:** текущая реализация использует сохранённые приложением снимки с тем же composition hash. До появления подходящего наблюдения семидневной давности показывается «Недоступно». Enterprise-only `/v4/paid/items/prices/history` намеренно не требуется: так базовый проект не зависит от самого дорогого тарифа. Нельзя считать 7D сравнением с последним открытием приложения — такой расчёт здесь отсутствует.

### CSFolder

Используются официальные методы development contract:

```text
GET /v1/me/portfolios
GET /v1/me/portfolios/{portfolio_id}/holdings
GET /v1/me/portfolios/{portfolio_id}/transactions
GET /v1/me/portfolios/{portfolio_id}/history
Authorization: Bearer CSF_PAT_TOKEN
```

Официальные источники:

- https://csfolder.com/data-api
- https://docs.csfolder.com/en/portfolios/
- https://docs.csfolder.com/openapi.json

Нужен токен `csf_pat_…` со scope `portfolio:read`; владелец должен явно разрешить конкретные портфели. Project key и публичная ссылка не дают доступа.

Стоимость берётся из последнего доступного daily valuation snapshot. Денежные поля всегда USD cents, даже если `display_currency` отличается. 24H/7D рассчитываются по дневной истории, если рядом с нужной датой есть наблюдение. Если в окне найдена сделка/изменение состава, показатель скрывается, а не выдаётся за рыночную доходность.

**Важно:** на момент создания проекта документация CSFolder обозначает Data API как **development preview**, а production key provisioning — как подготавливаемый. Адаптер реализован по опубликованному OpenAPI, но его end-to-end проверка возможна только после реальной выдачи доступа.

Для публичного многопользовательского продукта токены пользователей следует хранить на своём защищённом backend. В этом персональном приложении владелец вводит собственный токен, он остаётся в Keychain устройства и нужен widget extension для независимого ручного обновления. Не распространяйте приложение со своим секретом.

## Как считается performance

```text
Percentage change = ((Current Value / Previous Value) - 1) × 100
```

- Previous value должно быть реальным историческим наблюдением.
- При нулевом/отсутствующем previous value результат недоступен.
- Для локальных снимков состав текущего и исторического портфеля должен совпадать.
- Для CSFolder используются ledger/transactions: найденное изменение состава блокирует metric.
- Эти проценты не называются TWR, IRR или гарантированной инвестиционной доходностью.
- Покупки и продажи не должны автоматически отображаться как рыночный рост/падение.

## Два независимых обновления

### Автоматическое

`PortfolioTimelineProvider.getTimeline` вызывает общий `PortfolioRefreshCoordinator` и возвращает `.after(now + 30 минут)`. Повторный автоматический сетевой запрос в течение 15 минут после успеха пропускается, чтобы ручной refresh не вызывал немедленный дублирующий запрос при перерисовке timeline.

iOS может отложить или объединить запуски. Интервал 30 минут — это запрос системе, **не обещание точного расписания**.

### Ручное

`RefreshPortfolioIntent`:

1. Показывает refreshing state.
2. Получает ключ из общего Keychain.
3. Выполняет и ожидает новый HTTPS-запрос.
4. Пересчитывает стоимость и metrics.
5. Сохраняет App Group cache.
6. Сохраняет timestamp либо ошибку, не стирая предыдущую стоимость.
7. Запрашивает перезагрузку timeline.

`flock` в App Group блокирует одновременную работу app/widget processes. Таймаут запроса — 20 секунд; для 429/503 есть один ограниченный retry с учётом `Retry-After`.

## Структура

```text
SkinPulse/
├── SkinPulse.xcodeproj/          # app, extension, tests, shared scheme
├── Config.xcconfig               # bundle IDs, App Group, Keychain group
├── SkinPulse/                    # SwiftUI app и assets
├── SkinPulseWidget/              # TimelineProvider и widget layouts
├── Shared/
│   ├── Networking/              # HTTP, PriceEmpire, CSFolder
│   ├── Intents.swift             # SelectPortfolio / RefreshPortfolio
│   ├── RefreshCoordinator.swift # единый refresh pipeline
│   ├── PerformanceCalculator.swift
│   ├── SharedStore.swift         # Codable state в App Group UserDefaults
│   └── KeychainStore.swift
├── SkinPulseTests/
└── tools/generate_xcodeproj.py  # регенерация project.pbxproj без зависимостей
```

После добавления Swift-файлов запустите `python3 tools/generate_xcodeproj.py`, чтобы заново включить их в targets.

## Чек-лист проверки на устройстве

- [ ] Debug build и unit tests проходят в Xcode.
- [ ] App Group и Keychain Sharing одинаковы у app/extension.
- [ ] PriceEmpire: импорт списка, refresh, неверный ключ, 429, offline.
- [ ] CSFolder: проверить только при реальном доступе к development API.
- [ ] Small: название, стоимость, 24H, refresh и timestamp не обрезаны.
- [ ] Medium: 24H/7D, стрелки и refresh не перекрываются.
- [ ] Large: sparkline/holdings не переполняют layout.
- [ ] Зелёный, красный, нейтральный и смешанный 24H/7D scenarios.
- [ ] Выбранный портфель сохраняется после перезапуска приложения.
- [ ] Стрелки обновляют название, стоимость и все показатели.
- [ ] Ручной refresh работает при полностью закрытом основном приложении.
- [ ] Во время refresh виден индикатор; после успеха обновляется timestamp.
- [ ] После ошибки остаётся прежняя стоимость и явно видны error/stale состояния.
- [ ] Автоматический refresh проверен без открытия приложения, без предположения о точном интервале.
- [ ] Dynamic Type и длинные названия портфелей не ломают читаемость.
- [ ] Нет секретов в логах, UserDefaults, Git или тексте ошибок.

## Сборка без Mac через GitHub Actions

Файл `.github/workflows/ios.yml` запускает проект на GitHub-hosted runner `xcode-27`. Выбираются Xcode 27.2, iOS 27.2 SDK и симулятор iPhone 17 с iOS 27.2. Выполняются `clean build test`; API-ключи для unit-тестов не нужны.

1. Создайте на GitHub репозиторий и загрузите в него содержимое папки `SkinPulse`.
2. В корне репозитория должны находиться `SkinPulse.xcodeproj`, `Config.xcconfig`, папки `Shared`, `SkinPulse`, `SkinPulseWidget` и скрытая папка `.github`. Также поддерживается один внешний уровень `SkinPulse/`.
3. Откройте вкладку **Actions**. Workflow запускается после push в `main`; его также можно запустить вручную через **Build and test SkinPulse → Run workflow**.
4. Дождитесь результата. При ошибке откройте шаг **Build app and run unit tests** или скачайте artifact `SkinPulse-build-results`.
5. Artifact содержит `xcodebuild`-журнал и `.xcresult`; это диагностические данные, а не приложение для установки на iPhone.

Стандартные GitHub-hosted runners в публичных репозиториях бесплатны. В приватных репозиториях macOS-сборки расходуют включённый compute-бюджет аккаунта, а после его исчерпания могут тарифицироваться. При необходимости установите spending limit в настройках биллинга GitHub.

Workflow не подписывает IPA и не заменяет финальную проверку на физическом iPhone 15 Pro. Подпись, App Groups, Keychain Sharing и установка на устройство настраиваются отдельно после успешной облачной сборки.
