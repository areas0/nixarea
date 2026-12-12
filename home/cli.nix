# Headless / CLI-only home profile. Shared by the desktop hosts (via home.nix) and by the
# standalone `homeConfigurations.areas-wsl` output. Must not depend on stylix, Wayland or any GUI.
{
  pkgs,
  pkgs-unstable,
  claude-code,
  additionalConfig,
  ...
}:
{
  imports = [
    ./programs/git.nix
    ./programs/btop.nix
    ./shell/zsh.nix
    ./shell/zoxide.nix
    ./shell/fzf.nix
    ./shell/starship.nix
    ./shell/k9s.nix
    ./editor
  ];

  home.username = "areas";
  home.homeDirectory = "/home/areas";
  home.stateVersion = "24.05";

  nixpkgs.config.allowUnfree = true;

  home.packages = [
    # DevOps / Cloud
    pkgs.git
    pkgs.argocd
    pkgs.argo-workflows
    pkgs.awscli2
    pkgs.azure-cli
    pkgs.circleci-cli
    pkgs.dig
    pkgs.helm-ls

    # Kubernetes
    pkgs-unstable.kubectl
    pkgs-unstable.kubernetes-helm
    pkgs-unstable.kubectx
    pkgs-unstable.kubectl-neat
    pkgs-unstable.kubectl-node-shell
    pkgs-unstable.kubectl-view-secret
    pkgs-unstable.kube-linter
    pkgs-unstable.kubectl-cnpg
    # hammer + kubectl-stack / kubectl-ctx / kubectl-client are work-only.
    # Added via workConfig.additionalPackages.

    pkgs-unstable.talosctl

    # CLI tools
    pkgs.postgresql
    pkgs.terraform-docs
    pkgs.yarn
    pkgs.tree
    pkgs.bat
    pkgs.file
    pkgs.coreutils
    pkgs.gnugrep
    pkgs.ranger
    pkgs.unzip
    pkgs.bc
    pkgs.teleport_15
    pkgs.pre-commit

    # Nix
    pkgs.nixfmt
    pkgs.nixfmt-tree

    # Node
    pkgs.nodejs # provides the npm CLI
    pkgs.markdownlint-cli

    # C/C++
    pkgs.gnumake
    pkgs.clang-tools
    pkgs.gcc.out
    pkgs.glib.out

    # JSON/YAML
    pkgs.jq
    pkgs.yq

    # Databases
    pkgs.sqlite # sqlite3 CLI, required by the claude-carbon statusline and hooks

    # Git/GitHub
    pkgs.gh

    # Hashicorp
    pkgs-unstable.terraform
    pkgs-unstable.vault-bin
    pkgs.terraform-ls

    pkgs.openssl

    # Python
    pkgs.python313

    # Go
    pkgs.go
    pkgs.gopls
    pkgs.golint

    # Rust
    pkgs.cargo
    pkgs.rustc

    # .NET
    pkgs.dotnetCorePackages.dotnet_8.runtime

    # Containers
    pkgs.buildah

    # 1Password
    pkgs._1password-cli

    claude-code.packages.x86_64-linux.default

    pkgs.fastfetch

    pkgs-unstable.nvd
    pkgs.rtk
  ]
  ++ additionalConfig.additionalPackages;

  home.sessionVariables = {
    EDITOR = "vim";
    SHELL = "zsh";
  };

  programs.home-manager.enable = true;
}
