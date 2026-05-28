# realm.tf
# Each "resource" block = one thing that should exist in Keycloak.
# Syntax:  resource "<TYPE>" "<LOCAL_NAME>" { ...settings... }
#   <TYPE>       = what kind of object (provider decides the valid types)
#   <LOCAL_NAME> = your nickname for referring to it elsewhere in the .tf files
#                  (it is NOT the name shown in Keycloak — that's the `realm`/`name` arg)

resource "keycloak_realm" "docs" {
  realm   = "docs-app"
  enabled = true

  # nice-to-haves for a dev realm
  registration_allowed = true
  login_with_email_allowed = true
}

# Realm roles. Note `realm_id = keycloak_realm.docs.id` — this is a REFERENCE.
# It both wires the role to the realm AND tells Terraform "create the realm first".
# Terraform builds a dependency graph from these references automatically.
resource "keycloak_role" "viewer" {
  realm_id = keycloak_realm.docs.id
  name     = "viewer"
}

resource "keycloak_role" "editor" {
  realm_id = keycloak_realm.docs.id
  name     = "editor"
}

resource "keycloak_role" "admin" {
  realm_id = keycloak_realm.docs.id
  name     = "admin"
}
