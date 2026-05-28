# providers.tf
# This block tells Terraform WHICH plugins ("providers") it needs and where to
# get them. A provider is the adapter that knows how to talk to a specific system
# — here, Keycloak's admin REST API. Terraform Core itself knows nothing about
# Keycloak; the provider teaches it.
terraform {
  required_version = ">= 1.5"

  required_providers {
    keycloak = {
      source  = "keycloak/keycloak"
      version = "~> 5.0"
    }
  }
}

# This configures the provider instance: how to authenticate to your running
# Keycloak. It uses the master-realm admin account from docker-compose.
provider "keycloak" {
  client_id = "admin-cli"
  username  = var.kc_admin_user
  password  = var.kc_admin_password
  url       = var.kc_url
}
