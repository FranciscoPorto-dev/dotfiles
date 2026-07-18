# Edit this configuration file to define what should be installed on
# your system.  Help is available in the configuration.nix(5) man page
# and in the NixOS manual (accessible by running 'nixos-help').

{ config, pkgs, pkgs-unstable, extraPackages, ... }:

{
  imports =
    [ # Include the results of the hardware scan.
      ./hardware-configuration.nix
    ];

  # Bootloader.
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  boot.kernelParams = [ "nvidia.NVreg_PreserveVideoMemoryAllocations=1" "nvidia.NVreg_EnableGpuFirmware=0" "nvidia-drm.modeset=1" "nvidia-drm.fbdev=1" ];
  boot.blacklistedKernelModules = [ "spd5118" "mhi_pci_generic" ];

  networking.hostName = "nixos";

  # Enable networking
  networking.networkmanager.enable = true;

  networking.firewall.allowedTCPPorts = [ 3000 53317 ];
  networking.firewall.allowedUDPPorts = [ 53317 ];
  
  hardware.nvidia = {
    modesetting.enable = true;
    open = false;
    nvidiaSettings = true;
    package = config.boot.kernelPackages.nvidiaPackages.stable;
    powerManagement.enable = true;
    powerManagement.finegrained = false;
    forceFullCompositionPipeline = false;
  };

  services.xserver.videoDrivers = [ "nvidia" ];

  systemd.services.nvidia-persistenced = {
    enable = true;
    wantedBy = [ "multi-user.target" ];
  };

  systemd.services.nvidia-keep-awake = {
    description = "Keep NVIDIA GPU from downclocking";
    wantedBy = [ "multi-user.target" ];
    after = [ "nvidia-persistenced.service" ];
    serviceConfig = {
      Type = "simple";
      ExecStart = "/run/current-system/sw/bin/nvidia-smi -lms 500";
      Restart = "always";
    };
  };
  
  hardware.graphics = {
   enable = true;
   enable32Bit = true;
   extraPackages = with pkgs; [ nvidia-vaapi-driver ];
  };
  
  environment.variables = {
    PKG_CONFIG_PATH = "/run/current-system/sw/lib/pkgconfig";
    OPENSSL_DIR = "${pkgs.openssl.dev}";
    OPENSSL_LIB_DIR = "${pkgs.openssl.out}/lib";
    OPENSSL_INCLUDE_DIR = "${pkgs.openssl.dev}/include";
  };

  environment.sessionVariables = {
    NIXOS_OZONE_WL = "1";
    LIBVA_DRIVER_NAME = "nvidia";
    __GLX_VENDOR_LIBRARY_NAME = "nvidia";
    GTK_THEME = "adw-gtk3-dark";
    ELECTRON_OZONE_PLATFORM_HINT = "auto";
    __GL_SYNC_TO_VBLANK = "0";
    NVD_BACKEND = "direct";
    __GL_GSYNC_ALLOWED = "1";
    __GL_VRR_ALLOWED = "1";
    __NV_PRIME_RENDER_OFFLOAD = "1";
    __VK_LAYER_NV_optimus = "NVIDIA_only";
    MOZ_ENABLE_WAYLAND = "1";
  };
  
  time.timeZone = "Europe/Lisbon";

  i18n.defaultLocale = "en_US.UTF-8";

  i18n.extraLocaleSettings = {
    LC_ADDRESS = "pt_PT.UTF-8";
    LC_IDENTIFICATION = "pt_PT.UTF-8";
    LC_MEASUREMENT = "pt_PT.UTF-8";
    LC_MONETARY = "pt_PT.UTF-8";
    LC_NAME = "pt_PT.UTF-8";
    LC_NUMERIC = "pt_PT.UTF-8";
    LC_PAPER = "pt_PT.UTF-8";
    LC_TELEPHONE = "pt_PT.UTF-8";
    LC_TIME = "pt_PT.UTF-8";
  };

  services.xserver.xkb = {
    layout = "us";
    variant = "";
  };

  users.users."franciscoc" = {
    isNormalUser = true;
    description = "Francisco Correia";
    extraGroups = [ "networkmanager" "wheel" "input" "audio" "tty" ];
    packages = with pkgs; [beeper];
    shell = pkgs.fish;
  };

  nixpkgs.config.allowUnfree = true;

  programs.fish.enable = true;
  programs.fish.shellInit = ''
    set -x PKG_CONFIG_PATH /run/current-system/sw/lib/pkgconfig
    set -x OPENSSL_DIR ${pkgs.openssl.dev}
    set -x OPENSSL_LIB_DIR ${pkgs.openssl.out}/lib
    set -x OPENSSL_INCLUDE_DIR ${pkgs.openssl.dev}/include
  '';

  programs.hyprland = {
    enable = true;
    xwayland.enable = true;
  };

  programs.niri.enable = true;

  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
    wireplumber.enable = true;
  };
  hardware.bluetooth = {
    enable = true;
    powerOnBoot = true;
    settings = {
      General = {
        Experimental = true;
        FastConnectable = true;
        Pairable = true;
      };
      Policy = {
        AutoEnable = true;
      };
    };
  };

  security.rtkit.enable = true;

  services.udisks2.enable = true;

  services.gnome.gnome-keyring.enable = true;
  security.pam.services.greetd.enableGnomeKeyring = true;
  security.pam.services.login.enableGnomeKeyring = true;

  security.pam.services.login.kwallet.enable = false;

  environment.etc."xdg/autostart/org.kde.kwalletd5.desktop".text = "[Desktop Entry]\nHidden=true";
  environment.etc."xdg/autostart/org.kde.kwalletd6.desktop".text = "[Desktop Entry]\nHidden=true";

  environment.sessionVariables.KDE_WALLET_ENABLED = "0";

  systemd.user.services.kwalletd5 = {
    enable = false;
  };
  systemd.user.services.kwalletd6 = {
    enable = false;
  };

  qt = {
    enable = true;
    platformTheme = "gnome";
    style = "adwaita-dark";
  };


  xdg.portal = {
    enable = true;
    extraPortals = [ pkgs.xdg-desktop-portal-gtk pkgs.xdg-desktop-portal-hyprland pkgs.xdg-desktop-portal-gnome ];
    config.common.default = "*";
    config.hyprland = {
      default = [ "hyprland" "gtk" ];
      "org.freedesktop.impl.portal.ScreenCast" = [ "hyprland" ];
      "org.freedesktop.impl.portal.Screenshot" = [ "hyprland" ];
    };
    config.niri = {
      default = [ "gnome" "gtk" ];
      "org.freedesktop.impl.portal.ScreenCast" = [ "gnome" ];
      "org.freedesktop.impl.portal.Screenshot" = [ "gnome" ];
    };
  };

  services.greetd = {
   enable = true;
   settings.default_session = {
    command = "${pkgs.greetd.greetd}/bin/agreety --cmd niri-session";
    user = "franciscoc";
   };
  };

  environment.systemPackages = extraPackages ++ (with pkgs; [
    vim
    wget
    openssl
    openssl.dev
    fuzzel
    foot
    swaylock
    alacritty
    pkgs-unstable.code-cursor
    whatsapp-for-linux
    firefox
    claude-code
    virtualbox
    neovim
    helix
    waybar
    kitty
    ghostty
    git
    rustup
    gcc
    bun
    playerctl
    nodejs
    fish
    qutebrowser
    tmux
    xdg-utils
    hyprpaper
    adw-gtk3
    gsettings-desktop-schemas
    glib
    kdePackages.dolphin
    nautilus
    pkgs-unstable.zed-editor
    obsidian
    fastfetch
    spotify
    brave
    pkgs-unstable.vesktop
    discord
    i2c-tools
    yad
    lshw
    starship
    zoxide
    eza
    grim
    papirus-icon-theme
    anki
    wl-clipboard
    appimage-run
    pkgs-unstable.fetch
    openai-whisper
    wtype
    sox
    pulseaudio
    ydotool
    ninja
    patchelf
    cmake
    gnumake
    pkg-config
    clang-tools
    harper
    dbus
    localsend
    cairo
    gobject-introspection
    (python3.withPackages (ps: with ps; [
      rich
      pyaudio
      requests
      evdev
      dbus-python
    ]))
  ]);

  hardware.i2c.enable = true;

  services.udev.extraRules = ''
    KERNEL=="uinput", GROUP="input", MODE="0660"
  '';

  system.activationScripts.pythonCompat = ''
    mkdir -p /usr/bin /usr/local/bin
    ln -sf /run/current-system/sw/bin/python3 /usr/bin/python3
    ln -sf /run/current-system/sw/bin/python3 /usr/bin/python
    ln -sf /run/current-system/sw/bin/ninja /usr/local/bin/ninja
    ln -sf /run/current-system/sw/bin/cmake /usr/local/bin/cmake
    ln -sf /run/current-system/sw/bin/make /usr/local/bin/make
    ln -sf /run/current-system/sw/bin/pkg-config /usr/local/bin/pkg-config
    ln -sf /run/current-system/sw/bin/patchelf /usr/local/bin/patchelf
  '';

  systemd.services.kfrgb-boot = {
    description = "Set RGB on boot";
    after = [ "multi-user.target" ];
    wantedBy = [ "multi-user.target" ];
    script = "printf '1\\n20\\n1\\n' | /usr/local/bin/kfrgb";
    serviceConfig = {
      Type = "oneshot";
      Environment = "PATH=/run/current-system/sw/bin:/usr/local/bin";
    };
  };

  systemd.services.kfrgb-resume = {
    description = "Restore RGB after resume";
    after = [ "suspend.target" "hibernate.target" "hybrid-sleep.target" ];
    wantedBy = [ "suspend.target" "hibernate.target" "hybrid-sleep.target" ];
    script = "printf '1\\n20\\n1\\n' | /usr/local/bin/kfrgb";
    serviceConfig = {
      Type = "oneshot";
      Environment = "PATH=/run/current-system/sw/bin:/usr/local/bin";
    };
  };

  nix.settings.experimental-features = [ "nix-command" "flakes" ];

  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 7d";
  };

  boot.loader.systemd-boot.configurationLimit = 5;

  fonts.packages = with pkgs; [
    nerd-fonts.jetbrains-mono
  ];

  system.stateVersion = "26.05";

}
