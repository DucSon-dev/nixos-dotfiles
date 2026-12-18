{ pkgs, username, ... }:

{
  # Enable Wireshark with SUID wrapper for non-root packet capture
  programs.wireshark = {
    enable = true;
    package = pkgs.wireshark;
  };

  users.users.${username}.extraGroups = [ "wireshark" ];
}
