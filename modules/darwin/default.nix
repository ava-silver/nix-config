{ host, lib, ... }:
{
  imports = [ ../common ];

  system.primaryUser = host.user;
  users.users.${host.user}.home = "/Users/${host.user}";
  home-manager = {
    useGlobalPkgs = true;
    users.${host.user} = {
      imports = [
        ../home
        ../home/desktop.nix
      ];
      home.sessionVariables.DOCKER_HOST = "unix:///Users/${host.user}/.colima/default/docker.sock";
    };
  };

  nixpkgs.config.allowUnfreePredicate = pkg: lib.getName pkg == "discord";

  determinateNix.enable = true;
  # The Determinate installer writes this file, and nix-darwin aborts rather than overwrite it.
  system.activationScripts.preActivation.text = ''
    [ -L /etc/nix/nix.custom.conf ] || rm -f /etc/nix/nix.custom.conf
  '';

  # Rex has no Homebrew cask, so install the stable app once; Sparkle updates it after that.
  # Owned by the user so Sparkle can replace it. Non-fatal: if offline, switch again once connected.
  system.activationScripts.postActivation.text = ''
    if [ ! -d /Applications/Rex.app ]; then
      echo "installing Rex..."
      tmp=$(mktemp -d)
      if /usr/bin/curl -fsSL --max-time 300 -o "$tmp/rex.dmg" \
          https://blob.superlogical.com/download/rex-app/stable/latest.dmg \
        && /usr/bin/hdiutil attach -quiet -nobrowse -readonly -mountpoint "$tmp/mnt" "$tmp/rex.dmg"; then
        cp -R "$tmp/mnt/Rex.app" /Applications/ && chown -R ${host.user} /Applications/Rex.app
        /usr/bin/hdiutil detach -quiet "$tmp/mnt"
      else
        echo "Rex install failed; switch again once online" >&2
      fi
      rm -rf "$tmp"
    fi
  '';

  security.pam.services.sudo_local.touchIdAuth = true;

  # Weekly prune of Colima's Docker: unused images, stopped containers, networks, and build cache older than 7 days. Volumes are kept.
  launchd.user.agents.colima-prune = {
    environment.DOCKER_HOST = "unix:///Users/${host.user}/.colima/default/docker.sock";
    script = ''
      /opt/homebrew/bin/docker info >/dev/null 2>&1 || exit 0
      /opt/homebrew/bin/docker system prune -af --filter until=168h
    '';
    serviceConfig = {
      StartCalendarInterval = [
        {
          Weekday = 1;
          Hour = 10;
          Minute = 0;
        }
      ];
      StandardOutPath = "/tmp/colima-prune.log";
      StandardErrorPath = "/tmp/colima-prune.log";
    };
  };

  system.defaults = {
    dock.autohide = true;
    dock.autohide-delay = 0.0;
    dock.autohide-time-modifier = 0.15;
    dock.appswitcher-all-displays = true;
    finder.AppleShowAllExtensions = true;
    NSGlobalDomain.AppleShowAllFiles = true;
    NSGlobalDomain.KeyRepeat = 1;
  };

  # Appended so Nix tools win over Homebrew's leftover node/python/just/etc.
  environment.systemPath = lib.mkOrder 1300 [ "/opt/homebrew/bin:/opt/homebrew/sbin" ];

  homebrew = {
    enable = true;
    taps = [
      {
        name = "anomalyco/tap";
        trusted = true;
      }
    ];
    brews = [
      "mq"
      "colima"
      "lima"
      "docker"
    ];
    casks = [
      "ghostty"
      "linearmouse"
      "zed"
      "terminal-browser"
      "tinycast"
      "eul"
      "anomalyco/tap/hex"
      "firefox"
      "android-commandlinetools"
    ];
  };
}
