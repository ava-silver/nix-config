{ pkgs, ... }:
let
  # The Wireless debugging port changes on every toggle and reboot. Pairing is one-time; after
  # connecting, `adb tcpip` pins adbd to a fixed port until the next reboot.
  tv-adb = pkgs.writeShellApplication {
    name = "tv-adb";
    runtimeInputs = [ pkgs.android-tools ];
    text = ''
      usage() {
        echo "usage: tv-adb pair <pairing-port> <code>   (Wireless debugging > Pair device with pairing code)"
        echo "       tv-adb connect [port]               (Wireless debugging port; omit to reuse 5555)"
        exit 1
      }
      case "''${1:-}" in
        pair) [ $# -eq 3 ] || usage; adb pair "localhost:$2" "$3" ;;
        connect)
          adb connect "localhost:''${2:-5555}"
          if [ -n "''${2:-}" ]; then
            adb -s "localhost:$2" tcpip 5555
            sleep 2
            adb connect localhost:5555
          fi
          ;;
        *) usage ;;
      esac
    '';
  };
in
{
  imports = [ ../phone ];

  environment.packages = [ tv-adb ];

  # `just` reads this to pick the host on a droid device; phone is the default.
  home-manager.config.home.sessionVariables.NIX_DROID_HOST = "tv";
}
