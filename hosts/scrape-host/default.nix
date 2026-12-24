{
  lib,
  pkgs,
  supertalkSource,
  ...
}:

let
  scraper = pkgs.callPackage ./package.nix { src = supertalkSource; };
  archiveDir = "/var/lib/supertalk-archive";
  captureArgs = [
    "--service"
    "--service-workers"
    "4"
    "--data-dir"
    archiveDir
    "--forum"
    "https://supertalk.superfuture.com/forum/41-supertechwear/"
    "--forum"
    "https://supertalk.superfuture.com/forum/14-superjetset/"
    "--forum"
    "https://supertalk.superfuture.com/forum/28-supertech/"
    "--forum"
    "https://supertalk.superfuture.com/forum/32-superpersonal/"
    "--forum"
    "https://supertalk.superfuture.com/forum/17-superlists/"
    "--forum"
    "https://supertalk.superfuture.com/forum/23-superofficial/"
    "--forum"
    "https://supertalk.superfuture.com/forum/19-superculture/"
    "--forum"
    "https://supertalk.superfuture.com/forum/16-superblurber/"
    "--forum"
    "https://supertalk.superfuture.com/forum/20-supertrash/"
    "--forum"
    "https://supertalk.superfuture.com/forum/40-collections/"
    "--forum"
    "https://supertalk.superfuture.com/forum/15-supershopper/"
    "--forum"
    "https://supertalk.superfuture.com/forum/21-supermarket-2026/"
    "--forum"
    "https://supertalk.superfuture.com/forum/24-superfashion/"
    "--forum"
    "https://supertalk.superfuture.com/forum/22-superdenim/"
  ];
in
{
  networking.hostName = "scrape-host";
  networking.useDHCP = true;

  boot.initrd.availableKernelModules = [
    "virtio_pci"
    "virtio_blk"
  ];
  services.qemuGuest.enable = true;
  system.stateVersion = "26.05";

  environment.systemPackages = [ scraper ];

  systemd.services.supertalk-archive = {
    description = "Archive Supertalk forum data";
    wantedBy = [ "multi-user.target" ];
    wants = [ "network-online.target" ];
    after = [ "network-online.target" ];
    serviceConfig = {
      Type = "exec";
      ExecStart = "${lib.getExe scraper} ${lib.escapeShellArgs captureArgs}";
      DynamicUser = true;
      StateDirectory = "supertalk-archive";
      UMask = "0077";
      TimeoutStartSec = "infinity";
    };
  };
}
