{ config, pkgs, inputs, ... }:

{
  environment.systemPackages = with pkgs; [
    #--- applications
    blender
    btop-cuda
    catnip
    cool-retro-term
#     discord
    discordo
    feh
    filmcraft
    ffmpeg
    fooyin  # foobar clone
    geeqie
    ghostty
    gimp gimpPlugins.gmic
#     godot_4_3
    godot_4_3-mono
    imgbrd-grabber
#     kaidan    # xmpp (gui)
    krita
    libreoffice-qt6
    mpv
    obs-studio
    photocraft
    qbittorrent
#     qemu
#     quickemu # qemu wrapper
    retroarch
    pcsx2
    photocraft
    profanity # xmpp (tui)
    psi-plus # xmpp (gui)
    #steam # redudant, using `programs.steam.enable = true;`
    protonup-qt
    tor-browser
    tlrc # tldr
    vlc
    wineWow64Packages.waylandFull
    winetricks
    yazi
    zathura
    zapzap # whatapp

    #---- shells
    fish
    nushell
    zsh zsh-powerlevel10k

    #--- finance
    (eigenwallet.overrideAttrs (old: {
    buildInputs = (old.buildInputs or [ ]) ++ [ sqlite ];
    nativeBuildInputs = (old.nativeBuildInputs or [ ]) ++ [ pkg-config ];
    preBuild = (old.preBuild or "") + ''
        export LIBGIT2_NO_VENDOR=0
    '';
    }))
    feather
    gnucash
    hledger
    hledger-ui
    hledger-web

    #--- utilities
    _7zz-rar p7zip unrar
    bat
    bk  # epub reader
    cryptsetup  # LUKS, for the vault HDD in host.nix
    dust  # disk usage
    fastfetch
    figlet
    file
    fzf
    gnupg
    hunspellDicts.en-us-large
    imagemagick
    libnotify
    lolcat
    lsd
    pik # interactive process killer
    ripgrep
    rsclock
#     mullvad   # enabled in services
#     mullvad-vpn
    nix-output-monitor
    nmap
    pv
    qdirstat
    termdown
    tmux
    tree
    weather
    unzip
    yt-dlp
    wavemon
    zip

    kdePackages.partitionmanager

    #--- dev pkgs
    android-tools
#     androidsdk
    autoconf
    automake
    binutils
    cargo
    clang
    cmake
    curl
    dotnet-sdk_8
    gcc
    gdb
    git
    gh
    gnumake
    go
    libtool
    llvm
    meson
    ninja
    openssl
    patch
    pkg-config
    # python 3.14.11's HTML docs don't build on nixos-unstable (nixpkgs#607229).
    # Same workaround as nixpkgs#607275; go back to plain `python3` once the
    # channel includes it.
    (python3 // {
      doc = python3.doc.overrideAttrs { preBuildSphinx = "ln -s Doc/tools tools"; };
    })
    rustc
    rustup
    stdenv.cc
    wget

    #--- my own packages
    (callPackage ./jogger.nix { })
  ];
}
