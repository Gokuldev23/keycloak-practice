# clients.tf
# Two clients: the public SPA and the confidential API (the resource server).

# Public SPA client — PKCE, no secret.
resource "keycloak_openid_client" "docs_web" {
  realm_id  = keycloak_realm.docs.id
  client_id = "docs-web"
  name      = "Docs Web (SPA)"
  enabled   = true

  access_type = "PUBLIC" # public = no client secret, browser app

  standard_flow_enabled = true
  direct_access_grants_enabled = true

  valid_redirect_uris = ["http://localhost:5173/*"]
  web_origins         = ["http://localhost:5173"]

  pkce_code_challenge_method = "S256"
}

# Confidential API client — this is the RESOURCE SERVER that holds the authz model.
resource "keycloak_openid_client" "docs_api" {
  realm_id  = keycloak_realm.docs.id
  client_id = "docs-api"
  name      = "Docs API"
  enabled   = true

  access_type = "CONFIDENTIAL" # confidential = has a secret

  service_accounts_enabled = true

  # This single flag is the equivalent of flipping "Authorization: ON" in the UI.
  # It turns this client into a resource server with a policy engine.
  authorization {
    policy_enforcement_mode = "ENFORCING"
  }
}

# Make access tokens valid for the API by adding docs-api to the "aud" claim.
# Without this, jose's audience check in the BE rejects the token.
resource "keycloak_openid_audience_protocol_mapper" "web_aud" {
  realm_id            = keycloak_realm.docs.id
  client_id          = keycloak_openid_client.docs_web.id
  name               = "docs-api-audience"
  included_client_audience = keycloak_openid_client.docs_api.client_id
  add_to_access_token = true
}
