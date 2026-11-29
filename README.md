# AlAsr

Мобильное приложение для мусульман (Android и iOS) с сервером статистики и админ-панелью.

> **AZ:** Namaz vaxtları və xatırlatmalar, Qiblə kompası, Quran — ərəbcə mətn, Azərbaycan və rus dillərinə tərcümə, hər ayənin ayrıca səsləndirilməsi. Admin paneldə istifadəçi statistikası, elanlar və tətbiq ayarları.

## Возможности

**Приложение (`mobile/`, Flutter):**

- 🕌 **Время намазов** по GPS или выбранному городу: Фаджр, восход, Зухр, Аср, Магриб, Иша. Расчёт выполняется на телефоне и работает без интернета.
  - 12 методов расчёта (Diyanet, MWL, Umm al-Qura и др.).
  - Мазхаб для времени Аср: ханафи или шафии.
  - Обратный отсчёт до следующего намаза.
- 🔔 **Напоминания о намазе**: локальные уведомления на 7 дней вперёд.
  - Можно включить или выключить для каждого намаза.
  - Можно напоминать в момент наступления или за 5–30 минут.
- 🧭 **Компас киблы**: использует датчик телефона, показывает угол от севера.
- 📖 **Коран**: 114 сур.
  - Арабский текст (Усмани) с правильным шрифтом Amiri Quran.
  - Переводы на **азербайджанский** (Mammadaliyev) и **русский** (Кулиев), каждый включается отдельно.
  - После первой загрузки работает **офлайн**.
  - Поиск сур, «Продолжить чтение», закладки, копирование аята, размер шрифта.
- 🔊 **Аудио по аятам**: каждый аят слушается отдельно; можно «Слушать всё» или «Слушать отсюда». 5 чтецов на выбор.
- 🌐 Интерфейс на азербайджанском и русском; светлая и тёмная тема.
- 📊 Анонимная статистика (пользователь может её отключить) и объявления из админ-панели.

**Сервер (`backend/`, Node.js + SQLite):**

- Анонимная регистрация устройств и приём событий использования.
- Удалённая настройка приложения: переводы, чтецы, метод расчёта по умолчанию.
- Объявления на двух языках с периодом показа.
- API для админ-панели с входом по паролю (JWT).

**Админ-панель (`admin/`, React):** открывается по адресу `/admin`.

- **Обзор:**
  - установки, DAU / WAU / MAU, сессии, прослушивания аятов;
  - графики по дням;
  - разбивка по платформам, языкам, странам и версиям;
  - удержание (retention) D1 / D7 / D30.
- **Контент:** популярные суры и аяты, использование функций, чтецы, экраны.
- **Пользователи:** список с поиском и фильтрами, история событий пользователя, удаление, экспорт в CSV.
- **Объявления:** создание, редактирование и удаление (AZ / RU).
- **Настройки:** удалённая конфигурация приложения, смена пароля.

## Структура

```
AlAsr/
├── mobile/     Flutter-приложение (Android + iOS)
├── backend/    API + статистика (Node.js 22, SQLite)
├── admin/      Админ-панель (React + Vite), собирается в admin/dist и раздаётся сервером
├── Dockerfile  Сервер + админ-панель в одном контейнере
└── .github/workflows/ci.yml   Тесты и сборка APK / iOS в GitHub Actions
```

## 1. Запуск сервера и админ-панели

### Вариант А: Docker (рекомендуется)

```bash
cp backend/.env.example .env
```

В `.env` задайте `ADMIN_PASSWORD` и `JWT_SECRET`. Длинный случайный `JWT_SECRET` можно получить командой `openssl rand -hex 32`. Затем запустите:

```bash
docker compose up -d --build
```

Админ-панель: `http://ВАШ_СЕРВЕР:8080/admin`. Логин: `admin`, пароль из `.env`.

База данных хранится в Docker-томе `alasr-data`. Для работы в интернете поставьте перед сервером nginx или Caddy с HTTPS и задайте `TRUST_PROXY=1`.

### Вариант Б: без Docker (нужен Node.js 22.13+)

```bash
cd admin && npm ci && npm run build && cd ..
```

```bash
cd backend && npm ci
```

```bash
ADMIN_PASSWORD=ваш-пароль JWT_SECRET=$(openssl rand -hex 32) npm start
```

