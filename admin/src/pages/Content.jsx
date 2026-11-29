import { useState } from 'react';
import { useApi, fmtNum } from '../hooks.js';
import { surahName } from '../surahs.js';

const FEATURE_NAMES = {
  app_open: 'Запуск приложения',
  screen_view: 'Просмотр экрана',
  surah_open: 'Открытие суры',
  ayah_play: 'Прослушивание аята',
  ayah_bookmark: 'Закладка аята',
  qibla_open: 'Компас киблы',
  prayer_times_view: 'Время намазов',
  notification_toggle: 'Настройка напоминаний',
  language_change: 'Смена языка',
  reciter_change: 'Смена чтеца',
};

function Table({ title, head, rows }) {
  return (
    <div className="card">
      <h3>{title}</h3>
      {rows.length === 0 ? <p className="muted">Нет данных</p> : (
        <table>
          <thead><tr>{head.map((h) => <th key={h}>{h}</th>)}</tr></thead>
          <tbody>{rows.map((r, i) => <tr key={i}>{r.map((c, j) => <td key={j}>{c}</td>)}</tr>)}</tbody>
        </table>
      )}
    </div>
  );
}

export default function Content() {
  const [days, setDays] = useState(30);
  const { data, error } = useApi(`/stats/content?days=${days}`);
  if (error) return <div className="error">{error}</div>;
  const d = data || { topSurahs: [], topAyahs: [], reciters: [], features: [], screens: [] };

  return (
    <>
      <header className="page-head">
        <h1>Контент и функции</h1>
        <div className="seg">
          {[7, 30, 90, 365].map((x) => (
            <button key={x} className={x === days ? 'on' : ''} onClick={() => setDays(x)}>{x} дн.</button>
          ))}
        </div>
      </header>
      <section className="grid2">
        <Table title="Популярные суры" head={['Сура', 'Открытий']} rows={d.topSurahs.map((r) => [surahName(r.surah), fmtNum(r.n)])} />
        <Table title="Самые прослушиваемые аяты" head={['Аят', 'Прослушиваний']} rows={d.topAyahs.map((r) => [`${surahName(r.surah)} : ${r.ayah}`, fmtNum(r.n)])} />
        <Table title="Использование функций" head={['Функция', 'Событий']} rows={d.features.map((r) => [FEATURE_NAMES[r.key] || r.key, fmtNum(r.n)])} />
        <Table title="Чтецы" head={['Чтец', 'Прослушиваний']} rows={d.reciters.map((r) => [r.key, fmtNum(r.n)])} />
        <Table title="Экраны" head={['Экран', 'Просмотров']} rows={d.screens.map((r) => [r.key, fmtNum(r.n)])} />
      </section>
    </>
  );
}
