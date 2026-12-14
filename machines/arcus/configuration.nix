{ self, inputs, ... }: {
  flake.nixosModules.arcusConfiguration =
    {
      pkgs,
      lib,
      hostname,
      username,
      ...
    }:
    {
      imports = [
        self.nixosModules.arcusHardware
        self.nixosModules.arcusSystem
		self.nixosModules."user-${username}" or self.nixosModules.userDefault

		self.nixosModules.desktopOptions
        self.nixosModules.mango

        self.nixosModules.kitty
        self.nixosModules.appPack3D
        self.nixosModules.appPackAndroid
        self.nixosModules.appPackDev
        self.nixosModules.appPackDesktop
        self.nixosModules.appPackDrawing
        self.nixosModules.appPackNetworking
        self.nixosModules.appPackSysutils
        self.nixosModules.appPackGames
        self.nixosModules.appPackEducation
        self.nixosModules.appPackRazer

        self.nixosModules.samsungBuds

        self.nixosModules.servicesPackHomeserver
        self.nixosModules.servicesBluetooth
        self.nixosModules.servicesDisks
        self.nixosModules.servicesTropikey
        self.nixosModules.servicesSSH

		self.nixosModules.selfhostedLlamaLocal
      ];

      # enable nix commands and flakes
      nix.settings.experimental-features = [
        "nix-command"
        "flakes"
      ];
      nixpkgs.config.allowUnfree = true;

      programs.nh = {
        enable = true;
        clean.enable = true;
        clean.extraArgs = "--keep-since 4d --keep 3";
        flake = "/home/${username}/nixos-conf"; # sets NH_OS_FLAKE
      };

      desktops.session = "mango";
      desktops.mango = {
        monitors = ''
          monitor_rule=name:DP-2,width:2560,height:1440,refresh:144,x:1440,y:1080,scale:1
          monitor_rule=name:HDMI-A-1,width:1920,height:1080,refresh:60,x:1440,y:0,scale:1
          monitor_rule=name:HDMI-A-2,width:2560,height:1440,refresh:60,x:0,y:0,scale:1,rr:1
        '';
        windowRules = [
          "app_id:^discord$,monitor:HDMI-A-2,tags:1"
          "app_id:^vesktop$,monitor:HDMI-A-2,tags:1"
          "app_id:^(im\\.fluffychat\\.Fluffychat|fluffychat)$,monitor:HDMI-A-2,tags:1"
        ];

        autostart = ''
            vesktop &
            fluffychat &
        '';
      };
      desktops.waybar.showRotateScript = true;
      desktops.lockscreen.background = pkgs.fetchurl {
        name = "ocean_dark_coral.jpg";
        url = "https://raw.githubusercontent.com/hruboson/wallpapers/refs/heads/main/ocean/ocean_dark_coral.jpg";
        hash = "sha256-7Am33XEVVREqtK+8eQU0kKSk05i6UmtUkqgYw6IqrZ0=";
      };

      desktops.lockscreen.profilePicture = pkgs.fetchurl {
        name = "hruon_logo.jpg";
        url = "https://raw.githubusercontent.com/hruboson/wallpapers/main/logos/logos_inversion.png";
        hash = "sha256-7oa2vQaWmsQ+evWES1XNVBfI///McOv+J/9urFN1kEM=";
      };

      # fix sddm multimonitor setup
      services.xserver.displayManager.setupCommands = ''
        ${pkgs.xrandr}/bin/xrandr --output DP-2 --auto --primary
        ${pkgs.xrandr}/bin/xrandr --output HDMI-A-1 --off
        ${pkgs.xrandr}/bin/xrandr --output HDMI-A-2 --off
      '';

      services.llamaLocal = {
        enable = true;
        librechat.enable = true;
      };

      ## SOUND
      services.pulseaudio.enable = false;
      security.rtkit.enable = true;
      services.pipewire.enable = true;

      ## TOUCHPAD
      services.libinput.enable = true;

      # LOCALES
      console = {
        font = "Lat2-Terminus16";
        keyMap = "cz-qwertz";
      };
      time.timeZone = "Europe/Prague";

      i18n.defaultLocale = "en_US.UTF-8";
      i18n.extraLocaleSettings = {
        LC_ADDRESS = "cs_CZ.UTF-8";
        LC_IDENTIFICATION = "cs_CZ.UTF-8";
        LC_MEASUREMENT = "cs_CZ.UTF-8";
        LC_MONETARY = "cs_CZ.UTF-8";
        LC_NAME = "cs_CZ.UTF-8";
        LC_NUMERIC = "cs_CZ.UTF-8";
        LC_PAPER = "cs_CZ.UTF-8";
        LC_TELEPHONE = "cs_CZ.UTF-8";
        LC_TIME = "cs_CZ.UTF-8";
      };

      environment.systemPackages = (
        with pkgs;
        [
          droidcam
        ]
      );

      # NETWORK
      #networking.networkmanager.enable = true;  # Easiest to use and most distros use this by default.
      networking.firewall.enable = true;

      # Enable the OpenSSH daemon and ssh-agent with keys
      services.openssh.enable = true;
      programs.ssh.startAgent = true;

      # MISC
      programs.nix-ld.enable = true;

      # if build is too slow change this line to nix.optimise.automatic = true;
      nix.settings.auto-optimise-store = true; # optimise /nix/store space

      # garbage collector
      # --- now handled by nh
      /*
        nix.gc = {
          automatic = true;
          options = "--delete-older-than 14d";
        };
      */
    };
}
