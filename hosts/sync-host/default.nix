{ config, pkgs, ... }:
{
  imports = [
    # no login users yet; add members once there are
    (import ../../common/config-editors.nix { })
  ];

  networking.hostName = "sync-host";
  networking.useDHCP = true;

  services.tailscale = {
    enable = true;
    authKeyFile = "/run/sync-host/tailscale-auth-key";
    extraUpFlags = [ "--hostname=sync-host" ];
  };

  systemd.services.tailscaled-autoconnect.unitConfig.ConditionPathExists =
    config.services.tailscale.authKeyFile;

  age.identityPaths = [ "/var/lib/sync-host/age-identity" ];
  age.secrets.syncthing-key.file = ./syncthing-key.age;

  services.syncthing = {
    enable = true;
    cert = "${pkgs.writeText "sync-host-syncthing-cert.pem" (builtins.readFile ./syncthing-cert.pem)}";
    key = config.age.secrets.syncthing-key.path;
    guiAddress = "127.0.0.1:8384";
    openDefaultPorts = true;
    overrideDevices = false;
    overrideFolders = false;
  };

  systemd.sockets.syncthing-tailscale = {
    wantedBy = [ "sockets.target" ];
    socketConfig = {
      ListenStream = "/run/syncthing-tailscale.sock";
      SocketMode = "0600";
    };
  };

  systemd.services.syncthing-tailscale = {
    after = [ "syncthing.service" ];
    requires = [ "syncthing.service" ];
    serviceConfig = {
      DynamicUser = true;
      ExecStart = "${config.systemd.package}/lib/systemd/systemd-socket-proxyd 127.0.0.1:8384";
    };
  };

  # An unprovisioned replacement must wait for its original identity.
  systemd.services.syncthing.unitConfig.ConditionPathExists =
    config.age.secrets.syncthing-key.path;

  # Match the disk layout of the qemu image so nixos-rebuild works on the running VM.
  fileSystems."/" = {
    device = "/dev/disk/by-label/nixos";
    fsType = "ext4";
    autoResize = true;
  };
  boot.loader.grub.devices = [ "/dev/vda" ];
  boot.growPartition = true;

  boot.initrd.availableKernelModules = [ "virtio_pci" "virtio_blk" ];
  services.qemuGuest.enable = true;
  system.stateVersion = "26.05";
}
