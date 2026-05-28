# users.tf
# Three users + their role assignments.

resource "keycloak_user" "alice" {
  realm_id   = keycloak_realm.docs.id
  username   = "alice"
  enabled    = true
  email      = "alice@test.dev"
  first_name = "Alice"
  last_name  = "Anders"

  initial_password {
    value     = var.user_password
    temporary = false
  }
}

resource "keycloak_user" "bob" {
  realm_id   = keycloak_realm.docs.id
  username   = "bob"
  enabled    = true
  email      = "bob@test.dev"
  first_name = "Bob"
  last_name  = "Brown"

  initial_password {
    value     = var.user_password
    temporary = false
  }
}

resource "keycloak_user" "carol" {
  realm_id   = keycloak_realm.docs.id
  username   = "carol"
  enabled    = true
  email      = "carol@test.dev"
  first_name = "Carol"
  last_name  = "Clark"

  initial_password {
    value     = var.user_password
    temporary = false
  }
}

# Assign roles. This resource type maps one user -> a set of roles.
resource "keycloak_user_roles" "alice_roles" {
  realm_id = keycloak_realm.docs.id
  user_id  = keycloak_user.alice.id
  role_ids = [keycloak_role.editor.id]
}

resource "keycloak_user_roles" "bob_roles" {
  realm_id = keycloak_realm.docs.id
  user_id  = keycloak_user.bob.id
  role_ids = [keycloak_role.viewer.id]
}

resource "keycloak_user_roles" "carol_roles" {
  realm_id = keycloak_realm.docs.id
  user_id  = keycloak_user.carol.id
  role_ids = [keycloak_role.admin.id]
}
