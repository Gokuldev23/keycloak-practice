import Keycloak from 'keycloak-js';

export const keycloak = new Keycloak({
  url: 'http://localhost:8080',
  realm: 'docs-app',
  clientId: 'docs-web',
});

// PKCE is mandatory for SPAs. Without it, the auth code can be intercepted.
export const initKeycloak = () =>
  keycloak.init({
    onLoad: 'login-required',
    pkceMethod: 'S256',
    checkLoginIframe: false,
  });
