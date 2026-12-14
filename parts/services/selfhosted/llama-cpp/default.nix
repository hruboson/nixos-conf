{ self, inputs, ... }: {
  flake.nixosModules.selfhostedLlamaLocal =
    {
      config,
      lib,
      pkgs,
      username,
      ...
    }:
    let
      cfg = config.services.llamaLocal;
      registry = builtins.fromJSON (builtins.readFile ./models.json);

      modelName = if cfg.model != null then cfg.model else registry.default;
      entry = registry.models.${modelName};
      spec = if builtins.isString entry then { path = entry; } else entry;

      package = cfg.package;

      probeHost =
        if
          builtins.elem cfg.host [
            "0.0.0.0"
            "::"
          ]
        then
          "127.0.0.1"
        else
          cfg.host;

      probeUrl = "http://${probeHost}:${toString cfg.port}";
      lc = cfg.librechat;
      llamaUnit = "${cfg.unitName}.service";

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

      # local AI control
      aiCtl = pkgs.writeShellScriptBin "ai" ''
        user="systemctl --user"
        sys="systemctl"
        case "''${1:-toggle}" in
          on)
            $user start ${llamaUnit} \
              && $sys start mongodb.service \
              && $sys start librechat.service \
              && echo "LibreChat: http://${lc.domain}" ;;
          off)
            $sys stop librechat.service
            $sys stop mongodb.service
            $user stop ${llamaUnit} ;;
          toggle)
            if $user is-active --quiet ${llamaUnit}; then exec "$0" off; else exec "$0" on; fi ;;
          status)
            $user --no-pager status ${llamaUnit}
            $sys --no-pager status librechat.service mongodb.service ;;
          *)
            echo "usage: ai [on|off|toggle|status]" >&2; exit 1 ;;
        esac
      '';

      waitForHealth = pkgs.writeShellScript "llama-wait-health" ''
        export PATH=${
          lib.makeBinPath [
            pkgs.coreutils
            pkgs.curl
          ]
        }
        for _ in $(seq 1 ${toString cfg.startupTimeoutSeconds}); do
          kill -0 "$MAINPID" 2>/dev/null || { echo "llama-server exited during startup" >&2; exit 1; }
          curl -sf -m 2 -o /dev/null ${probeUrl}/health && exit 0
          sleep 1
        done
        echo "llama-server did not become healthy in time" >&2
        exit 1
      '';

      waitLibrechat = pkgs.writeShellScript "wait-librechat" ''
        export PATH=${
          lib.makeBinPath [
            pkgs.coreutils
            pkgs.curl
          ]
        }
        for _ in $(seq 1 600); do
          kill -0 "$MAINPID" 2>/dev/null || { echo "librechat exited during startup" >&2; exit 1; }
          curl -sf -m 2 -o /dev/null http://127.0.0.1:${toString lc.port}/health && exit 0
          sleep 1
        done
        echo "librechat did not become healthy in time" >&2
        exit 1
      '';

      idleWatcher = pkgs.writeShellScript "llama-idle-watcher" ''
        export PATH=${
          lib.makeBinPath [
            pkgs.curl
            pkgs.gawk
            pkgs.gnugrep
            pkgs.coreutils
          ]
        }
        limit=$(( ${toString cfg.idleStopMinutes} * 60 ))
        last=$(date +%s)
        prev=""
        while sleep 60; do
          m=$(curl -sf -m 5 ${probeUrl}/metrics) || continue
          cur=$(echo "$m" | grep -E '^llamacpp:(prompt_tokens_total|tokens_predicted_total) ' | awk '{s+=$2} END{print s+0}')
          busy=$(echo "$m" | awk '/^llamacpp:requests_processing /{print $2}')
          busy=''${busy:-0}
          if [ "$cur" != "$prev" ] || [ "''${busy%.*}" != "0" ]; then
            last=$(date +%s)
            prev=$cur
          fi
          if [ $(( $(date +%s) - last )) -ge "$limit" ]; then
            echo "idle for ${toString cfg.idleStopMinutes} min, stopping llama-server"
            ${config.systemd.package}/bin/systemctl --user stop ${llamaUnit}
            ${config.systemd.package}/bin/systemctl stop librechat.service
            ${config.systemd.package}/bin/systemctl stop mongodb.service
            exit 0
          fi
        done
      '';
    in
    {
      options.services.llamaLocal = {
        enable = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Define the on-demand llama.cpp server (systemd user service).";
        };

        model = lib.mkOption {
          type = lib.types.nullOr lib.types.str;
          default = null;
          example = "gemma-3-12b";
          description = "Key from models.json. null = use the file's \"default\".";
        };

        backend = lib.mkOption {
          type = lib.types.enum [
            "vulkan"
            "rocm"
          ];
          default = "vulkan";
          description = "GPU backend for llama.cpp.";
        };

        package = lib.mkOption {
          type = lib.types.package;
          default = inputs.llama-cpp.packages.${pkgs.stdenv.hostPlatform.system}.${cfg.backend};
          defaultText = lib.literalExpression "inputs.llama-cpp.packages.<system>.<backend>";
          description = "llama-cpp package (already backend-specific).";
        };

        unitName = lib.mkOption {
          type = lib.types.str;
          default = "llama-server";
          description = "systemd user unit name (without .service).";
        };

        host = lib.mkOption {
          type = lib.types.str;
          default = "127.0.0.1";
          description = ''
            Bind address. There is no authentication, so only change this
            if you understand who can reach the port.
          '';
        };

        port = lib.mkOption {
          type = lib.types.port;
          default = 11838;
        };

        url = lib.mkOption {
          type = lib.types.str;
          readOnly = true;
          default = "http://${probeHost}:${toString cfg.port}";
          description = "Base URL of the server, for use by other config (editor plugins etc).";
        };

        gpuLayers = lib.mkOption {
          type = lib.types.either lib.types.int lib.types.str;
          default = 99;
          description = "Value for -ngl (99 or \"all\" = offload everything). Per-model override in models.json.";
        };

        contextSize = lib.mkOption {
          type = lib.types.int;
          default = 16384;
          description = "Total context (-c), shared across parallel slots. Per-model override in models.json.";
        };

        parallel = lib.mkOption {
          type = lib.types.ints.positive;
          default = 1;
          description = "Parallel slots (--parallel). 1 keeps the whole context for a single user.";
        };

        jinja = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Pass --jinja (apply the model's chat template; needed for tool calling).";
        };

        extraArgs = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [ ];
          example = [
            "-fa"
            "on"
            "--cache-type-k"
            "q8_0"
          ];
          description = "Extra llama-server arguments, appended last (after per-model extraArgs).";
        };

        environment = lib.mkOption {
          type = lib.types.attrsOf lib.types.str;
          default = { };
          example = {
            HSA_OVERRIDE_GFX_VERSION = "11.0.0";
          };
          description = "Extra environment variables for the server process.";
        };

        startupTimeoutSeconds = lib.mkOption {
          type = lib.types.int;
          default = 300;
          description = "`systemctl --user start` blocks until /health is OK or this many seconds pass.";
        };

        idleStopMinutes = lib.mkOption {
          type = lib.types.nullOr lib.types.ints.positive;
          default = null;
          example = 60;
          description = "Stop the server after this many idle minutes. null = never.";
        };

        librechat = {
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
      };

      config = lib.mkIf cfg.enable {
        assertions = [
          {
            assertion = registry.models ? ${modelName};
            message = "services.llamaLocal.model = \"${modelName}\" is not in models.json (available: ${lib.concatStringsSep ", " (builtins.attrNames registry.models)})";
          }
        ];

        environment.systemPackages = [
          aiCtl
          (pkgs.writeShellScriptBin "AIOn" "exec ${aiCtl}/bin/ai on")
          (pkgs.writeShellScriptBin "AIOff" "exec ${aiCtl}/bin/ai off")
          (pkgs.writeShellScriptBin "AIToggle" "exec ${aiCtl}/bin/ai toggle")
        ];

        # ai.local resolve
        networking.hosts."127.0.0.1" = [ lc.domain ];
        networking.firewall.allowedTCPPorts = lib.mkIf lc.openFirewall [ 80 ];

        services.nginx = {
          enable = true;
          virtualHosts.${lc.domain}.locations = {
            "/" = {
              proxyPass = "http://127.0.0.1:${toString lc.port}";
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

        systemd.user.services.${cfg.unitName} = {
          description = "llama.cpp server (${modelName}, ${cfg.backend})";
          wantedBy = [ ];
          environment = cfg.environment;
          unitConfig = {
            StartLimitIntervalSec = 600;
            StartLimitBurst = 3;
          };
          serviceConfig = {
            ExecStart = lib.escapeShellArgs (
              [
                "${package}/bin/llama-server"
                "--model"
                spec.path
                "--host"
                cfg.host
                "--port"
                (toString cfg.port)
                "-ngl"
                (toString (spec.gpuLayers or cfg.gpuLayers))
                "-c"
                (toString (spec.contextSize or cfg.contextSize))
                "--parallel"
                (toString cfg.parallel)
              ]
              ++ lib.optional cfg.jinja "--jinja"
              ++ lib.optional (cfg.idleStopMinutes != null) "--metrics"
              ++ (spec.extraArgs or [ ])
              ++ cfg.extraArgs
            );
            ExecStartPre = pkgs.writeShellScript "check-model" ''
              if [ ! -f ${lib.escapeShellArg spec.path} ]; then
                echo "ERROR: Model file ${spec.path} not found." >&2
                exit 1
              fi
            '';
            ExecStartPost = "${waitForHealth}";
            TimeoutStartSec = cfg.startupTimeoutSeconds + 30;
            Restart = "on-failure";
            RestartSec = 5;
          };
        };

        systemd.user.services.llama-server-idle = lib.mkIf (cfg.idleStopMinutes != null) {
          description = "Stop llama-server after ${toString cfg.idleStopMinutes} idle minutes";
          wantedBy = [ "${cfg.unitName}.service" ];
          bindsTo = [ "${cfg.unitName}.service" ];
          after = [ "${cfg.unitName}.service" ];
          serviceConfig.ExecStart = "${idleWatcher}";
        };

        services.librechat = {
          enable = true;
          enableLocalDB = true;
          env = {
            HOST = "127.0.0.1";
            PORT = lc.port;
            ALLOW_REGISTRATION = lc.allowRegistration;
            DOMAIN_CLIENT = "http://${lc.domain}";
            DOMAIN_SERVER = "http://${lc.domain}";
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
                baseURL = "http://127.0.0.1:${toString cfg.port}/v1";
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

        # don't start at boot, `ai on` starts them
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
