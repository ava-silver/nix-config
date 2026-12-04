{
  lib,
  config,
  pkgs,
  host,
  ...
}:
let
  profile =
    if host.work then
      "work"
    else if host.kind == "droid" then
      "phone"
    else
      "personal";

  # Activation runs with a nix-only PATH, so git needs ssh supplied here to pull SSH remotes.
  path = lib.makeBinPath [
    pkgs.git
    pkgs.bun
    pkgs.coreutils
    pkgs.openssh
  ];

  # Builds the Pi binary from the version pinned in pi-config's extensions/package.json.
  # Pi's /update command runs it after bumping the pin; `pi update` runs it with the new version.
  piInstall = pkgs.writeShellApplication {
    name = "pi-install";
    runtimeInputs = with pkgs; [
      bun
      coreutils
      jq
    ];
    text = builtins.readFile ./pi-install.sh;
  };
in
{
  home.packages = [ piInstall ];

  # Pi loads AGENTS.md from parent directories, so this applies to every work repo.
  # Uses the real path because ~/dd is a symlink to it.
  home.file."go/src/github.com/DataDog/AGENTS.md" = lib.mkIf host.work {
    source = config.lib.file.mkOutOfStoreSymlink "${config.thisRepoDir}/modules/home/pi/work/dd-AGENTS.md";
  };

  home.file."AGENTS.md" = lib.mkIf (host.work && host.kind == "home") {
    source = config.lib.file.mkOutOfStoreSymlink "${config.thisRepoDir}/modules/home/pi/work/workspace-AGENTS.md";
  };

  # Makes `pi update` bump the pinned version and rebuild the binary.
  home.sessionVariables = {
    PI_SELF_UPDATE_COMMAND = "${piInstall}/bin/pi-install {version}";
  };

  # Idempotent and non-fatal: if offline, run `just switch` again once connected.
  # The timeouts keep a first boot without network from stalling login.
  home.activation.pi = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    (
      export PATH=${path}:$PATH
      agent="$HOME/.pi/agent"

      # Cloned in place because installers can pre-populate the directory (Workspaces ships Pi there).
      if [[ ! -d "$agent/.git" ]]; then
        ( $DRY_RUN_CMD mkdir -p "$agent" \
          && $DRY_RUN_CMD git -C "$agent" init -q \
          && $DRY_RUN_CMD git -C "$agent" remote add origin https://github.com/ava-silver/pi-config.git \
          && $DRY_RUN_CMD timeout 120 git -C "$agent" fetch -q origin main \
          && $DRY_RUN_CMD git -C "$agent" checkout -q -f -B main --track origin/main ) \
          || { $DRY_RUN_CMD rm -rf "$agent/.git"; echo "pi: pi-config clone failed; switch again once online" >&2; }
      elif [[ -z "$(git -C "$agent" status --porcelain)" ]]; then
        $DRY_RUN_CMD timeout 120 git -C "$agent" pull --ff-only \
          || echo "pi: pi-config pull failed; switch again once online" >&2
      fi

      # Linked straight into the repo so settings changed in Pi write back.
      if [[ -d "$agent" ]]; then
        $DRY_RUN_CMD ln -sfn "${config.thisRepoDir}/modules/home/pi/${profile}/settings.json" "$agent/settings.json"
      fi

      if [[ -d "$agent/.git" ]]; then
        $DRY_RUN_CMD ln -sfn "${config.thisRepoDir}/modules/home/pi/${profile}/pi-session-auto-rename.json" "$agent/extensions/pi-session-auto-rename.json"
      fi

      # Runs every switch so a pulled version bump installs; bun is a no-op when the lockfile matches.
      if [[ -d "$agent/.git" ]]; then
        $DRY_RUN_CMD timeout 300 bash "$agent/setup.sh" \
          || echo "pi: pi-config setup failed; switch again once online" >&2
      fi

      if [[ -f "$agent/extensions/package.json" ]]; then
        $DRY_RUN_CMD timeout 300 ${piInstall}/bin/pi-install \
          || echo "pi: install failed; switch again once online" >&2
      fi
    )
  '';

  # Personal machines only: the personal settings load this provider from ~/repos.
  # Runs after `pi` so bun and the pi install exist; same idempotent, non-fatal rules.
  home.activation.piSpotifyProvider = lib.mkIf (!host.work) (
    lib.hm.dag.entryAfter [ "pi" ] ''
      (
        export PATH=${path}:$PATH
        provider="$HOME/repos/pi-spotify-provider"

        if [[ ! -d "$provider/.git" ]]; then
          $DRY_RUN_CMD mkdir -p "$HOME/repos"
          $DRY_RUN_CMD timeout 120 git clone \
            https://github.com/ava-silver/pi-spotify-provider.git "$provider" \
            || echo "pi: spotify provider clone failed; switch again once online" >&2
        elif [[ -z "$(git -C "$provider" status --porcelain)" ]]; then
          $DRY_RUN_CMD timeout 120 git -C "$provider" pull --ff-only \
            || echo "pi: spotify provider pull failed; switch again once online" >&2
        fi
        if [[ -d "$provider/.git" && ! -d "$provider/node_modules" ]]; then
          (cd "$provider" && $DRY_RUN_CMD timeout 300 bun install --ignore-scripts) \
            || echo "pi: spotify provider install failed; switch again once online" >&2
        fi
      )
    ''
  );

  # The diagram skill renders Mermaid with `mmd`. Same idempotent, non-fatal rules.
  home.activation.mmd = lib.mkIf (host.kind != "droid") (
    lib.hm.dag.entryAfter [ "pi" ] ''
      (
        export PATH=${path}:$PATH
        mmd="$HOME/${if host.work then "personal-repos" else "repos"}/mmd"

        if [[ ! -d "$mmd/.git" ]]; then
          $DRY_RUN_CMD mkdir -p "$(dirname "$mmd")"
          $DRY_RUN_CMD timeout 120 git clone https://github.com/ava-silver/mmd.git "$mmd" \
            || echo "pi: mmd clone failed; switch again once online" >&2
        elif [[ -z "$(git -C "$mmd" status --porcelain)" ]]; then
          $DRY_RUN_CMD timeout 120 git -C "$mmd" pull --ff-only \
            || echo "pi: mmd pull failed; switch again once online" >&2
        fi
        if [[ -d "$mmd/.git" && ! -d "$mmd/node_modules" ]]; then
          (cd "$mmd" && $DRY_RUN_CMD timeout 300 bun install --ignore-scripts) \
            || echo "pi: mmd install failed; switch again once online" >&2
        fi
        if [[ -d "$mmd/node_modules" && ! -e "$HOME/.bun/bin/mmd" ]]; then
          (cd "$mmd" && $DRY_RUN_CMD bun link) \
            || echo "pi: mmd link failed" >&2
        fi
      )
    ''
  );
}
