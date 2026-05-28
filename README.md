# Keycloak Authorization Services — hands-on

A small Docs app to teach **fine-grained authorization** evaluated by Keycloak (not your backend).

## The big idea

In the basic setup you've already done, you probably wrote BE code like:

```js
if (!user.roles.includes('editor')) return res.status(403).send();
```

That's **role check inside the app**. It scales badly:
- "Only the owner can edit" → role check can't express it.
- "Editors *and* the document's collaborators" → now you're hand-coding policies.
- "Free plan can read 10 docs/day" → impossible without more infra.

**Authorization Services** flips it: you declare *resources*, *scopes*, and *policies* in Keycloak. Your BE just asks Keycloak "**can this token do `document:write` on `doc-2`?**" and trusts the answer.

Vocabulary:

| Term | Meaning |
|---|---|
| **Resource** | A protected thing (a document, an API endpoint, a feature). Has a *type* and optionally an *owner*. |
| **Scope** | An action on a resource (`document:read`, `document:write`). |
| **Policy** | A reusable rule: "user has role editor", "is the owner", "between 9–5", JS code. |
| **Permission** | Glues `(resource or scope) + policies` together. "To write a Document, you must satisfy the Editor policy." |
| **RPT / decision** | What the BE asks Keycloak for — a permission decision on a specific request. |

## What you'll build

- **Keycloak realm** `docs-app` with two clients:
  - `docs-web` — public SPA client (PKCE).
  - `docs-api` — confidential client with **Authorization** enabled. This holds the policy engine config.
- **Three users**: `alice` (editor), `bob` (viewer), `carol` (admin).
- **Express BE** that, on every request, asks Keycloak for a permission decision.
- **React FE** that logs in, lists documents, and lets you click Read/Edit/Delete to see what Keycloak allows.

You'll see things like:
- Bob (viewer) can read but not edit → 403 from Keycloak's verdict.
- Alice can edit any document because she's an editor.
- Carol (admin) can delete; the others can't.
- A single Keycloak config change instantly changes BE behaviour without redeploying the BE.

---

## Two ways to set up the realm

- **Option A — Terraform (recommended).** Everything below (realm, roles, users, clients, the whole authz model) is declared in [terraform/](terraform/). One command builds it. Skip to *"Option A: Terraform"*.
- **Option B — Manual admin console.** The click-by-click walkthrough, good for *understanding* what each object is. That's "Step 1" onward.

---

## Option A: Terraform (the real-world way)

Prereqs: Docker + the `terraform` CLI (`terraform version`).

```bash
docker compose up -d                       # start Keycloak
cd terraform
terraform init                             # download the keycloak provider
terraform plan                             # dry-run: see the 28 objects it will create
terraform apply                            # build them
terraform output -raw docs_api_secret      # copy into backend/.env (KC_CLIENT_SECRET)
```

That's the whole realm. To change anything — add a role, tighten a policy — edit the `.tf` file and `terraform apply` again; it only changes the diff. `terraform destroy` removes everything.

