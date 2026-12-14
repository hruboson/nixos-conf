{ self, inputs, ... }: {
  flake.nixosModules.aiWidget =
    {
      config,
      lib,
      pkgs,
      username,
      ...
    }:
    let
      aiWidget = pkgs.stdenv.mkDerivation {
        name = "ai-qs-widget";
        src = ./.;
        installPhase = ''
          mkdir -p $out
          cp ${./widget.qml} $out/shell.qml
        '';
      };

      aiWidgetToggle = pkgs.writeShellScriptBin "ai-widget-toggle" ''
        if ${pkgs.quickshell}/bin/qs --config ${aiWidget} ipc call ai-widget toggle 2>/dev/null; then
          exit 0
        fi
        ${pkgs.quickshell}/bin/qs --config ${aiWidget} &
      '';
    in
    {
      options.desktops.components.aiWidget = {
        enable = lib.mkEnableOption "AI Control quickshell widget";

        showInWaybar = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Add an AI status button to waybar";
        };
      };

      config = lib.mkIf config.desktops.components.aiWidget.enable {
        environment.systemPackages = with pkgs; [
          aiWidgetToggle
          quickshell
        ];

        desktops.waybar.config = lib.mkIf config.desktops.components.aiWidget.showInWaybar {
          "custom/ai" = {
            format = "󰚩";
            tooltip = true;
            tooltip-format = "Local AI (Toggle Widget)";
            on-click = "ai-widget-toggle";
          };
        };
      };
    };
}
