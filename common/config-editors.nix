# NixOS only: lets members of `config_editors` edit /etc/nixos (incl. git pull)
# without sudo. Directory is setgid so new files stay in the group.
{
  members ? [ ],
}:
{
  users.groups.config_editors = {
    inherit members;
  };

  systemd.tmpfiles.rules = [
    "d /etc/nixos 2775 root config_editors -"
  ];
}
