# Caddy with the plugins the homelab uses. The hash covers the plugins' Go modules; the lock file
# workflow replaces it when a nixpkgs update changes it (.github/fix-hashes.sh)
{ caddy }:
caddy.withPlugins {
  plugins = [
    "github.com/caddy-dns/cloudflare@v0.2.4"
    "github.com/WeidiDeng/caddy-cloudflare-ip@v0.0.0-20231130002422-f53b62aa13cb"
  ];
  hash = "sha256-49dwYMscxWcPWvkSiYJI93hyywS8Yxz/QnWRSQ6wXFk=";
}
