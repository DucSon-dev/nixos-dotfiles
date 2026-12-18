{ config, pkgs, ... }:

{
  # Docker daemon configuration
  virtualisation.docker = {
    enable = true;
    autoPrune.enable = true;
  };

  # Display manager configuration (tuigreet)
  services.greetd = {
    enable = true;
    settings = {
      default_session = {
        # Single-line invocation with remember flags for seamless user and session switching
        command = "${pkgs.tuigreet}/bin/tuigreet --time --asterisks --remember --remember-user-session --window-padding 2 --container-padding 2 --cmd niri-session";
        user = "greeter";
      };
    };
  };

  # Safe TTY configuration for Wayland compositors (prevents framebuffer detachment)
  systemd.services.greetd.serviceConfig = {
    Type = "idle";
    StandardInput = "tty";
    StandardOutput = "tty";
    StandardError = "journal";
  };

  # OpenSSH remote access
  services.openssh.enable = true;

  # Storage & External Drive Management (UDisks2 + GVFS)
  services.udisks2 = {
    enable = true;
    settings = {
      "mount_options.conf" = {
        defaults = {
          # Use ntfs-3g FUSE driver with UDisks2 built-in UID/GID permissions
          ntfs_drivers = "ntfs-3g,ntfs,ntfs3";
        };
      };
    };
  };
  services.gvfs.enable = true;

  # Expose ntfs3g and filesystem tools directly to udisks2 systemd service PATH
  systemd.services.udisks2.path = with pkgs; [
    ntfs3g
    exfatprogs
    dosfstools
    e2fsprogs
  ];

  # Supported filesystems for external drives (Kernel-level support)
  boot.supportedFilesystems = [ "ntfs" "exfat" "ext4" "vfat" "btrfs" ];

  # Filesystem user-space utilities for formatting and repairing
  environment.systemPackages = with pkgs; [
    exfatprogs
    dosfstools
    e2fsprogs
    ntfs3g
  ];

  # Polkit rule: Allow wheel users to mount/unmount external drives without password prompt
  security.polkit.extraConfig = ''
    polkit.addRule(function(action, subject) {
      if ((action.id == "org.freedesktop.udisks2.filesystem-mount-system" ||
           action.id == "org.freedesktop.udisks2.filesystem-mount" ||
           action.id == "org.freedesktop.udisks2.filesystem-unmount-others" ||
           action.id == "org.freedesktop.udisks2.encrypted-unlock" ||
           action.id == "org.freedesktop.udisks2.power-off-drive") &&
          subject.isInGroup("wheel")) {
        return polkit.Result.YES;
      }
    });
  '';
}
