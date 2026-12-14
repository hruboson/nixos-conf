{
  inputs = {
    # NIXOS
    nixpkgs.url = "github:nixos/nixpkgs/nixos-26.11";
    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixos-unstable";
    nixos-hardware = {
      url = "github:NixOS/nixos-hardware";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # CONFIG
    flake-parts.url = "github:hercules-ci/flake-parts";
    import-tree.url = "github:vic/import-tree"; # recursively imports the parts directory
    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nixvim = {
      url = "github:nix-community/nixvim/nixos-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };
	nix-flatpak.url = "github:gmodena/nix-flatpak/?ref=latest";
	sops-nix = {
	  url = "github:mic92/sops-nix";
	  inputs.nixpkgs.follows = "nixpkgs";
	};
    secrets = {
      url = "git+ssh://forgejo@forgejo.hrubos.dev:2222/hruboson/nixos-secrets.git?ref=main&shallow=1";
    };

    # DEVELOPMENT
    nvim-unity-sync = {
      url = "github:apyra/nvim-unity-sync";
      flake = false;
    };

    # APPS
    nixpkgs-krita5.url = "github:NixOS/nixpkgs/nixos-25.11";
    krita-tela = {
      url = "github:Hardiaus/Tela?ref=pyqt6-compat";
      flake = false;
    };
    krita-theme-creator = {
      url = "gitlab:freyalupen/theme-creator-extension?host=invent.kde.org";
      flake = false;
    };
    krita-brush-sizes-docker = {
      url = "github:hruboson/krita-brush-sizes-docker";
      flake = false;
    };
    krita-intermediate-palette = {
      url = "github:hruboson/improved-intermediate-palette?ref=pyqt6-fix";
      flake = false;
    };
    krita-pigment-o = {
      url = "github:negabakuru/Pigment.O";
      flake = false;
    };

    # SYSTEM
    bootvine = {
      url = "git+https://codeberg.org/wvhulle/bootvine";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nix-index-database = {
      url = "github:nix-community/nix-index-database";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # DESKTOPS
    mango = {
      url = "github:mangowm/mango";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    silentSDDM = {
      url = "github:uiriansan/SilentSDDM";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    snappy-switcher.url = "github:OpalAayan/snappy-switcher";
    #awww.url = "git+https://codeberg.org/LGFae/awww?tag=v0.11.2";
    wayland-desktop-icons.url = "github:hruboson/wayland-desktop-icons";
    /*plasma-manager = {
      url = "github:nix-community/plasma-manager";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };*/

    # ADDITIONAL DOTFILES

    # currently not used, nvim managed through nixvim
    #nvim-conf = {
    #	url = "github:hruboson/nvim-conf";
    #	flake = false;
    #};

    # SERVER
    # secret management through local-only repo (until I learn sops-nix)
    /*secrets = {
      url = "git+file:///home/hruon/nixos-conf/secrets"; # must be an absolute path
    };*/
    nix-minecraft = {
      url = "github:Infinidoge/nix-minecraft";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    youtarr-flake.url = "github:icebluerabbit/youtarr-flake";
	llama-cpp.url = "github:ggml-org/llama.cpp";

    # PERSONAL PROJECTS
    tropikey = {
      url = "github:hruboson/tropikey";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };
  outputs =
    inputs:
    inputs.flake-parts.lib.mkFlake { inherit inputs; } {
      imports = [
        inputs.home-manager.flakeModules.home-manager
        (inputs.import-tree [
          ./parts
          ./machines
        ])
      ];
    };
}
