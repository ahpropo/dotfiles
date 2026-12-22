{ pkgs, lib, ... }:
let
  blenderFlake = builtins.getFlake "path:${toString ./flakes/blender}";
in
{
  nixpkgs.config.allowUnfree = true;
  targets.genericLinux.enable = true;

  # This value determines the Home Manager release that your configuration is
  # compatible with. This helps avoid breakage when a new Home Manager release
  # introduces backwards incompatible changes.
  #
  # You should not change this value, even if you update Home Manager. If you do
  # want to update the value, then make sure to first check the Home Manager
  # release notes.
  home.stateVersion = "25.05"; # Please read the comment before changing.

  home.packages = with pkgs; [ 
    obsidian
    spotify
    discord
    firefox
    google-chrome
    haruna
    davinci-resolve
    kdePackages.kolourpaint
    (blenderFlake.lib.mkBlender { inherit pkgs; })

    # Neovim dependencies
    ripgrep
    fd
    gnumake
    gcc
    unzip
    curl
    nodejs
    go
    ruby
    fzf
    wl-clipboard


    # Languages dictionaries
    hunspell
    hunspellDicts.en_US
    hunspellDicts.fr-moderne

    # Fonts
    cascadia-code
    noto-fonts
    noto-fonts-cjk-sans
    noto-fonts-color-emoji
    liberation_ttf
    fira-code
    fira-code-symbols
    mplus-outline-fonts.githubRelease
    dina-font
    fastfetch
  ];

  home.shellAliases = {
    vi = "nvim";
    vim = "nvim";
  };

  fonts.fontconfig.enable = true;

  programs.fish = {
      enable = true;
  };

  xdg.configFile."fish" = {
    source = lib.mkForce ./fish;
    recursive = true;
  };

  programs.ghostty = {
    enable = true;
    enableFishIntegration = true;
    settings = {
      command = "${pkgs.fish}/bin/fish";
    };
  };

  programs.obs-studio = {
    enable = true;
    plugins = with pkgs.obs-studio-plugins; [
      obs-pipewire-audio-capture
      obs-multi-rtmp
    ];
  };

  programs.claude-code = {
      enable = true;
  };

  programs.ssh = {
    enable = true;
    enableDefaultConfig = false;

    settings = {
      "*" = {
        AddKeysToAgent = "yes";
      };
      "github.com" = {
        hostname = "github.com";
        user = "git";
        identityFile = "~/.ssh/github";
        identitiesOnly = true;
      };
    };
  };
}
