# Tailnet settings, applied with `nix run .#tailscale` (see ./flake-module.nix)
{ lib, flake, ... }:
let
  hosts = map (host: host.config) (lib.attrValues flake.nixosConfigurations);

  # Each host's tailnet address in a homelab role, matching ../nixosModules/homelab/default.nix
  address =
    role: host:
    if role == "backend" then host.homelab.backend.vpnAccess.address else host.homelab.frontend.address;
  withRole = role: lib.filter (host: host.homelab.${role}.enable) hosts;
  addresses = role: map (address role) (withRole role);
  # The ones running blocky, matching ../nixosModules/homelab/blocky.nix
  resolvers =
    role: map (address role) (lib.filter (host: host.services.blocky.enable) (withRole role));
  allResolvers = resolvers "backend" ++ resolvers "frontend";

  policy = {
    # Hosts using services.tailscale.autoLogin register with this tag
    tagOwners."tag:server" = [ "autogroup:admin" ];

    # Anything not granted here is blocked. Your own devices reach everything; tagged servers only
    # reach what they need, so a compromised server (1C faces the internet) can't reach the rest
    # A grant with nothing on one side (no frontend, say) would be rejected, so those are dropped
    grants = lib.filter (grant: grant.src != [ ] && grant.dst != [ ]) [
      {
        src = [ "autogroup:member" ];
        dst = [ "*" ];
        ip = [ "*" ];
      }
      # The frontend proxies to the backend's caddy
      {
        src = addresses "frontend";
        dst = addresses "backend";
        ip = [ "tcp:443" ];
      }
      # Servers use the tailnet resolvers like every other device
      {
        src = [ "tag:server" ];
        dst = allResolvers;
        ip = [
          "tcp:53"
          "udp:53"
        ];
      }
    ];

    # Checked by Tailscale whenever the policy is saved: an apply that breaks these is rejected
    tests = [
      {
        src = "tag:server";
        accept = map (address: "${address}:53") allResolvers;
        deny = map (address: "${address}:22") (addresses "backend" ++ addresses "frontend");
      }
    ];
  };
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
    tailscale_acl.policy.acl = builtins.toJSON policy;

    tailscale_dns_configuration.dns = {
      # The backend's blocky first, then the frontend's as a fallback for when the backend is down
      nameservers = map (address: { inherit address; }) allResolvers;
      # Use them for everything, not only tailnet names
      override_local_dns = true;
      search_paths = lib.unique (
        map (host: host.homelab.domain) (lib.filter (host: host.homelab.frontend.enable) hosts)
      );
      magic_dns = true;
    };
  };
}