Files (read them top-to-bottom, they're commented as a lesson):

| File | What it declares |
|---|---|
| [providers.tf](terraform/providers.tf) | The keycloak provider + how to auth to Keycloak |
| [variables.tf](terraform/variables.tf) | Inputs (URL, admin creds) with defaults |
| [realm.tf](terraform/realm.tf) | The `docs-app` realm + the 3 roles |
| [users.tf](terraform/users.tf) | alice/bob/carol + role assignments |
| [clients.tf](terraform/clients.tf) | `docs-web` (SPA, PKCE) + `docs-api` (resource server) + audience mapper |
| [authz.tf](terraform/authz.tf) | **The ABAC model**: scopes, resources, policies, permissions |
| [outputs.tf](terraform/outputs.tf) | Prints the generated client secret |

> **Sanity check it without the FE.** This proves the policy engine works end-to-end:
> ```bash
> ISSUER=http://localhost:8080/realms/docs-app
> TOK=$(curl -s -X POST $ISSUER/protocol/openid-connect/token \
>   -d client_id=docs-web -d grant_type=password -d username=bob -d password=password \
>   | grep -o '"access_token":"[^"]*"' | cut -d'"' -f4)
> curl -s -o /dev/null -w '%{http_code}\n' -X POST $ISSUER/protocol/openid-connect/token \
>   -H "Authorization: Bearer $TOK" \
>   -d grant_type=urn:ietf:params:oauth:grant-type:uma-ticket \
>   -d audience=docs-api -d permission="Document#document:write" -d response_mode=decision
> # bob is a viewer → 403.  Try alice (editor) → 200.
> ```

Once the realm exists, jump to **Step 8 — Wire up the backend**.

---

## Option B: Manual admin console walkthrough

## Step 1 — Start Keycloak

```bash
docker compose up -d
```

Open http://localhost:8080 → **Administration Console** → admin/admin.

## Step 2 — Create the realm

Top-left realm dropdown → **Create realm** → name: `docs-app` → Create.

## Step 3 — Create realm roles

Left nav → **Realm roles** → Create role, three times:
- `viewer`
- `editor`
- `admin`

## Step 4 — Create users

Left nav → **Users** → Add user. Create:
| Username | Email | Roles to assign (Role mapping tab) |
|---|---|---|
| alice | alice@test.dev | editor |
| bob   | bob@test.dev   | viewer |
| carol | carol@test.dev | admin  |

For each, **Credentials** tab → Set password (turn off Temporary). Use `password`.

## Step 5 — Create the SPA client (`docs-web`)

**Clients** → Create client:
- Client type: **OpenID Connect**
- Client ID: `docs-web`
- Next → **Client authentication: OFF** (public client, PKCE).
- Authentication flow: Standard flow ✓, Direct access grants ✓.
- Next → Settings:
  - Valid redirect URIs: `http://localhost:5173/*`
  - Web origins: `http://localhost:5173`
  - Save.

## Step 6 — Create the API client (`docs-api`) — the important one

**Clients** → Create client:
- Client ID: `docs-api`
- Next → **Client authentication: ON** (confidential).
- **Authorization: ON** ← *this is what gives you the policy engine.*
- Authentication flow: Service accounts roles ✓ (others optional).
- Save.

Now go to the **Credentials** tab → copy the secret → paste into `backend/.env` later.

### 6a. Add an audience mapper (so tokens are valid for this API)

`docs-api` client → **Client scopes** → click `docs-api-dedicated` → **Add mapper → By configuration → Audience**:
- Name: `aud-docs-api`
- Included Client Audience: `docs-api`
- Add to access token: ON → Save.

Now repeat for the `docs-web` client — but instead add a mapper that *includes the `docs-api` audience* in tokens issued by `docs-web`. Do it in `docs-web` → Client scopes → `docs-web-dedicated` → Add mapper → Audience → Included Client Audience: `docs-api`. (This makes the access token a valid token for the API.)

## Step 7 — Define the Authorization model

Go to `docs-api` → **Authorization** tab. This is the heart of the lesson.

### 7a. Scopes
Sub-tab **Scopes** → Create:
- `document:read`
- `document:write`
- `document:delete`

### 7b. Resources
Sub-tab **Resources** → Create:

1. **Resource: `Document`** (type, matches *anything* of that type)
   - Name: `Document`
   - Type: `urn:docs:resources:document`
   - URIs: `/api/documents/*`
   - Scopes: add all three above.

2. **Resource: `doc-1`**
   - Name: `doc-1`
   - Type: `urn:docs:resources:document`
   - URIs: `/api/documents/doc-1`
   - Scopes: all three.
   - Leave **Owner** as `docs-api` (see note below).

3. **Resource: `doc-2`** — same shape. Scopes: all three.

4. **Resource: `doc-3`** — same shape. Scopes: all three.

> **About the Owner field**: it's locked to the client (`docs-api`) in the admin UI and that's correct. `owner` here is a **UMA 2.0** concept — it's for end-users *owning* resources and *sharing* them with other users (Google-Docs-style). It is **not** "which app user owns this row in my DB". To set a user as owner you'd have to call the Protection API or Admin REST API. We don't need it for role-based policies, so leave it alone. We'll cover per-instance ABAC further down.

### 7c. Policies
Sub-tab **Policies** → Create policy (multiple types — try them all).

1. **Role policy: "Is Viewer"** → type *Role* → Realm roles: `viewer`, Required: ON.
2. **Role policy: "Is Editor"** → Realm roles: `editor`, Required: ON.
3. **Role policy: "Is Admin"** → Realm roles: `admin`, Required: ON.
4. **Aggregated policy: "Editor or Admin"** → type *Aggregated* → policies: `Is Editor`, `Is Admin` → Decision strategy: **Affirmative** (any passes).
5. **Aggregated: "Anyone with a role"** → policies: all three role policies → Affirmative.

> ABAC bonus: a **User policy** pins a permission to a specific user; a **Group policy** to a group; **Time policy** for business hours; **JS policy** for arbitrary code (must be deployed as a JAR in Keycloak 26).

### 7d. Permissions — where it all comes together
Sub-tab **Permissions** → Create permission, type **Scope-based**:

1. **Read Documents**
   - Resource Type: `urn:docs:resources:document` (applies to *every* document)
   - Scopes: `document:read`
   - Policies: `Anyone with a role`
   - Decision strategy: Affirmative.

2. **Edit Documents**
   - Resource Type: `urn:docs:resources:document`
   - Scopes: `document:write`
   - Policies: `Editor or Admin`.

3. **Delete Documents**
   - Resource Type: `urn:docs:resources:document`
   - Scopes: `document:delete`
   - Policies: `Is Admin`.

Save. Done — the engine is live.

## Step 8 — Wire up the backend

```bash
cd backend
cp .env.example .env
# edit .env: paste the docs-api client secret from Step 6
npm install
npm run dev
```

Read [server.js](backend/server.js). The interesting bit:

```js
// Backend asks Keycloak — no role logic here.
async function checkPermission(accessToken, resource, scope) {
  const body = new URLSearchParams({
    grant_type: 'urn:ietf:params:oauth:grant-type:uma-ticket',
    audience: 'docs-api',
    permission: `${resource}#${scope}`,
    response_mode: 'decision',
  });
  // POST to /token, response is { result: true|false }
}
```

That's it. Add a role in Keycloak → the BE automatically respects it. Add a "deny on weekends" time policy → same.

## Step 9 — Wire up the frontend

```bash
cd frontend
npm install
npm run dev
```

Open http://localhost:5173. You'll be redirected to Keycloak's login.

### Try this experiment

1. Log in as **bob** (viewer).
2. Click **Read** on any doc → 200 ✅.
3. Click **Edit** → **403**. Look at the activity log: the BE asked Keycloak, Keycloak said no.
4. Logout, log in as **alice** (editor). Edit works, Delete fails.
5. Logout, log in as **carol** (admin). Everything works.

### The really fun experiment

Without touching any code:
1. In Keycloak, go to `docs-api` → Authorization → Policies → create a **Time policy** "Business Hours" (start: 09:00, end: 17:00).
2. Go to Permissions → **Edit Documents** → policies: add `Business Hours`, Decision strategy: **Unanimous**.
3. Save. Alice can no longer edit outside 9–5. No redeploy. **That** is what authz services give you.

## What to learn next

- **Resource owner policies**: per-instance ABAC. Create a policy "User is Owner" using a JS policy or rely on the resource's `owner` attribute via a custom JS policy — Keycloak automatically considers the owner unique permission "owner can do anything" when you tick **"User-Managed Access"** on the resource.
- **Entitlements API** (`response_mode=permissions`) — get *all* the user's permissions in one call, useful for hiding/showing FE buttons.
- **`enforcement_mode=PERMISSIVE` vs `ENFORCING`** — controls behaviour for resources with no permissions defined.
- **Policy enforcer libraries** (Java/Spring, Quarkus) — middleware that does the call for you and caches decisions.
- **Step-up auth (ACR)** — require MFA before `document:delete` succeeds, even for admins. This is the natural follow-up topic.

## Project layout

```
keycloak-practice/
├── docker-compose.yml          # Keycloak 26
├── backend/
│   ├── server.js               # Express + jose JWT verify + UMA permission check
│   ├── .env.example
│   └── package.json
└── frontend/
    ├── index.html
    ├── vite.config.js
    └── src/
        ├── main.jsx
        ├── keycloak.js         # keycloak-js + PKCE
        └── App.jsx             # UI + activity log
```
