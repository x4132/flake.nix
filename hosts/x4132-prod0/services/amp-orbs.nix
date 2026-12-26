{ config, pkgs, ... }:
let
  dispatch = pkgs.writeShellScript "amp-orb-dispatch" ''
    exec ${pkgs.uv}/bin/uv run --no-project --python ${pkgs.python313}/bin/python3 \
      --with daytona==2.19.0 ${./amp-orbs-dispatch.py}
  '';
in
{
  systemd.services.amp-orb-provider = {
    wantedBy = [ "multi-user.target" ];
    wants = [ "network-online.target" ];
    after = [ "network-online.target" ];
    environment.HOME = "/var/lib/amp-orb-provider";
    serviceConfig = {
      DynamicUser = true;
      StateDirectory = "amp-orb-provider";
      # DynamicUser mounts the state directory noexec, but uv loads the Daytona
      # SDK's compiled libraries from its cache there.
      ExecPaths = "/var/lib/amp-orb-provider";
      EnvironmentFile = config.age.secrets.amp-orb-provider.path; # set AMP_ORB_PROVIDER_TOKEN DAYTONA_API_KEY
      ExecStart = "${pkgs.amp-cli}/bin/amp orb provider ${dispatch}";
      Restart = "always";
      RestartSec = 5;
    };
  };
}
