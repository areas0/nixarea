{
  pkgs,
  pkgs-unstable,
  config,
  extraGamingPackages,
  ...
}:
{
  imports = [ ../modules/xdg-portal.nix ];

  stylix = {
    enable = true;
    polarity = "dark";

    # One place for typography, pointer and icons; stylix fans these out to
    # kitty, GTK, Qt, fontconfig and the Hyprland cursor. The monospace font is
    # left at stylix's default (DejaVu Sans Mono): Iosevka Nerd Font Mono was
    # tried and dropped.
    fonts = {
      sansSerif = {
        package = pkgs.inter;
        name = "Inter";
      };
    };

    # The light Ice variant: a white pointer with a dark outline stays visible
    # on the pure-black AMOLED theme, where a dark cursor would vanish.
    cursor = {
      package = pkgs.bibata-cursors;
      name = "Bibata-Modern-Ice";
      size = 24;
    };

    # Papirus folders tinted to match the lilac accent of the current palette.
    icons = {
      enable = true;
      package = pkgs.papirus-icon-theme.override { color = "violet"; };
      dark = "Papirus-Dark";
      light = "Papirus-Light";
    };
  };

  networking.networkmanager = {
    enable = true;
    plugins = with pkgs; [
      networkmanager-openvpn
    ];
  };

  services.xserver.updateDbusEnvironment = true;
  security.polkit.enable = true;
  programs = {
    hyprland = {
      enable = true;
      portalPackage = pkgs-unstable.xdg-desktop-portal-hyprland;
      package = pkgs-unstable.hyprland;
    };
  };

  services.upower.enable = true;

  fonts.packages = with pkgs; [
    noto-fonts
    noto-fonts-cjk-sans
    noto-fonts-color-emoji
    liberation_ttf
    fira-code
    fira-code-symbols
    material-design-icons
    mplus-outline-fonts.githubRelease
    dina-font
    proggyfonts
    terminus_font
    terminus_font_ttf
    termsyn
    font-awesome
    nerd-fonts.hack
    nerd-fonts.noto
    nerd-fonts.iosevka
    nerd-fonts.terminess-ttf
    siji
  ];

  time.timeZone = "Europe/Paris";

  i18n.defaultLocale = "en_US.UTF-8";

  i18n.extraLocaleSettings = {
    LC_ADDRESS = "fr_FR.UTF-8";
    LC_IDENTIFICATION = "fr_FR.UTF-8";
    LC_MEASUREMENT = "fr_FR.UTF-8";
    LC_MONETARY = "fr_FR.UTF-8";
    LC_NAME = "fr_FR.UTF-8";
    LC_NUMERIC = "fr_FR.UTF-8";
    LC_PAPER = "fr_FR.UTF-8";
    LC_TELEPHONE = "fr_FR.UTF-8";
    LC_TIME = "fr_FR.UTF-8";
  };

  nix = {
    settings = {
      auto-optimise-store = true;
      experimental-features = [
        "nix-command"
        "flakes"
      ];
      extra-substituters = [ "https://noctalia.cachix.org" ];
      extra-trusted-public-keys = [
        "noctalia.cachix.org-1:pCOR47nnMEo5thcxNDtzWpOxNFQsBRglJzxWPp3dkU4="
      ];
    };

    gc = {
      automatic = true;
      dates = "weekly";
      options = "--delete-older-than 7d";
    };

    package = pkgs.nixVersions.latest;
  };

  services.xserver.enable = true;

  services.xserver.xkb = {
    layout = "us";
    variant = "intl";
  };

  services.printing.enable = true;

  services.pulseaudio.enable = false;
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
  };

  services.libinput.enable = true;
  programs.zsh.enable = true;

  users.users.areas = {
    isNormalUser = true;
    description = "areas";
    extraGroups = [
      "networkmanager"
      "wheel"
      "docker"
    ];
    packages = [ ];
    shell = pkgs.zsh;
  };

  programs.firefox.enable = true;

  nixpkgs.config.allowUnfree = true;

  environment = {
    systemPackages =
      with pkgs;
      [
        vim
        wget
        curl
        kitty
      ]
      ++ extraGamingPackages;

    shells = with pkgs; [ zsh ];
  };

  networking.firewall = {
    enable = true;
    allowPing = false;
  };
}
