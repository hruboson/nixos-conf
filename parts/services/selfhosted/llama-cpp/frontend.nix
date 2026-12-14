{ self, inputs, ... }:
{
  flake.nixosModules.selfhostedLlamaLocalFrontend =
    {
      config,
      lib,
      pkgs,
      username,
      ...
    }:
    let
      llamaCfg = config.services.llamaLocal;
      cfg = llamaCfg.librechat;

      registry = builtins.fromJSON (builtins.readFile ./models.json);
      modelName = if llamaCfg.model != null then llamaCfg.model else registry.default;

      waitLibrechat = pkgs.writeShellScript "wait-librechat" ''
        export PATH=${
          lib.makeBinPath [
            pkgs.coreutils
            pkgs.curl
          ]
        }
        for _ in $(seq 1 600); do
          kill -0 "$MAINPID" 2>/dev/null || { echo "librechat exited during startup" >&2; exit 1; }
          curl -sf -m 2 -o /dev/null http://127.0.0.1:${toString cfg.port}/health && exit 0
          sleep 1
        done
        echo "librechat did not become healthy in time" >&2
        exit 1
      '';

      aiOffPage = pkgs.writeTextDir "ai-off.html" /* html */ ''
        <!doctype html>
        <html lang="en">
          <head>
            <meta charset="utf-8" />
            <meta name="viewport" content="width=device-width, initial-scale=1" />
            <meta http-equiv="refresh" content="5" />
            <title>The AI is not running</title>
            <style>
              :root {
                --primary-yellow: #ffca28;
                --bg-color: #141415;
                --text-muted: darkgray;
              }
              body {
                background-color: var(--bg-color);
                font-family:
                  system-ui,
                  -apple-system,
                  sans-serif;
                color: white;
                margin: 0;
                min-height: 100vh;
                display: flex;
                flex-direction: column;
                align-items: center;
                justify-content: center;
              }
              .container {
                text-align: center;
                padding: 2rem;
              }
              .h1 {
                font-size: 3rem;
                color: white;
                margin-bottom: 1rem;
                position: relative;
                display: inline-block;
              }
              .h1::before {
                content: "<";
                color: var(--primary-yellow);
              }
              .h1::after {
                content: ">";
                color: var(--primary-yellow);
              }
              p {
                font-size: 1.1rem;
                color: white;
                margin-bottom: 1rem;
              }
              p.text-muted {
                color: var(--text-muted);
                font-size: 0.9rem;
              }
              code {
                font-family: "Consolas", "Monaco", monospace;
                font-size: 1.2em;
                padding: 0.3em 0.6em;
                border-radius: 0.4em;
                background: rgba(255, 202, 40, 0.1);
                color: var(--primary-yellow);
              }
              .loader {
                margin-top: 2rem;
                color: var(--primary-yellow);
                font-size: 0.9rem;
                opacity: 0.7;
              }
            </style>
          </head>
          <body>
            <div class="container">
              <h1 class="h1">The AI is not running</h1>
              <p>Turn it on by running this in your terminal:</p>
              <code>AIOn</code>
              <p class="text-muted">
                This page will reload automatically when the AI is ready.
              </p>
            </div>
          </body>
        </html>
      '';
    in
    {
      ###### Options -----------------------------------------------

      options.services.llamaLocal.librechat = {
        enable = lib.mkEnableOption "LibreChat web UI for the local llama server";
        domain = lib.mkOption {
          type = lib.types.str;
          default = "ai.local";
        };
        port = lib.mkOption {
          type = lib.types.port;
          default = 3080;
        };
        allowRegistration = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Set to false after creating your account.";
        };
        openFirewall = lib.mkOption {
          type = lib.types.bool;
          default = false;
        };
      };


      ###### Config -----------------------------------------------

      config = lib.mkIf cfg.enable {

        # ai.local DNS resolve
        networking.hosts."127.0.0.1" = [ cfg.domain ];
        networking.firewall.allowedTCPPorts = lib.mkIf cfg.openFirewall [ 80 ];

        services.nginx = {
          enable = true;
          virtualHosts.${cfg.domain}.locations = {
            "/" = {
              proxyPass = "http://127.0.0.1:${toString cfg.port}";
              proxyWebsockets = true;
              extraConfig = ''
                proxy_buffering off;
                proxy_read_timeout 3600s;
                client_max_body_size 50m;
                error_page 502 503 504 =200 /ai-off.html;
              '';
            };
            "= /ai-off.html" = {
              root = "${aiOffPage}";
              extraConfig = ''
                internal;
                add_header Cache-Control "no-store" always;
              '';
            };
          };
        };

        services.librechat = {
          enable = true;
          enableLocalDB = true;
          env = {
            HOST = "127.0.0.1";
            PORT = toString cfg.port;
            ALLOW_REGISTRATION = toString cfg.allowRegistration;
            DOMAIN_CLIENT = "http://${cfg.domain}";
            DOMAIN_SERVER = "http://${cfg.domain}";
            ENDPOINTS = "custom";
          };
          credentials = {
            CREDS_KEY = config.sops.secrets."librechat_creds_key".path;
            CREDS_IV = config.sops.secrets."librechat_creds_iv".path;
            JWT_SECRET = config.sops.secrets."librechat_jwt_secret".path;
            JWT_REFRESH_SECRET = config.sops.secrets."librechat_refresh_secret".path;
          };
          settings = {
            version = "1.2.8";
            cache = true;
            endpoints.custom = [
              {
                name = "Local llama";
                apiKey = "none";
                baseURL = "http://127.0.0.1:${toString llamaCfg.port}/v1";
                models = {
                  default = [ modelName ];
                  fetch = true;
                };
                titleConvo = true;
                titleModel = "current_model";
              }
            ];
          };
        };

        # don't start at boot – the `ai on` script starts them
        systemd.services.librechat.wantedBy = lib.mkForce [ ];
        systemd.services.mongodb.wantedBy = lib.mkForce [ ];
        systemd.services.librechat.serviceConfig.ExecStartPost = "${waitLibrechat}";

        # let your user start/stop them without sudo
        security.polkit.enable = true;
        security.polkit.extraConfig = ''
          polkit.addRule(function(action, subject) {
            if (action.id == "org.freedesktop.systemd1.manage-units" &&
                subject.user == "${username}" &&
                [
                  "librechat.service",
                  "mongodb.service"
                ].indexOf(action.lookup("unit")) >= 0) {
              return polkit.Result.YES;
            }
          });
        '';
      };
    };
}
