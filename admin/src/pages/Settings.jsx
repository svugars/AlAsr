import { useEffect, useState } from 'react';
import { api } from '../api.js';
import { useApi } from '../hooks.js';

const METHODS = [
  ['turkey', 'Diyanet (Турция)'],
  ['muslim_world_league', 'Muslim World League'],
  ['egyptian', 'Egyptian General Authority'],
  ['karachi', 'Karachi'],
  ['umm_al_qura', 'Umm al-Qura (Мекка)'],
  ['dubai', 'Dubai'],
  ['qatar', 'Qatar'],
  ['kuwait', 'Kuwait'],
  ['moon_sighting_committee', 'Moonsighting Committee'],
  ['singapore', 'Singapore'],
  ['north_america', 'ISNA (Сев. Америка)'],
  ['tehran', 'Tehran'],
];

function AppConfig() {
  const { data, error } = useApi('/config');
  const [cfg, setCfg] = useState(null);
  const [reciters, setReciters] = useState('');
  const [msg, setMsg] = useState('');

  useEffect(() => {
    if (data) {
      setCfg(data);
      setReciters(data.reciters.map((r) => `${r.id} | ${r.name}`).join('\n'));
    }
  }, [data]);

  if (error) return <div className="error">{error}</div>;
  if (!cfg) return null;

  const setEd = (k) => (e) => setCfg({ ...cfg, quranEditions: { ...cfg.quranEditions, [k]: e.target.value } });
  const set = (k) => (e) => setCfg({ ...cfg, [k]: e.target.value });

  const save = async (e) => {
    e.preventDefault();
    setMsg('');
    const list = reciters.split('\n').map((l) => l.split('|').map((s) => s.trim())).filter(([id, name]) => id && name).map(([id, name]) => ({ id, name }));
    try {
      const saved = await api('/config', { method: 'PUT', body: { ...cfg, reciters: list } });
      setCfg(saved);
      setMsg('Сохранено. Приложения получат новые настройки при следующем запуске.');
    } catch (err) {
      setMsg(`Ошибка: ${err.message}`);
    }
  };

  return (
    <form className="card form" onSubmit={save}>
      <h3>Настройки приложения (удалённая конфигурация)</h3>
      <div className="grid2">
        <label>Арабский текст (edition)<input value={cfg.quranEditions.arabic} onChange={setEd('arabic')} /></label>
        <label>Азербайджанский перевод<input value={cfg.quranEditions.az} onChange={setEd('az')} /></label>
        <label>Русский перевод<input value={cfg.quranEditions.ru} onChange={setEd('ru')} /></label>
        <label>Мин. поддерживаемая версия<input value={cfg.minSupportedVersion} onChange={set('minSupportedVersion')} /></label>
        <label>Метод расчёта по умолчанию
          <select value={cfg.defaultCalculationMethod} onChange={set('defaultCalculationMethod')}>
            {METHODS.map(([v, l]) => <option key={v} value={v}>{l}</option>)}
          </select>
        </label>
        <label>Мазхаб (Аср) по умолчанию
          <select value={cfg.defaultMadhab} onChange={set('defaultMadhab')}>
            <option value="hanafi">Ханафи</option>
            <option value="shafi">Шафии / Малики / Ханбали</option>
          </select>
        </label>
        <label>Чтец по умолчанию
          <select value={cfg.defaultReciter} onChange={set('defaultReciter')}>
            {cfg.reciters.map((r) => <option key={r.id} value={r.id}>{r.name}</option>)}
          </select>
        </label>
      </div>
      <label>Чтецы (по одному на строку: <code>папка на everyayah.com | Имя</code>)
        <textarea rows={6} className="mono" value={reciters} onChange={(e) => setReciters(e.target.value)} />
      </label>
      <p className="muted small">Идентификаторы переводов — с сайта api.alquran.cloud (например az.musayev, ru.osmanov, ru.porokhova).</p>
      {msg && <div className="note">{msg}</div>}
      <button className="btn">Сохранить</button>
    </form>
  );
}

function Password() {
  const [cur, setCur] = useState('');
  const [next, setNext] = useState('');
  const [msg, setMsg] = useState('');
  const save = async (e) => {
    e.preventDefault();
    try {
      await api('/password', { method: 'POST', body: { currentPassword: cur, newPassword: next } });
      setMsg('Пароль изменён');
      setCur('');
      setNext('');
    } catch (err) {
      setMsg(`Ошибка: ${err.message}`);
    }
  };
  return (
    <form className="card form" onSubmit={save}>
      <h3>Сменить пароль администратора</h3>
      <div className="grid2">
        <label>Текущий пароль<input type="password" value={cur} onChange={(e) => setCur(e.target.value)} autoComplete="current-password" /></label>
        <label>Новый пароль (мин. 8 символов)<input type="password" value={next} onChange={(e) => setNext(e.target.value)} autoComplete="new-password" /></label>
      </div>
      {msg && <div className="note">{msg}</div>}
      <button className="btn">Сменить</button>
    </form>
  );
}

export default function Settings() {
  return (
    <>
      <header className="page-head"><h1>Настройки</h1></header>
      <AppConfig />
      <Password />
    </>
  );
}
