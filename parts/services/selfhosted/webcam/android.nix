{ self, inputs, ... }:
{
  flake.nixosModules.selfhostedAndroidCam =
    { config, lib, pkgs, ... }:
    let
      videoNr = 10;
      device = "/dev/video${toString videoNr}";
    in
    {
      sops.secrets.go2rtc_pass.restartUnits = [ "go2rtc.service" ];
      sops.templates."go2rtc-env" = {
        content = "GO2RTC_PASSWORD=${config.sops.placeholder.go2rtc_pass}";
        restartUnits = [ "go2rtc.service" ];
      };

      # Virtual webcam that scrcpy writes into
      boot.extraModulePackages = [ config.boot.kernelPackages.v4l2loopback ];
      boot.kernelModules = [ "v4l2loopback" ];
      boot.extraModprobeConfig = ''
        options v4l2loopback video_nr=${toString videoNr} card_label=AndroidCam exclusive_caps=1
      '';

      users.groups.androidcam = { };
      users.users.androidcam = {
        isSystemUser = true;
        group = "androidcam";
        extraGroups = [ "video" ];
      };

      # Give the service access to any phone with USB debugging enabled
      services.udev.extraRules = ''
        SUBSYSTEM=="usb", ENV{ID_USB_INTERFACES}=="*:ff4201:*", GROUP="androidcam", MODE="0660"
      '';

      environment.systemPackages = [ pkgs.android-tools pkgs.scrcpy ];

      # Waits for the phone, streams its camera, and waits again after unplugging
      systemd.services.android-cam = {
        description = "Android phone camera to v4l2loopback";
        wantedBy = [ "multi-user.target" ];
        after = [ "systemd-modules-load.service" ];
        path = [ pkgs.android-tools pkgs.scrcpy ];
        environment.HOME = "/var/lib/android-cam"; # adb key is kept here
        serviceConfig = {
          User = "androidcam";
          Group = "androidcam";
          StateDirectory = "android-cam";
          Restart = "always";
          RestartSec = 5;
        };
        script = ''
          while true; do
            adb wait-for-usb-device
            scrcpy --select-usb \
              --video-source=camera --camera-facing=back \
              --camera-ar=16:9 --max-size=1024 --camera-fps=20 \
              --video-bit-rate=4M \
              --no-audio --no-window --no-playback \
              --v4l2-sink=${device} || true
            sleep 3
          done
        '';
      };

      services.go2rtc = {
        enable = true;
        settings = {
          api = {
            listen = "127.0.0.1:1984"; # only reachable through Caddy
            username = "admin";
            password = "\${GO2RTC_PASSWORD}";
            local_auth = true; # Caddy connects from localhost
          };
          rtsp.listen = "127.0.0.1:8554";
          webrtc.listen = ":8555";
          # ffmpeg only runs while someone is watching
          streams.phone = "exec:${pkgs.ffmpeg}/bin/ffmpeg -hide_banner -use_wallclock_as_timestamps 1 -f v4l2 -i ${device} -c:v libx264 -preset ultrafast -tune zerolatency -pix_fmt yuv420p -r 20 -g 20 -maxrate 2M -bufsize 1M -rtsp_transport tcp -f rtsp {output}";
        };
      };

      systemd.services.go2rtc.serviceConfig = {
        SupplementaryGroups = [ "video" ];
        EnvironmentFile = config.sops.templates."go2rtc-env".path;
      };

      # WebRTC media goes directly to go2rtc, not through Caddy
      networking.firewall.allowedTCPPorts = [ 8555 ];
      networking.firewall.allowedUDPPorts = [ 8555 ];

      selfhosted.services.kamera = {
        port = 1984;
        extraCaddyConfig = ''
          # opening the bare address goes straight to the camera
          redir /cam /stream.html?src=phone&mode=mse

          # add mode=mse to stream links that don't specify a mode
          @nomode {
            path /stream.html
            not query mode=*
          }
          redir @nomode /stream.html?{query}&mode=mse
        '';
      };
    };
}

