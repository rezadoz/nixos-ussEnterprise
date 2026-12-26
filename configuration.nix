{ config, pkgs, ... }:

{
  imports =
    [
      ./hardware-configuration.nix
      ./host.nix
      ./networking.nix
      ./packages.nix
      ./services.nix
      ./xmpp.nix
    ];

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  # Pinned: the nvidia 580 driver (host.nix, needed for the GTX 1070) doesn't
  # build on linux 7.4 yet (nixpkgs#607411). Go back to linuxPackages_latest
  # once that is fixed.
  boot.kernelPackages = pkgs.linuxPackages_7_3;
  # next 2 LOC are for building for raspi
  boot.binfmt.emulatedSystems = [ "aarch64-linux" ];
  boot.binfmt.preferStaticEmulators = true;

  time.timeZone = "America/New_York";
  i18n.defaultLocale = "en_US.UTF-8";
  i18n.extraLocaleSettings = {
    LC_ADDRESS = "en_US.UTF-8";
    LC_IDENTIFICATION = "en_US.UTF-8";
    LC_MEASUREMENT = "en_US.UTF-8";
    LC_MONETARY = "en_US.UTF-8";
    LC_NAME = "en_US.UTF-8";
    LC_NUMERIC = "en_US.UTF-8";
    LC_PAPER = "en_US.UTF-8";
    LC_TELEPHONE = "en_US.UTF-8";
    LC_TIME = "en_US.UTF-8";
  };

  # Desktop (display stack stays here; daemons live in services.nix)
  services.xserver.enable = true;
  services.displayManager.sddm.enable = true;
  services.desktopManager.plasma6.enable = true;
  services.xserver.xkb = {
    layout = "us";
    variant = "";
  };

  users.users.operator = {
    isNormalUser = true;
    description = "operator";
    extraGroups = [ "networkmanager" "wheel" ];
    packages = with pkgs; [
      kdePackages.kate
    #  thunderbird
    ];
  };

  # home-manager: user config lives in home.nix (which imports zsh.nix)
  home-manager.users.operator = import ./home.nix;

  programs.firefox = {
    enable = true;
    preferences = { # hardware decoding
      "media.ffmpeg.vaapi.enabled" = true;
      "media.hardware-video-decoding.force-enabled" = true;
      "media.av1.enabled" = false;   # Pascal has no AV1 decode
    };
  };

  programs.gnupg.agent = {
    enable = true;
    pinentryPackage = pkgs.pinentry-curses;  # or pkgs.pinentry-gnome3 / pkgs.pinentry-qt
  };

  hardware.graphics = {
  enable = true;
  extraPackages = with pkgs; [ nvidia-vaapi-driver ];
};

  hardware.nvidia.modesetting.enable = true;  # the "direct" backend needs nvidia-drm modeset

  environment.sessionVariables = {
    LIBVA_DRIVER_NAME = "nvidia";
    NVD_BACKEND = "direct";
    MOZ_DISABLE_RDD_SANDBOX = "1";
  }; # /hardware decoding

  programs.nix-ld.enable = true;
  programs.steam = {
    enable = true;
    gamescopeSession.enable = true;
    extraCompatPackages = [ pkgs.proton-ge-bin ];
  };

  programs.kdeconnect.enable = true;

  security.sudo.extraConfig = ''
    Defaults pwfeedback
  '';

  nix.settings.experimental-features = [ "nix-command" "flakes" ];
  nixpkgs.config.allowUnfree = true;

  # List packages installed in system profile. To search, run:
  # $ nix search wget
  environment.systemPackages = with pkgs; [
    git
    vim
  #  wget
  ];

  # Some programs need SUID wrappers, can be configured further or are
  # started in user sessions.
  # programs.mtr.enable = true;
  # programs.gnupg.agent = {
  #   enable = true;
  #   enableSSHSupport = true;
  # };

  system.stateVersion = "25.11"; # DO NOT EDIT

}
