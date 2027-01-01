{ config, pkgs, lib, ... }:

let
  # Private (RFC1918) ranges allowed to reach sshd.
  # Tighten to your home subnet (e.g. "10.0.0.0/24") if you like.
  lanRanges = [ "10.0.0.0/8" "172.16.0.0/12" "192.168.0.0/16" ];
in
{
  ############################################################
  # Printing (CUPS)
  ############################################################
  services.printing = {
    enable = true;
    drivers = [ pkgs.brlaser pkgs.brgenml1lpr pkgs.brgenml1cupswrapper ];
    # ^ only needed as a fallback; try driverless first and you can drop these later
  };

  # mDNS / Bonjour so the printer is discoverable on the LAN
  services.avahi = {
    enable = true;
    nssmdns4 = true;
    openFirewall = true;
    # Announce this box as uss-enterprise.local so `lanfind` (zsh.nix)
    # and `ssh uss-enterprise.local` can find it.
    settings.publish = {
      disable-publishing = false;
      publish-addresses = true;
    };
  };

  ############################################################
  # Sound (PipeWire)
  ############################################################
  services.pulseaudio.enable = false;
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
    #jack.enable = true;
  };

  ############################################################
  # Bluetooth applet (hardware.bluetooth lives in host.nix)
  ############################################################
  services.blueman.enable = true;

  ############################################################
  # Baloo (KDE file indexer): off
  # It's a required package in the plasma6 module, so excludePackages
  # can't drop it. This disables it for every user instead; [$i] locks
  # the group so ~/.config/baloofilerc can't turn it back on.
  ############################################################
  environment.etc."xdg/baloofilerc".text = ''
    [Basic Settings][$i]
    Indexing-Enabled=false
  '';

  ############################################################
  # Jellyfin
  ############################################################
  services.jellyfin = {
    enable = true;
    openFirewall = true;      # opens 8096 (http) and 8920 (https)
    user = "jellyfin";
    group = "jellyfin";
    # dataDir, cacheDir, configDir default under /var/lib/jellyfin
    # NVENC/NVDEC transcoding works via hardware.graphics + nvidia (host.nix);
    # the service already ships jellyfin-ffmpeg, no extra packages needed.
  };

  ############################################################
  # mullvad
  ############################################################
  services.mullvad-vpn = {
    enable = true;
    gui.enable = true;
  };
  # Recommended by the NixOS wiki for DNS to work properly with the VPN
  services.resolved.enable = true;

  ############################################################
  # nginx
  # Reasonable hardened defaults. Add virtualHosts as needed.
  ############################################################
  services.nginx = {
    enable = true;
    recommendedGzipSettings  = true;
    recommendedOptimisation  = true;
    recommendedProxySettings = true;
    recommendedTlsSettings   = true;
    virtualHosts."localhost" = {
      root = "/var/www";
      locations."/" = {
        tryFiles = "$uri $uri/ /index.html";
      };
    };
    # Example reverse-proxy in front of Jellyfin. Uncomment
    # and edit the serverName when you're ready.
    #
    # virtualHosts."jellyfin.local" = {
    #   locations."/" = {
    #     proxyPass = "http://127.0.0.1:8096";
    #     proxyWebsockets = true;
    #   };
    # };
  };

  ############################################################
  # OpenSSH — LAN only, no root
  #
  # Two gates: the firewall only opens 22 to private ranges, and
  # sshd's AllowUsers only accepts `operator` from those ranges.
  ############################################################
  services.openssh = {
    enable = true;
    openFirewall = false;              # opened to the LAN only, below
    ports = [ 22 ];
    settings = {
      PasswordAuthentication = true;   # set false once you've added keys
      PermitRootLogin = "no";
      KbdInteractiveAuthentication = false;
      X11Forwarding = false;
      AllowUsers = map (net: "operator@${net}") lanRanges;
    };
  };

  services.tor = {
    enable = true;
    client.enable = true;    # SOCKS proxy on 127.0.0.1:9050
    torsocks.enable = true;  # installs `torsocks` + /etc/tor/torsocks.conf
  };
  services.vnstat.enable = true;

  # -I (insert) rather than -A so the accepts land ahead of the
  # chain's final refuse rule. nixos-fw is flushed on every reload,
  # so these never pile up.
  networking.firewall.extraCommands = lib.concatMapStrings (net: ''
    iptables -I nixos-fw -p tcp --dport 22 -s ${net} -j nixos-fw-accept
  '') lanRanges;
}
