import 'dotenv/config';
import express from 'express';
import cors from 'cors';
import { createRemoteJWKSet, jwtVerify } from 'jose';

const {
  PORT = 3001,
  KC_ISSUER,
  KC_AUDIENCE,
  KC_CLIENT_ID,
  KC_CLIENT_SECRET,
} = process.env;

const JWKS = createRemoteJWKSet(new URL(`${KC_ISSUER}/protocol/openid-connect/certs`));

const documents = [
  { id: 'doc-1', title: 'Public roadmap',    owner: 'alice', body: 'Q3 plans...' },
  { id: 'doc-2', title: 'Salary review',     owner: 'carol', body: 'confidential' },
  { id: 'doc-3', title: 'Onboarding guide',  owner: 'alice', body: 'welcome!'  },
];

async function authenticate(req, res, next) {
  const header = req.headers.authorization || '';
  const token = header.startsWith('Bearer ') ? header.slice(7) : null;
  if (!token) return res.status(401).json({ error: 'missing bearer token' });

  try {
    const { payload } = await jwtVerify(token, JWKS, {
      issuer: KC_ISSUER,
      audience: KC_AUDIENCE,
    });
    req.user = payload;
    req.accessToken = token;
    next();
  } catch (e) {
    res.status(401).json({ error: 'invalid token', detail: e.message });
  }
}

// Ask Keycloak: does the bearer token allow `scope` on `resource`?
// This is the UMA 2.0 permission-check grant. Keycloak evaluates all policies
// (roles, groups, owner, JS, time, regex, aggregate) and replies yes/no with
// the granted scopes. The BE never duplicates that logic.
async function checkPermission(accessToken, resource, scope) {
  const body = new URLSearchParams({
    grant_type: 'urn:ietf:params:oauth:grant-type:uma-ticket',
    audience: KC_CLIENT_ID,
    permission: `${resource}#${scope}`,
    response_mode: 'decision',
  });

  const r = await fetch(`${KC_ISSUER}/protocol/openid-connect/token`, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/x-www-form-urlencoded',
      Authorization: `Bearer ${accessToken}`,
    },
    body,
  });

  if (r.status === 200) {
    const j = await r.json();
    return j.result === true;
  }
  if (r.status === 403) return false;
  throw new Error(`Keycloak authz check failed: ${r.status} ${await r.text()}`);
}

function requirePermission(resourceFn, scope) {
  return async (req, res, next) => {
    const resource = typeof resourceFn === 'function' ? resourceFn(req) : resourceFn;
    try {
      const allowed = await checkPermission(req.accessToken, resource, scope);
      if (!allowed) return res.status(403).json({ error: 'forbidden', resource, scope });
      next();
    } catch (e) {
      res.status(500).json({ error: 'authz check failed', detail: e.message });
    }
  };
}

const app = express();
app.use(cors());
app.use(express.json());

app.get('/api/me', authenticate, (req, res) => {
  res.json({
    sub: req.user.sub,
    username: req.user.preferred_username,
    realmRoles: req.user.realm_access?.roles || [],
    clientRoles: req.user.resource_access?.[KC_CLIENT_ID]?.roles || [],
  });
});

app.get(
  '/api/documents',
  authenticate,
  requirePermission('Document', 'document:read'),
  (req, res) => res.json(documents.map(({ body, ...rest }) => rest)),
);

app.get(
  '/api/documents/:id',
  authenticate,
  requirePermission((req) => req.params.id, 'document:read'),
  (req, res) => {
    const doc = documents.find((d) => d.id === req.params.id);
    if (!doc) return res.status(404).json({ error: 'not found' });
    res.json(doc);
  },
);

app.put(
  '/api/documents/:id',
  authenticate,
  requirePermission((req) => req.params.id, 'document:write'),
  (req, res) => {
    const doc = documents.find((d) => d.id === req.params.id);
    if (!doc) return res.status(404).json({ error: 'not found' });
    Object.assign(doc, { title: req.body.title ?? doc.title, body: req.body.body ?? doc.body });
    res.json(doc);
  },
);

app.delete(
  '/api/documents/:id',
  authenticate,
  requirePermission((req) => req.params.id, 'document:delete'),
  (req, res) => {
    const idx = documents.findIndex((d) => d.id === req.params.id);
    if (idx < 0) return res.status(404).json({ error: 'not found' });
    documents.splice(idx, 1);
    res.status(204).end();
  },
);

app.listen(PORT, () => console.log(`API on http://localhost:${PORT}`));
