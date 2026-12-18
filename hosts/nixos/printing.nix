{ pkgs, username, ... }:

{
  # 1. Enable CUPS printing service (driverless IPP Everywhere by default)
  services.printing = {
    enable = true;
    browsing = false;
  };

  # 2. Enable Avahi mDNS for automatic network printer discovery
  services.avahi = {
    enable = true;
    nssmdns4 = true;
    openFirewall = true;
  };

  # 3. Grant printer management permissions to active user
  users.users.${username}.extraGroups = [ "lp" "lpadmin" "scanner" ];
}
