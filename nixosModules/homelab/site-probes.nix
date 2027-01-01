# Requests every public site from the frontend every 5 minutes and reports the result to
# Healthchecks.io (see ../services/healthchecks.nix). The request goes to the site's real address, so it
# covers the whole path: Cloudflare, this host's public IP, the tailnet and the backend. If this host is
# down, the pings stop, and Healthchecks alerts on that too
{
  lib,
  pkgs,
  config,
  inputs,
  ...
}:
let
  inherit (config.homelab) frontend domain;

  backendHosts = lib.filter (host: host.homelab.backend.enable) (
    map (host: host.config) (lib.attrValues inputs.self.nixosConfigurations)
  );
  # localOnly sites refuse outside visitors on purpose, so they're skipped
  publicSites = host: lib.attrNames (lib.filterAttrs (_: site: !site.localOnly) host.homelab.sites);
  sites = lib.concatMap publicSites backendHosts;

  probe = pkgs.writeShellApplication {
    name = "site-probe";
    runtimeInputs = [ pkgs.curl ];
    text = ''
      url=$1
      # Anything below 500 means a server answered, even a 404. A connection error (000) or a 5xx,
      # including Cloudflare's 52x "origin unreachable" errors, counts as down. Three tries, so one slow
      # response doesn't alert
      for attempt in 1 2 3; do
        result=$(curl --silent --output /dev/null --max-time 30 \
          --write-out '%{http_code} in %{time_total}s' "$url" || true)
        echo "attempt $attempt: $url returned $result"
        status=''${result%% *}
        if [ "$status" != 000 ] && [ "$status" -lt 500 ]; then
          exit 0
        fi
        if [ "$attempt" -lt 3 ]; then
          sleep 10
        fi
      done
      exit 1
    '';
  };

  unit = subdomain: "site-probe-${subdomain}";
in
{
  config = lib.mkIf (frontend.enable && sites != [ ]) {
    systemd.services = lib.listToAttrs (
      map (subdomain: {
        name = unit subdomain;
        value = {
          description = "Check that ${subdomain}.${domain} is reachable";
          wants = [ "network-online.target" ];
          after = [ "network-online.target" ];
          serviceConfig = {
            Type = "oneshot";
            ExecStart = "${lib.getExe probe} https://${subdomain}.${domain}/";
            DynamicUser = true;
          };
        };
      }) sites
    );

    systemd.timers = lib.listToAttrs (
      map (subdomain: {
        name = unit subdomain;
        value = {
          wantedBy = [ "timers.target" ];
          timerConfig.OnCalendar = "*:0/5";
        };
      }) sites
    );

    # A failed probe alerts right away; missing pings (this host down) alert after the grace time
    monitoring.healthchecks.units = lib.genAttrs (map unit sites) (_: {
      grace = 10 * 60;
    });
  };
}
