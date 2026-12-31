{ config, pkgs, lib, ... }:

{
  ############################################################
  # Filesystems
  ############################################################
  fileSystems."/run/media/bread/cabin" = {
    device = "/dev/disk/by-uuid/3eb94e48-ca1e-446b-ab5e-a68def1a6c99";
    fsType = "ext4";
    options = [
      "nofail"
      "x-systemd.automount"
      "x-systemd.device-timeout=5"
      "x-gvfs-show"   # makes it appear nicely in file managers
    ];
  };

  # vault: LUKS2 + btrfs on the 1 TB WD Blue. Stays locked at boot.
  # Unlock with `vault-open`, lock with `vault-close` (zsh.nix).
  # Found by label, so reformatting with the same labels needs no edit here.
  environment.etc.crypttab.text = ''
    # name  device                         keyfile  options
    vault   /dev/disk/by-label/vault-luks  none     luks,noauto,nofail
  '';

  fileSystems."/mnt/vault" = {
    device = "/dev/mapper/vault";
    fsType = "btrfs";
    options = [
      "noauto"        # only mounted by vault-open
      "nofail"
      "noatime"
      "compress=zstd"
    ];
  };

  ############################################################
  # Swap
  # NixOS does not support a truly "dynamic" swapfile, but you
  # can approximate it with zram (compressed RAM swap that
  # grows as needed) AND a fixed-size on-disk swapfile as a
  # fallback. With 32 GB RAM, 16 GB on-disk swap is plenty
  # (and enough for hibernation if you ever want it).
  ############################################################
  swapDevices = [
    {
      device = "/swapfile";
      size = 16 * 1024;       # MB → 16 GB
    }
  ];

  # zram: fast compressed swap in RAM, sized as a percent of RAM.
  # This is the closest thing to "dynamic" swap on Linux.
  zramSwap = {
    enable = true;
    algorithm = "zstd";
    memoryPercent = 50;       # up to 50% of RAM as compressed swap
  };

  ############################################################
  # Nix build memory limits
  # Builds share one capped slice, so a runaway build gets
  # OOM-killed inside the slice instead of taking Plasma down.
  #
  # The slice needs both of these, because root skips the daemon:
  #   - nix-daemon: builds started as a normal user
  #   - `sudo nixos-rebuild`: evaluates and builds in its own
  #     process, so update.sh and the `rebuild` alias start it in
  #     this slice with systemd-run
  ############################################################
  systemd.slices.nixbuild = {
    description = "Nix builds (memory capped)";
    sliceConfig = {
      MemoryMax = "70%";      # of RAM: ~22 GB of 32
      MemorySwapMax = "4G";   # don't let builds fill zram + swapfile
      CPUWeight = 20;         # default is 100; desktop wins when busy
    };
  };

  systemd.services.nix-daemon.serviceConfig = {
    Slice = "nixbuild.slice";
    OOMPolicy = "continue";   # lose the one build, not the whole daemon
    OOMScoreAdjust = 500;     # if all of RAM runs out, kill builds first
  };

  # The defaults (12 jobs x 12 threads each) allow ~144 compilers at once.
  # Keep max-jobs * cores near the 12 hardware threads.
  nix.settings = {
    max-jobs = 2;
    cores = 6;
  };

  ############################################################
  # Bluetooth
  ############################################################
  hardware.bluetooth = {
    enable = true;
    powerOnBoot = true;
    settings = {
      General = {
        Experimental = true;  # battery reporting, etc.
      };
    };
  };
  # (blueman applet is enabled in services.nix)

  ############################################################
  # NVIDIA (proprietary)
  ############################################################
  # (allowUnfree for the proprietary driver is set in configuration.nix)
  # Make sure the kernel uses the nvidia DRM modeset path
  services.xserver.videoDrivers = [ "nvidia" ];

  hardware.graphics = {
    enable = true;
    enable32Bit = true;       # for Steam / 32-bit games
  };

  hardware.nvidia = {
    modesetting.enable = true;

    # Power management — leave off unless you specifically
    # need suspend/resume fixes; it's still beta-ish.
    powerManagement.enable = false;
    powerManagement.finegrained = false;

    # Use the proprietary kernel module (not the open one).
    # Flip to true if you have a Turing+ card and want the
    # open-source kernel module.
    open = false;

    # nvidia-settings GUI in the system menu
    nvidiaSettings = true;

    # Pascal (GTX 1070) was dropped by the 590 driver series, so pin to the
    # 580 LTSB branch — the last one that still drives this card.
    package = config.boot.kernelPackages.nvidiaPackages.legacy_580;
  };

  ############################################################
  # Fonts
  ############################################################
  fonts = {
    #enableDefaultPackages = false;
    packages = with pkgs; [
      nerd-fonts.agave
      nerd-fonts.fira-code
      nerd-fonts.hack
      nerd-fonts.iosevka
      nerd-fonts.jetbrains-mono
      nerd-fonts.meslo-lg
      nerd-fonts.victor-mono
      nerd-fonts.zed-mono
      cozette
      dina-font
      liberation_ttf
      #noto-fonts   # I don't like their braille glyphs
      noto-fonts-color-emoji
    ];
    fontconfig = {
      enable = true;
      useEmbeddedBitmaps = true;   # for Firefox emoji rendering
    };
  };
}

