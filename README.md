# flake.nix

Infrastructure setup for x4132. Currently hosts my personal website, as well as a lot of other personal services.

## scrape-host

`scrape-host` is an x86-64 NixOS guest for the Supertalk archiver. The boot service archives 14 Supertalk forums with four job workers sharing a 16-request limit. It stores the SQLite queue and checkpoints, Parquet, and WARC files in `/var/lib/supertalk-archive`. Restart the service to resume from the saved queue.

Build the QEMU image on an x86-64 Linux builder with Git access to the private `x4132/supertalk-scrape` repository:

```sh
nix build .#nixosConfigurations.scrape-host.config.system.build.images.qemu
```

On the guest:

```sh
sudo journalctl -u supertalk-archive.service -f
sudo supertalk-archive --data-dir /var/lib/supertalk-archive --monitor --follow
sudo systemctl stop supertalk-archive.service
sudo systemctl start supertalk-archive.service
```