Если `ADMIN_PASSWORD` не задан, при первом запуске пароль сгенерируется и выведется в лог. Сменить его можно в админ-панели: **Настройки**.

Для разработки админ-панели: `cd admin && npm run dev`. Запросы к API проксируются на `localhost:8080`.

Тесты сервера: `cd backend && npm test`.

## 2. Сборка мобильного приложения

Нужен [Flutter](https://docs.flutter.dev/get-started/install) 3.50+. Для Android нужен Android Studio, для iOS — macOS с Xcode.

```bash
cd mobile
```

```bash
flutter pub get
```

Запуск на подключённом телефоне или эмуляторе:

```bash
flutter run --dart-define=API_BASE_URL=https://api.ваш-домен.az
```

Android APK / App Bundle для Google Play:

```bash
flutter build appbundle --release --dart-define=API_BASE_URL=https://api.ваш-домен.az
```

iOS (дальше откройте `ios/Runner.xcworkspace` в Xcode и загрузите в App Store):

```bash
flutter build ipa --release --dart-define=API_BASE_URL=https://api.ваш-домен.az
```

`API_BASE_URL` — адрес вашего сервера. Если его не указать, приложение работает полностью, но без статистики, объявлений и удалённых настроек.

### Подпись Android для Google Play

1. Создайте ключ:

   ```bash
   keytool -genkey -v -keystore ~/alasr-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   ```

2. Создайте файл `mobile/android/key.properties`. Он уже в `.gitignore`, **не загружайте его на GitHub**:

   ```properties
   storePassword=...
   keyPassword=...
   keyAlias=upload
   storeFile=/полный/путь/к/alasr-upload.jks
   ```

Без этого файла релизная сборка подписывается отладочным ключом. Для тестов этого достаточно, для Google Play нет.

### Идентификаторы

- Android `applicationId` и iOS Bundle ID: `az.lumris.alasr`. При необходимости измените их в `android/app/build.gradle.kts` и в Xcode.

### GitHub Actions

При каждом push запускаются:
- тесты сервера;
- сборка админ-панели;
- `flutter analyze` и `flutter test`;
- сборка APK (скачивается в разделе **Actions → Artifacts**);
- проверочная сборка iOS.

Чтобы APK сразу обращался к вашему серверу, задайте переменную репозитория `API_BASE_URL`: **Settings → Secrets and variables → Actions → Variables**.

## API

| Метод | Путь | Описание |
|---|---|---|
| POST | `/api/v1/devices/register` | Регистрация анонимного устройства (UUID) |
| POST | `/api/v1/events` | Пакет событий: `app_open`, `surah_open`, `ayah_play`, `qibla_open`, … |
| GET | `/api/v1/config` | Удалённые настройки приложения |
| GET | `/api/v1/announcements?lang=az\|ru` | Активные объявления |
| POST | `/api/admin/login` | Вход администратора → JWT |
| GET | `/api/admin/stats/{overview,timeseries,breakdowns,content,retention}` | Статистика |
| GET/DELETE | `/api/admin/devices[/:id]` | Пользователи |
| GET | `/api/admin/export/devices.csv` | Экспорт |
| CRUD | `/api/admin/announcements` | Объявления |
| GET/PUT | `/api/admin/config` | Удалённые настройки |

## Конфиденциальность

Приложение не собирает имён, телефонов, e-mail и точных координат. На сервер отправляются:
- случайный ID устройства;
- платформа, версия ОС и приложения, модель устройства;
- язык, страна из настроек телефона, часовой пояс;
- анонимные события использования.

Местоположение используется только на телефоне для расчёта времени намаза и киблы. Пользователь может отключить статистику в настройках. Для публикации в Google Play и App Store нужна страница с политикой конфиденциальности: этот раздел можно взять за основу.

## Источники и лицензии

- Текст Корана и переводы: [api.alquran.cloud](https://alquran.cloud/api). Арабский текст — проект [Tanzil](https://tanzil.net), распространяется без изменений с указанием источника.
- Аудио по аятам: [everyayah.com](https://everyayah.com).
- Расчёт времени намазов: библиотека [adhan](https://pub.dev/packages/adhan) (MIT).
- Шрифт Amiri Quran: SIL Open Font License 1.1 (`mobile/assets/fonts/AmiriQuran-OFL.txt`).
