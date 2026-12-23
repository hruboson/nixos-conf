{ self, inputs, ... }: {
  flake.nixosModules.cumulusConfiguration =
    {
      pkgs,
      lib,
      hostname,
      username,
      ...
    }:
    {
      imports = [
        self.nixosModules.cumulusHardware
        self.nixosModules.cumulusSystem
        self.nixosModules."user-${username}" or self.nixosModules.userDefault

        self.nixosModules.kitty
        self.nixosModules.appPackNetworking
        self.nixosModules.appPackDev
        self.nixosModules.servicesPackHomeserver

        self.nixosModules.selfhostedCore

        self.nixosModules.selfhostedAndroidCam
        self.nixosModules.selfhostedAudiobookshelf
        #self.nixosModules.selfhostedBentoPDF
        self.nixosModules.selfhostedCertificate
        self.nixosModules.selfhostedDeluge
        self.nixosModules.selfhostedForgejo
        self.nixosModules.selfhostedGlance
        self.nixosModules.selfhostedJellyfin
        self.nixosModules.selfhostedKomga
        self.nixosModules.selfhostedLinkwarden
        self.nixosModules.selfhostedMatrix
        self.nixosModules.selfhostedMinecraftServer
        self.nixosModules.selfhostedNextcloud
        self.nixosModules.selfhostedPaperless
        self.nixosModules.selfhostedPihole
        self.nixosModules.selfhostedPlikd
        self.nixosModules.selfhostedSuwayomi
        self.nixosModules.selfhostedTailscale
        self.nixosModules.selfhostedTandoor
        self.nixosModules.selfhostedThesis
        self.nixosModules.selfhostedTrilium
        self.nixosModules.selfhostedWordpress
        self.nixosModules.selfhostedYoutarr
      ];

      # enable nix commands and flakes
      nix.settings.experimental-features = [
        "nix-command"
        "flakes"
      ];
      programs.nh = {
        enable = true;
        clean.enable = true;
        clean.extraArgs = "--keep-since 4d --keep 3";
        flake = "/home/${username}/nixos-conf"; # sets NH_OS_FLAKE
      };

      nixpkgs.config.allowUnfree = true;

      selfhosted.domain = "hrubos.dev";
      selfhosted.lanIp = "192.168.2.192";
      selfhosted.tailscaleIp = "100.70.39.111";
      selfhosted.lanCidr = "192.168.2.0/24";

      environment.systemPackages = with pkgs; [
        ntfs3g
      ];

      programs.wayvnc.enable = true;
      security.polkit.enable = true;

      services.avahi = {
        enable = true;
        nssmdns4 = true;
        publish.enable = true;
        publish.domain = true;
        publish.addresses = true;
      };

      #TODO find a way to put this into modules
      services.postgresql = {
        enable = true;

        ensureUsers = [
          {
            name = "matrix-synapse";
            ensureDBOwnership = false;
          }
          {
            name = "linkwarden";
            ensureDBOwnership = false;
          }
          {
            name = "nextcloud";
            ensureDBOwnership = false;
          }
        ];

        ensureDatabases = [
          "linkwarden"
          "nextcloud"
        ];

        initialScript = pkgs.writeText "postgres-init.sql" ''
          -- Matrix Synapse MUST use C collation
          CREATE DATABASE "matrix-synapse"
          WITH OWNER = "matrix-synapse"
          ENCODING = 'UTF8'
          LC_COLLATE = 'C'
          LC_CTYPE = 'C'
          TEMPLATE = template0;

          -- Set database owners and collations
          ALTER DATABASE "matrix-synapse" OWNER TO "matrix-synapse";
          ALTER DATABASE "linkwarden" OWNER TO "linkwarden";
          ALTER DATABASE "nextcloud" OWNER TO "nextcloud";
        '';

        authentication = lib.mkOverride 10 ''
          local   all             all                                     trust
          host    all             all             127.0.0.1/32            trust
          host    all             all             ::1/128                 trust
        '';
      };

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
