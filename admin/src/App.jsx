import { useEffect, useState } from 'react';
import { NavLink, Navigate, Route, Routes } from 'react-router-dom';
import { getToken, setToken } from './api.js';
import Login from './pages/Login.jsx';
import Dashboard from './pages/Dashboard.jsx';
import Content from './pages/Content.jsx';
import Users from './pages/Users.jsx';
import Announcements from './pages/Announcements.jsx';
import Settings from './pages/Settings.jsx';

const NAV = [
  ['/', 'Обзор'],
  ['/content', 'Контент'],
  ['/users', 'Пользователи'],
  ['/announcements', 'Объявления'],
  ['/settings', 'Настройки'],
];

export default function App() {
  const [authed, setAuthed] = useState(Boolean(getToken()));

  useEffect(() => {
    const onLogout = () => setAuthed(false);
    window.addEventListener('alasr:logout', onLogout);
    return () => window.removeEventListener('alasr:logout', onLogout);
  }, []);

  if (!authed) return <Login onLogin={() => setAuthed(true)} />;

  return (
    <div className="layout">
      <aside className="sidebar">
        <div className="brand">
          <span className="brand-mark">☪</span> AlAsr
        </div>
        <nav>
          {NAV.map(([to, label]) => (
            <NavLink key={to} to={to} end={to === '/'} className={({ isActive }) => (isActive ? 'active' : '')}>
              {label}
            </NavLink>
          ))}
        </nav>
        <button
          className="btn ghost logout"
          onClick={() => {
            setToken(null);
            setAuthed(false);
          }}
        >
          Выйти
        </button>
      </aside>
      <main className="main">
        <Routes>
          <Route path="/" element={<Dashboard />} />
          <Route path="/content" element={<Content />} />
          <Route path="/users" element={<Users />} />
          <Route path="/announcements" element={<Announcements />} />
          <Route path="/settings" element={<Settings />} />
          <Route path="*" element={<Navigate to="/" replace />} />
        </Routes>
      </main>
    </div>
  );
}
