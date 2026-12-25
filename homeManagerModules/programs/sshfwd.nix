{
  lib,
  pkgs,
  config,
  ...
}:
let
  sshfwd = pkgs.writeShellApplication {
    name = "sshfwd";
    runtimeInputs = [ pkgs.openssh ];
    text = ''
      if [ "$#" -eq 0 ]; then
        echo "usage: sshfwd <ssh arguments>" >&2
        exit 1
      fi

      # Used by the agent to ask for security key touches
      export SSH_ASKPASS="${lib.getExe pkgs.lxqt.lxqt-openssh-askpass}"

      # Run ssh under a throwaway agent that only holds the auth key. The agent exits with ssh.
      # shellcheck disable=SC2016
      exec ssh-agent sh -c 'ssh-add "$0" && exec ssh -A "$@"' \
        "$HOME/.ssh/${config.programs.ski.settings.roles.auth.target}" "$@"
    '';
  };
in
{
  home.packages = [ sshfwd ];
}
