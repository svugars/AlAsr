import { useState } from 'react';
import {
  Area, AreaChart, Bar, BarChart, CartesianGrid, Legend, ResponsiveContainer, Tooltip, XAxis, YAxis,
} from 'recharts';
import { useApi, fmtNum } from '../hooks.js';

const C = { installs: 'var(--c1)', active: 'var(--c2)', sessions: 'var(--c3)', ayahPlays: 'var(--c4)' };

function Kpi({ label, value, hint }) {
  return (
    <div className="card kpi">
      <div className="kpi-label">{label}</div>
      <div className="kpi-value">{fmtNum(value)}</div>
      {hint && <div className="muted small">{hint}</div>}
    </div>
  );
}

function Breakdown({ title, rows }) {
  const total = rows.reduce((s, r) => s + r.n, 0) || 1;
  return (
    <div className="card">
      <h3>{title}</h3>
      {rows.length === 0 && <p className="muted">Нет данных</p>}
      {rows.map((r) => (
        <div key={r.key} className="bar-row">
          <span className="bar-key">{r.key}</span>
          <span className="bar-track"><span className="bar-fill" style={{ width: `${(r.n / total) * 100}%` }} /></span>
          <span className="bar-n">{fmtNum(r.n)}</span>
        </div>
      ))}
    </div>
  );
}

export default function Dashboard() {
  const [days, setDays] = useState(30);
  const ov = useApi('/stats/overview');
  const ts = useApi(`/stats/timeseries?days=${days}`);
  const br = useApi('/stats/breakdowns');
  const rt = useApi('/stats/retention');

  if (ov.error) return <div className="error">{ov.error}</div>;
  const o = ov.data || {};

  return (
    <>
      <header className="page-head">
        <h1>Обзор</h1>
        <div className="seg">
          {[7, 30, 90].map((d) => (
            <button key={d} className={d === days ? 'on' : ''} onClick={() => setDays(d)}>{d} дн.</button>
          ))}
        </div>
      </header>

      <section className="kpis">
        <Kpi label="Всего установок" value={o.totalDevices} hint={`+${fmtNum(o.new7d)} за 7 дней`} />
        <Kpi label="Новые сегодня" value={o.newToday} />
        <Kpi label="DAU (24 ч)" value={o.dau} />
        <Kpi label="WAU (7 дн.)" value={o.wau} />
        <Kpi label="MAU (30 дн.)" value={o.mau} />
        <Kpi label="Сессии сегодня" value={o.sessionsToday} hint={`всего ${fmtNum(o.totalSessions)}`} />
        <Kpi label="Прослушано аятов сегодня" value={o.ayahPlaysToday} />
      </section>

      <section className="card">
        <h3>Активность по дням</h3>
        <div className="chart">
          <ResponsiveContainer width="100%" height={280}>
            <AreaChart data={ts.data || []} margin={{ top: 8, right: 16, left: 0, bottom: 0 }}>
              <CartesianGrid strokeDasharray="3 3" stroke="var(--grid)" />
              <XAxis dataKey="day" tick={{ fontSize: 11, fill: 'var(--muted)' }} tickFormatter={(d) => d.slice(5)} />
              <YAxis allowDecimals={false} tick={{ fontSize: 11, fill: 'var(--muted)' }} />
              <Tooltip contentStyle={{ background: 'var(--card)', border: '1px solid var(--border)' }} />
              <Legend />
              <Area type="monotone" dataKey="active" name="Активные" stroke={C.active} fill={C.active} fillOpacity={0.15} />
              <Area type="monotone" dataKey="sessions" name="Сессии" stroke={C.sessions} fill={C.sessions} fillOpacity={0.1} />
              <Area type="monotone" dataKey="installs" name="Установки" stroke={C.installs} fill={C.installs} fillOpacity={0.15} />
            </AreaChart>
          </ResponsiveContainer>
        </div>
      </section>

      <section className="card">
        <h3>Прослушивания аятов</h3>
        <div className="chart">
          <ResponsiveContainer width="100%" height={200}>
            <BarChart data={ts.data || []} margin={{ top: 8, right: 16, left: 0, bottom: 0 }}>
              <CartesianGrid strokeDasharray="3 3" stroke="var(--grid)" vertical={false} />
              <XAxis dataKey="day" tick={{ fontSize: 11, fill: 'var(--muted)' }} tickFormatter={(d) => d.slice(5)} />
              <YAxis allowDecimals={false} tick={{ fontSize: 11, fill: 'var(--muted)' }} />
              <Tooltip contentStyle={{ background: 'var(--card)', border: '1px solid var(--border)' }} />
              <Bar dataKey="ayahPlays" name="Прослушивания" fill={C.ayahPlays} radius={[3, 3, 0, 0]} />
            </BarChart>
          </ResponsiveContainer>
        </div>
      </section>

      <section className="grid2">
        <Breakdown title="Платформа" rows={br.data?.platform || []} />
        <Breakdown title="Язык" rows={br.data?.language || []} />
        <Breakdown title="Страна" rows={br.data?.country || []} />
        <Breakdown title="Версия приложения" rows={br.data?.appVersion || []} />
      </section>

      <section className="card">
        <h3>Удержание (Retention)</h3>
        <div className="kpis">
          {(rt.data || []).map((r) => (
            <div key={r.day} className="kpi">
              <div className="kpi-label">День {r.day}</div>
              <div className="kpi-value">{Math.round(r.rate * 100)}%</div>
              <div className="muted small">{r.retained} из {r.cohort}</div>
            </div>
          ))}
        </div>
      </section>
    </>
  );
}
