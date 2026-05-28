import React, { useEffect, useState } from 'react';
import { keycloak, initKeycloak } from './keycloak.js';

const API = 'http://localhost:3001';

async function api(path, opts = {}) {
  const r = await fetch(`${API}${path}`, {
    ...opts,
    headers: {
      ...(opts.headers || {}),
      Authorization: `Bearer ${keycloak.token}`,
      'Content-Type': 'application/json',
    },
  });
  if (r.status === 204) return { ok: true, status: 204 };
  const body = await r.json().catch(() => ({}));
  return { ok: r.ok, status: r.status, body };
}

export default function App() {
  const [ready, setReady] = useState(false);
  const [me, setMe] = useState(null);
  const [docs, setDocs] = useState([]);
  const [log, setLog] = useState([]);

  useEffect(() => {
    initKeycloak().then(async (authenticated) => {
      if (!authenticated) return;
      setReady(true);
      const meR = await api('/api/me');
      setMe(meR.body);
      const list = await api('/api/documents');
      if (list.ok) setDocs(list.body);
    });
  }, []);

  const tryAction = async (label, fn) => {
    const r = await fn();
    setLog((l) => [
      { time: new Date().toLocaleTimeString(), label, status: r.status, body: r.body },
      ...l,
    ]);
  };

  if (!ready) return <p style={{ font: '14px system-ui', padding: 24 }}>Loading Keycloak…</p>;

  return (
    <div style={{ font: '14px system-ui', maxWidth: 880, margin: '24px auto', padding: 16 }}>
      <header style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
        <h2 style={{ margin: 0 }}>Docs</h2>
        <div>
          <span style={{ marginRight: 12 }}>
            <strong>{me?.username}</strong>{' '}
            <span style={{ color: '#666' }}>
              ({[...(me?.realmRoles || []), ...(me?.clientRoles || [])].filter(r => !r.startsWith('default-')).join(', ') || 'no roles'})
            </span>
          </span>
          <button onClick={() => keycloak.logout()}>Logout</button>
        </div>
      </header>

      <p style={{ color: '#666' }}>
        Every button below sends a request to the API. The API does <em>not</em> check
        your roles itself — it asks Keycloak whether your token grants the scope on the
        resource. The result you see is Keycloak's verdict, not the BE's.
      </p>

      <h3>Documents</h3>
      {docs.length === 0 && <p>No documents (or you can't list them).</p>}
      <ul>
        {docs.map((d) => (
          <li key={d.id} style={{ marginBottom: 8 }}>
            <strong>{d.title}</strong> <span style={{ color: '#888' }}>(owner: {d.owner})</span>
            <div style={{ marginTop: 4 }}>
              <button onClick={() => tryAction(`READ ${d.id}`, () => api(`/api/documents/${d.id}`))}>Read</button>{' '}
              <button onClick={() => tryAction(`WRITE ${d.id}`, () => api(`/api/documents/${d.id}`, {
                method: 'PUT',
                body: JSON.stringify({ title: d.title + ' *' }),
              }))}>Edit</button>{' '}
              <button onClick={() => tryAction(`DELETE ${d.id}`, () => api(`/api/documents/${d.id}`, { method: 'DELETE' }))}>Delete</button>
            </div>
          </li>
        ))}
      </ul>

      <h3>Activity log</h3>
      <pre style={{ background: '#f4f4f4', padding: 12, maxHeight: 300, overflow: 'auto' }}>
{log.map((e, i) => `[${e.time}] ${e.label} → ${e.status} ${JSON.stringify(e.body)}`).join('\n')}
      </pre>
    </div>
  );
}
