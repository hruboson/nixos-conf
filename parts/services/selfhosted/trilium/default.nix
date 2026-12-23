{ self, inputs, ... }: {
  flake.nixosModules.selfhostedTrilium =
    {
      config,
      lib,
      pkgs,
      username,
      ...
    }:
    let
      port = 33318;
      dataDir = "/var/lib/trilium";
    in
    {
      services.trilium-server = {
        enable = true;
        host = "127.0.0.1";
        port = port;
        dataDir = dataDir;
        instanceName = "Trilium notes";
      };

      selfhosted.services.trilium.port = port;
    };
}
