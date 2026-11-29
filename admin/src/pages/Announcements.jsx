import { useState } from 'react';
import { api } from '../api.js';
import { useApi, fmtDate } from '../hooks.js';

const EMPTY = { title_az: '', title_ru: '', body_az: '', body_ru: '', active: true, starts_at: '', ends_at: '' };

const toLocalInput = (iso) => (iso ? new Date(new Date(iso).getTime() - new Date().getTimezoneOffset() * 60000).toISOString().slice(0, 16) : '');

function Editor({ initial, onSaved, onCancel }) {
  const [f, setF] = useState(initial);
  const [error, setError] = useState('');
  const set = (k) => (e) => setF({ ...f, [k]: e.target.type === 'checkbox' ? e.target.checked : e.target.value });

  const save = async (e) => {
    e.preventDefault();
    setError('');
    const body = {
      ...f,
      starts_at: f.starts_at ? new Date(f.starts_at).toISOString() : null,
      ends_at: f.ends_at ? new Date(f.ends_at).toISOString() : null,
    };
    try {
      if (f.id) await api(`/announcements/${f.id}`, { method: 'PUT', body });
      else await api('/announcements', { method: 'POST', body });
      onSaved();
    } catch (err) {
      setError(err.message);
    }
  };

  return (
    <form className="card form" onSubmit={save}>
      <h3>{f.id ? 'Редактировать объявление' : 'Новое объявление'}</h3>
      <div className="grid2">
        <label>Заголовок (AZ)<input value={f.title_az} onChange={set('title_az')} /></label>
        <label>Заголовок (RU)<input value={f.title_ru} onChange={set('title_ru')} /></label>
        <label>Текст (AZ)<textarea rows={4} value={f.body_az} onChange={set('body_az')} /></label>
        <label>Текст (RU)<textarea rows={4} value={f.body_ru} onChange={set('body_ru')} /></label>
        <label>Показывать с<input type="datetime-local" value={f.starts_at} onChange={set('starts_at')} /></label>
        <label>Показывать до<input type="datetime-local" value={f.ends_at} onChange={set('ends_at')} /></label>
      </div>
      <label className="check"><input type="checkbox" checked={f.active} onChange={set('active')} /> Активно</label>
      {error && <div className="error">{error}</div>}
      <div className="row">
        <button className="btn">Сохранить</button>
        <button type="button" className="btn ghost" onClick={onCancel}>Отмена</button>
      </div>
    </form>
  );
}

export default function Announcements() {
  const { data, error, reload } = useApi('/announcements');
  const [editing, setEditing] = useState(null);

  const remove = async (id) => {
    if (!window.confirm('Удалить объявление?')) return;
    await api(`/announcements/${id}`, { method: 'DELETE' });
    reload();
  };

  return (
    <>
      <header className="page-head">
        <h1>Объявления</h1>
        {!editing && <button className="btn" onClick={() => setEditing(EMPTY)}>+ Новое</button>}
      </header>
      <p className="muted">Объявления показываются в приложении на главном экране, на языке пользователя.</p>
      {editing && <Editor initial={editing} onCancel={() => setEditing(null)} onSaved={() => { setEditing(null); reload(); }} />}
      {error && <div className="error">{error}</div>}
      {(data?.items || []).map((a) => (
        <div key={a.id} className="card ann">
          <div className="ann-head">
            <strong>{a.title_ru || a.title_az}</strong>
            <span className={`badge ${a.active ? 'ok' : ''}`}>{a.active ? 'активно' : 'выключено'}</span>
          </div>
          <p>{a.body_ru || a.body_az}</p>
          <div className="muted small">
            Создано {fmtDate(a.created_at)}
            {a.starts_at && ` · с ${fmtDate(a.starts_at)}`}
            {a.ends_at && ` · до ${fmtDate(a.ends_at)}`}
          </div>
          <div className="row">
            <button className="btn ghost" onClick={() => setEditing({ ...a, active: Boolean(a.active), starts_at: toLocalInput(a.starts_at), ends_at: toLocalInput(a.ends_at) })}>Изменить</button>
            <button className="btn ghost danger-text" onClick={() => remove(a.id)}>Удалить</button>
          </div>
        </div>
      ))}
      {data && data.items.length === 0 && !editing && <p className="muted">Объявлений пока нет.</p>}
    </>
  );
}
