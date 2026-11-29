import { useState } from 'react';
import { api, downloadCsv } from '../api.js';
import { useApi, fmtDate, fmtNum } from '../hooks.js';
import { surahName } from '../surahs.js';

const PAGE = 50;

function DeviceDetail({ id, onClose, onDeleted }) {
  const { data, error } = useApi(`/devices/${id}`);
  const remove = async () => {
    if (!window.confirm('Удалить пользователя и всю его статистику?')) return;
    await api(`/devices/${id}`, { method: 'DELETE' });
    onDeleted();
  };
  return (
    <div className="modal-bg" onClick={onClose}>
      <div className="card modal" onClick={(e) => e.stopPropagation()}>
        <header className="page-head">
          <h3>Пользователь</h3>
          <button className="btn ghost" onClick={onClose}>✕</button>
        </header>
        {error && <div className="error">{error}</div>}
        {data && (
          <>
            <dl className="kv">
              {Object.entries(data.device).map(([k, v]) => (
                <div key={k}><dt>{k}</dt><dd>{k.endsWith('_seen') ? fmtDate(v) : String(v ?? '—')}</dd></div>
              ))}
            </dl>
            <h3>Последние события</h3>
            <table>
              <thead><tr><th>Время</th><th>Событие</th><th>Детали</th></tr></thead>
              <tbody>
                {data.events.map((e, i) => (
                  <tr key={i}>
                    <td>{fmtDate(e.created_at)}</td>
                    <td>{e.type}</td>
                    <td>{[e.surah && surahName(e.surah), e.ayah && `аят ${e.ayah}`, e.value].filter(Boolean).join(' · ')}</td>
                  </tr>
                ))}
              </tbody>
            </table>
            <button className="btn danger" onClick={remove}>Удалить пользователя</button>
          </>
        )}
      </div>
    </div>
  );
}

export default function Users() {
  const [q, setQ] = useState('');
  const [query, setQuery] = useState('');
  const [platform, setPlatform] = useState('');
  const [sort, setSort] = useState('last_seen');
  const [offset, setOffset] = useState(0);
  const [selected, setSelected] = useState(null);

  const params = new URLSearchParams({ limit: PAGE, offset, sort, ...(query ? { q: query } : {}), ...(platform ? { platform } : {}) });
  const { data, error, reload } = useApi(`/devices?${params}`);

  return (
    <>
      <header className="page-head">
        <h1>Пользователи {data && <span className="muted">({fmtNum(data.total)})</span>}</h1>
        <button className="btn ghost" onClick={downloadCsv}>Экспорт CSV</button>
      </header>
      <form className="toolbar" onSubmit={(e) => { e.preventDefault(); setOffset(0); setQuery(q); }}>
        <input placeholder="Поиск: ID, страна, модель, версия" value={q} onChange={(e) => setQ(e.target.value)} />
        <select value={platform} onChange={(e) => { setOffset(0); setPlatform(e.target.value); }}>
          <option value="">Все платформы</option>
          <option value="android">Android</option>
          <option value="ios">iOS</option>
        </select>
        <select value={sort} onChange={(e) => setSort(e.target.value)}>
          <option value="last_seen">Последняя активность</option>
          <option value="first_seen">Дата установки</option>
          <option value="sessions">Сессии</option>
        </select>
        <button className="btn">Найти</button>
      </form>
      {error && <div className="error">{error}</div>}
      <div className="card table-wrap">
        <table>
          <thead>
            <tr><th>ID</th><th>Платформа</th><th>Версия</th><th>Язык</th><th>Страна</th><th>Устройство</th><th>Установка</th><th>Активность</th><th>Сессии</th></tr>
          </thead>
          <tbody>
            {(data?.items || []).map((d) => (
              <tr key={d.id} className="clickable" onClick={() => setSelected(d.id)}>
                <td className="mono">{d.id.slice(0, 8)}…</td>
                <td>{d.platform}</td>
                <td>{d.app_version || '—'}</td>
                <td>{d.language || '—'}</td>
                <td>{d.country || '—'}</td>
                <td>{d.device_model || '—'}</td>
                <td>{fmtDate(d.first_seen)}</td>
                <td>{fmtDate(d.last_seen)}</td>
                <td>{fmtNum(d.sessions)}</td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
      {data && data.total > PAGE && (
        <div className="pager">
          <button className="btn ghost" disabled={offset === 0} onClick={() => setOffset(Math.max(0, offset - PAGE))}>← Назад</button>
          <span>{offset + 1}–{Math.min(offset + PAGE, data.total)} из {fmtNum(data.total)}</span>
          <button className="btn ghost" disabled={offset + PAGE >= data.total} onClick={() => setOffset(offset + PAGE)}>Вперёд →</button>
        </div>
      )}
      {selected && (
        <DeviceDetail id={selected} onClose={() => setSelected(null)} onDeleted={() => { setSelected(null); reload(); }} />
      )}
    </>
  );
}
