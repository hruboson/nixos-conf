{ self, inputs, ... }: {
  flake.nixosModules.selfhostedTrilium =
    { config, ... }:
    let
      port = 33318;
      secondPort = 33319;
    in
    {
      # main instance
      services.trilium-server = {
        enable = true;
        host = "127.0.0.1";
        inherit port;
        dataDir = "/var/lib/trilium";
        instanceName = "Trilium notes";
      };

      # second instance
      containers.trilium-eliska = {
        autoStart = true;
        config = { ... }: {
          services.trilium-server = {
            enable = true;
            host = "127.0.0.1";
            port = secondPort;
            instanceName = "Trilium - Eliška";
          };
          system.stateVersion = config.system.stateVersion;
        };
      };

      selfhosted.services.trilium.port = port;
      selfhosted.services.eliska.port = secondPort;
    };
}
