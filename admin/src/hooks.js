import { useCallback, useEffect, useState } from 'react';
import { api } from './api.js';

// Loads an admin API path; re-runs when `path` changes.
export function useApi(path) {
  const [data, setData] = useState(null);
  const [error, setError] = useState(null);
  const [loading, setLoading] = useState(true);

  const reload = useCallback(() => {
    setLoading(true);
    setError(null);
    return api(path)
      .then(setData)
      .catch((e) => setError(e.message))
      .finally(() => setLoading(false));
  }, [path]);

  useEffect(() => { reload(); }, [reload]);
  return { data, error, loading, reload };
}

export const fmtDate = (iso) => (iso ? new Date(iso).toLocaleString('ru-RU') : '—');
export const fmtNum = (n) => (n ?? 0).toLocaleString('ru-RU');
