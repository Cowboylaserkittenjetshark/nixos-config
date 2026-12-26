# Tailnet settings, applied with `nix run .#tailscale` (see ./flake-module.nix)
{ lib, flake, ... }:
let
  hosts = map (host: host.config) (lib.attrValues flake.nixosConfigurations);

  # The tailnet address each blocky instance listens on, matching ../nixosModules/homelab/blocky.nix
  resolvers =
    role:
    lib.concatMap (
      host:
      let
        inherit (host.homelab) backend frontend;
      in
      lib.optional (host.services.blocky.enable && host.homelab.${role}.enable) (
        if role == "backend" then backend.vpnAccess.address else frontend.address
      )
    ) hosts;
in
{
  terraform.required_providers.tailscale.source = "tailscale/tailscale";

  # Credentials come from the environment: TAILSCALE_OAUTH_CLIENT_ID and TAILSCALE_OAUTH_CLIENT_SECRET,
  # or TAILSCALE_API_KEY. The tailnet defaults to the one owning them
  provider.tailscale = { };

  # No state is kept: every run starts empty and imports the tailnet's current settings, which works
  # because both resources are singletons whose import id doesn't matter. Resources that create objects
  # with their own ids (auth keys, oauth clients, webhooks) would need persistent state
  import = [
    {
      to = "tailscale_acl.policy";
      id = "acl";
    }
    {
      to = "tailscale_dns_configuration.dns";
      id = "dns_configuration";
    }
  ];

  resource = {
    tailscale_acl.policy.acl = builtins.readFile ./policy.hujson;

    tailscale_dns_configuration.dns = {
      # The backend's blocky first, then the frontend's as a fallback for when the backend is down
      nameservers = map (address: { inherit address; }) (resolvers "backend" ++ resolvers "frontend");
      # Use them for everything, not only tailnet names
      override_local_dns = true;
      search_paths = lib.unique (
        map (host: host.homelab.domain) (lib.filter (host: host.homelab.frontend.enable) hosts)
      );
      magic_dns = true;
    };
  };
}
