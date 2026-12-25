{
  lib,
  config,
  ...
}:
let
  inherit (lib)
    types
    mkOption
    mkEnableOption
    mkIf
    toInt
    splitString
    ;
  inherit (builtins)
    attrNames
    getAttr
    toString
    head
    ;

  cfg = config.vpns;

  servers = {
    windscribe =
      let
        AllowedIPs = [
          "0.0.0.0/0"
          "::/0"
        ];
      in
      {
        "Dallas Ranch".wireguard = {
          Endpoint = "dfw-86-wg.whiskergalaxy.com:443";
          PublicKey = "pASG4FD9LwOfJukT/wYbUF10gD6v8DVuv5hrNbiOnHQ=";
          inherit AllowedIPs;
        };
        "Atlanta Mountain".wireguard = {
          Endpoint = "atl-109-wg.whiskergalaxy.com:443";
          PublicKey = "D2Tx/zEgTy2uoH2HLp5EBIFyLkHGEhkhLMYYedpcUFw=";
          inherit AllowedIPs;
        };
      };
  };

  keyPairs =
    let
      inherit (config.age) secrets;
    in
    {
      "1" = {
        PrivateKeyFile = secrets.windscribe-wg-kp1-pk.path;
        PresharedKeyFile = secrets.windscribe-wg-kp1-peer_psk.path;
        Address = "100.67.252.231";
      };
      "2" = {
        PrivateKeyFile = secrets.windscribe-wg-kp2-pk.path;
        PresharedKeyFile = secrets.windscribe-wg-kp2-peer_psk.path;
        Address = "100.80.105.61";
      };
    };

  mkWGSecret = path: {
    file = path;
    mode = "400";
    owner = "systemd-network";
  };
in
{
  options.vpns = {
    windscribe = {
      wireguard = {
        enable = mkEnableOption "a windscribe wireguard tunnel.";
        keyPair = mkOption {
          description = "The keypair to use when connecting to the server. The same keypair cannot be used to make parallel connections to the same server.";
          type = types.enum (map toInt (attrNames keyPairs));
          default = null;
        };
        server = mkOption {
          description = "The server to connect to.";
          type = types.enum (attrNames servers.windscribe);
          default = null;
        };
        autoStart = mkEnableOption "automatically starting the wireguard tunnel";
      };
    };
  };

  config = mkIf cfg.windscribe.wireguard.enable {
    systemd =
      let
        keyPair = getAttr (toString wgcfg.keyPair) keyPairs;
        wgcfg = cfg.windscribe.wireguard;
        server = (getAttr wgcfg.server servers.windscribe).wireguard;
        endpointDomain = head (splitString ":" server.Endpoint);
      in
      {
        network = mkIf wgcfg.enable {
          netdevs."99-wg0" = {
            netdevConfig = {
              Kind = "wireguard";
              Name = "wg0";
            };

            wireguardConfig = {
              inherit (keyPair) PrivateKeyFile;
              FirewallMark = 8888;
            };

            wireguardPeers = [
              {
                inherit (keyPair) PresharedKeyFile;
                inherit (server) Endpoint AllowedIPs PublicKey;
                PersistentKeepalive = 25;
              }
            ];
          };
          networks = {
            "50-wg0" = {
              matchConfig.Name = "wg0";
              networkConfig = {
                Address = "${keyPair.Address}/32";
                IPv6AcceptRA = false;
                # No DNS on the tunnel, tailscale0 handles all queries (tailnet resolver)
              };

              # The endpoint is resolved through dnscrypt-proxy (see 20-main below), and networkd
              # keeps retrying the resolution with backoff until it succeeds
              linkConfig.ActivationPolicy = mkIf (!cfg.windscribe.wireguard.autoStart) "down";

              routingPolicyRules = [
                # Let tailscaled's own (already encrypted) packets use the physical network.
                # Tailscale marks them with 0x80000/0xff0000 and normally exempts them at
                # priority 5210, which is after the rule below
                {
                  FirewallMark = "524288/16711680";
                  Table = "main";
                  Priority = 8;
                }
                {
                  FirewallMark = 8888;
                  InvertRule = true;
                  Table = 1000;
                  Priority = 10;
                }
                ##### TODO ##### Make this optional
                # Exclude tailscale addresses
                {
                  To = "100.64.0.0/10";
                  Table = 52;
                  Priority = 9;
                }
              ];

              routes = [
                {
                  Destination = "0.0.0.0/0";
                  Table = 1000;
                }
              ];
            };
            "20-main".networkConfig = {
              Domains = "~${endpointDomain}";
              DNS = [ "127.0.0.55" ]; # dnscrypt
            };
          };
        };
      };

    age.secrets = {
      windscribe-wg-kp1-pk = mkWGSecret ../../secrets/vpns/windscribe/wireguard/keypair_1/pk.age;
      windscribe-wg-kp1-peer_psk = mkWGSecret ../../secrets/vpns/windscribe/wireguard/keypair_1/peer_psk.age;
      windscribe-wg-kp2-pk = mkWGSecret ../../secrets/vpns/windscribe/wireguard/keypair_2/pk.age;
      windscribe-wg-kp2-peer_psk = mkWGSecret ../../secrets/vpns/windscribe/wireguard/keypair_2/peer_psk.age;
    };
  };
}
