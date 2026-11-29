// Public privacy policy page (required for Google Play and the App Store): GET /privacy
const page = `<!doctype html>
<html lang="ru"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>AlAsr — Privacy Policy</title>
<style>body{font:16px/1.6 system-ui,sans-serif;max-width:760px;margin:0 auto;padding:24px 16px;color:#1c2420;background:#f5f6f4}
h1{color:#0f7b5f}h2{margin-top:32px}@media(prefers-color-scheme:dark){body{background:#101513;color:#e6ece8}}</style></head>
<body>
<h1>AlAsr — Privacy Policy</h1>

<h2>Azərbaycan dili</h2>
<p>AlAsr adınızı, telefon nömrənizi, e-poçtunuzu və ya dəqiq koordinatlarınızı serverə göndərmir.</p>
<p><b>Məkan</b> yalnız telefonda namaz vaxtlarını və Qiblə istiqamətini hesablamaq üçün istifadə olunur.</p>
<p><b>Anonim statistika</b> (ayarlarda söndürülə bilər): təsadüfi cihaz ID-si, platforma, OS və tətbiq versiyası, cihaz modeli, dil, ölkə (telefon ayarlarından), saat qurşağı və istifadə hadisələri (məs. açılan surə, dinlənilən ayə).</p>
<p>Seçdiyiniz öz azan faylı yalnız telefonda saxlanılır. Məlumatlar satılmır və üçüncü tərəflərə verilmir.</p>

<h2>Русский</h2>
<p>AlAsr не отправляет на сервер ваше имя, телефон, e-mail или точные координаты.</p>
<p><b>Местоположение</b> используется только на телефоне для расчёта времени намаза и направления киблы.</p>
<p><b>Анонимная статистика</b> (отключается в настройках): случайный ID устройства, платформа, версии ОС и приложения, модель устройства, язык, страна (из настроек телефона), часовой пояс и события использования (например, открытая сура, прослушанный аят).</p>
<p>Выбранный вами файл азана хранится только на телефоне. Данные не продаются и не передаются третьим лицам.</p>

<h2>English</h2>
<p>AlAsr does not send your name, phone number, e-mail or precise location to any server. Location is used on the device only, to calculate prayer times and the Qibla direction. Optional anonymous statistics (can be turned off in Settings): random device ID, platform, OS and app version, device model, language, country from phone settings, time zone and usage events. Custom azan files stay on the device. Data is not sold or shared with third parties.</p>
</body></html>`;

module.exports = (_req, res) => res.type('html').send(page);
