{ self, inputs, ... }: {
  flake.nixosModules.appPackDev =
    {
      config,
      lib,
      pkgs,
      username,
      ...
    }:
    {
      imports = [
        self.nixosModules.nvim
        inputs.nix-index-database.nixosModules.nix-index
      ];

      environment.systemPackages = with pkgs; [
        bat

        gh
        libgcc
        neovide
        filezilla
        mc

        jujutsu
        lazyjj

        poedit

        hydra-check
        devenv
      ];

      virtualisation.docker.enable = true;
      programs.nix-index-database.comma.enable = true;
      environment.shellAliases.mc = "mc --nosubshell";

      home-manager.users.${username} = {
        programs.lazygit.enable = true;
        programs.git = {
          enable = true;
          lfs.enable = true;
          /*
            Add settings in your user module
            settings = { ... };
          */
        };
		
        # File types -> app associations
        # mimetype.io/all-types
        xdg.mimeApps = {
          enable = true;
          defaultApplications = {
            "text/plain" = "neovide.desktop";
            "application/x-zerosize" = "neovide.desktop";
          };
        };
      };
    };
}
