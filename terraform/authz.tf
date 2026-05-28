# authz.tf
# The whole authorization model — the stuff that took 20 minutes of clicking.
# Read top-to-bottom it reads like a spec: scopes, then resources, then policies,
# then permissions wiring them together.

locals {
  # A "local" is just a named constant to avoid repetition (DRY).
  rs_id    = keycloak_openid_client.docs_api.resource_server_id
  doc_type = "urn:docs:resources:document"
}

# ---------- Scopes (the actions) ----------
resource "keycloak_openid_client_authorization_scope" "read" {
  realm_id           = keycloak_realm.docs.id
  resource_server_id = local.rs_id
  name               = "document:read"
}

resource "keycloak_openid_client_authorization_scope" "write" {
  realm_id           = keycloak_realm.docs.id
  resource_server_id = local.rs_id
  name               = "document:write"
}

resource "keycloak_openid_client_authorization_scope" "delete" {
  realm_id           = keycloak_realm.docs.id
  resource_server_id = local.rs_id
  name               = "document:delete"
}

# ---------- Resources (the protected things) ----------
# The collection resource the BE checks for the list endpoint ("Document").
resource "keycloak_openid_client_authorization_resource" "document" {
  realm_id           = keycloak_realm.docs.id
  resource_server_id = local.rs_id
  name               = "Document"
  type               = local.doc_type
  uris               = ["/api/documents/*"]
  scopes = [
    keycloak_openid_client_authorization_scope.read.name,
    keycloak_openid_client_authorization_scope.write.name,
    keycloak_openid_client_authorization_scope.delete.name,
  ]
}

# Per-document resources. `for_each` loops over a set — one resource block
# generates three Keycloak resources (doc-1, doc-2, doc-3). `each.value` is the
# current item. This is the DRY way; without it you'd copy-paste three blocks.
resource "keycloak_openid_client_authorization_resource" "docs" {
  for_each           = toset(["doc-1", "doc-2", "doc-3"])
  realm_id           = keycloak_realm.docs.id
  resource_server_id = local.rs_id
  name               = each.value
  type               = local.doc_type
  uris               = ["/api/documents/${each.value}"]
  scopes = [
    keycloak_openid_client_authorization_scope.read.name,
    keycloak_openid_client_authorization_scope.write.name,
    keycloak_openid_client_authorization_scope.delete.name,
  ]
}

# ---------- Policies (the reusable rules) ----------
resource "keycloak_openid_client_role_policy" "is_viewer" {
  realm_id           = keycloak_realm.docs.id
  resource_server_id = local.rs_id
  name               = "Is Viewer"
  type               = "role"
  logic              = "POSITIVE"
  decision_strategy  = "UNANIMOUS"
  role {
    id       = keycloak_role.viewer.id
    required = true
  }
}

resource "keycloak_openid_client_role_policy" "is_editor" {
  realm_id           = keycloak_realm.docs.id
  resource_server_id = local.rs_id
  name               = "Is Editor"
  type               = "role"
  logic              = "POSITIVE"
  decision_strategy  = "UNANIMOUS"
  role {
    id       = keycloak_role.editor.id
    required = true
  }
}

resource "keycloak_openid_client_role_policy" "is_admin" {
  realm_id           = keycloak_realm.docs.id
  resource_server_id = local.rs_id
  name               = "Is Admin"
  type               = "role"
  logic              = "POSITIVE"
  decision_strategy  = "UNANIMOUS"
  role {
    id       = keycloak_role.admin.id
    required = true
  }
}

# Aggregate = combine other policies. AFFIRMATIVE means "any one is enough".
resource "keycloak_openid_client_aggregate_policy" "anyone_with_role" {
  realm_id           = keycloak_realm.docs.id
  resource_server_id = local.rs_id
  name               = "Anyone with a role"
  decision_strategy  = "AFFIRMATIVE"
  logic              = "POSITIVE"
  policies = [
    keycloak_openid_client_role_policy.is_viewer.id,
    keycloak_openid_client_role_policy.is_editor.id,
    keycloak_openid_client_role_policy.is_admin.id,
  ]
}

resource "keycloak_openid_client_aggregate_policy" "editor_or_admin" {
  realm_id           = keycloak_realm.docs.id
  resource_server_id = local.rs_id
  name               = "Editor or Admin"
  decision_strategy  = "AFFIRMATIVE"
  logic              = "POSITIVE"
  policies = [
    keycloak_openid_client_role_policy.is_editor.id,
    keycloak_openid_client_role_policy.is_admin.id,
  ]
}

# ---------- Permissions (scope + policy, applied to a resource TYPE) ----------
# `resource_type` makes each permission apply to EVERY resource of that type
# (Document, doc-1, doc-2, doc-3) — so you don't wire each doc individually.
resource "keycloak_openid_client_authorization_permission" "read_docs" {
  realm_id           = keycloak_realm.docs.id
  resource_server_id = local.rs_id
  name               = "Read Documents"
  type               = "scope"
  resource_type      = local.doc_type
  scopes             = [keycloak_openid_client_authorization_scope.read.id]
  policies           = [keycloak_openid_client_aggregate_policy.anyone_with_role.id]
  decision_strategy  = "AFFIRMATIVE"
}

resource "keycloak_openid_client_authorization_permission" "edit_docs" {
  realm_id           = keycloak_realm.docs.id
  resource_server_id = local.rs_id
  name               = "Edit Documents"
  type               = "scope"
  resource_type      = local.doc_type
  scopes             = [keycloak_openid_client_authorization_scope.write.id]
  policies           = [keycloak_openid_client_aggregate_policy.editor_or_admin.id]
  decision_strategy  = "AFFIRMATIVE"
}

resource "keycloak_openid_client_authorization_permission" "delete_docs" {
  realm_id           = keycloak_realm.docs.id
  resource_server_id = local.rs_id
  name               = "Delete Documents"
  type               = "scope"
  resource_type      = local.doc_type
  scopes             = [keycloak_openid_client_authorization_scope.delete.id]
  policies           = [keycloak_openid_client_role_policy.is_admin.id]
  decision_strategy  = "AFFIRMATIVE"
}
