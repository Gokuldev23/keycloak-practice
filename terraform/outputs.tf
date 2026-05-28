# outputs.tf
# Outputs print useful values after `apply`. Terraform generated the docs-api
# client secret — surface it so you can drop it into backend/.env.
# `terraform output -raw docs_api_secret` prints just the value.
output "docs_api_secret" {
  value     = keycloak_openid_client.docs_api.client_secret
  sensitive = true
}

output "next_steps" {
  value = "Realm 'docs-app' is live. Run: terraform output -raw docs_api_secret  → paste into backend/.env"
}
