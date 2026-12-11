{ self, inputs, ... }: {
  flake.nixosModules.appPackGames =
    {
      config,
      lib,
      pkgs,
      username,
      ...
    }:
    {
      imports = [
        self.nixosModules.gamesExeTool
      ];

      environment.systemPackages =
        with pkgs;
        let
          heroicWithExtras = pkgs.heroic.override {
            extraPkgs =
              pkgs': with pkgs'; [
                gamescope
                gamemode
                wineWow64Packages.stable
                winetricks
              ];
          };
        in
        [
          heroicWithExtras # epic games + steam + gog in one app
          bottles # can run windows games if you have the .exe file
          protontricks # install winetricks verbs (vcrun, dotnet, etc) into a game's proton prefix
        ];

      programs.gamemode.enable = true;
      programs.gamescope.enable = true;
      programs.steam = {
        enable = true;
        remotePlay.openFirewall = true;
        dedicatedServer.openFirewall = true;
        extraCompatPackages = with pkgs; [
          proton-ge-bin
        ];

        # VR settings
        package = lib.mkDefault (
          pkgs.steam.override (prev: {
            extraEnv = {
              PRESSURE_VESSEL_FILESYSTEMS_RW = "$XDG_RUNTIME_DIR/wivrn/comp_ipc";
            }
            // (prev.extraEnv or { });
          })
        );
      };
      hardware.steam-hardware.enable = true;
      hardware.xone.enable = true;

      home-manager.users.${username} =
        {
          config,
          osConfig,
          pkgs,
          ...
        }:
        {
          # File types -> app associations
          # mimetype.io/all-types
          xdg.mimeApps = {
            enable = true;
            defaultApplications = {

            };
          };
        };
    };
}
