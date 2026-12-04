{
  inputs,
  lib,
  pkgs,
  host,
  ...
}:
let
  # nixpkgs' kingfisher segfaults on Workspace CPUs; the upstream static build runs.
  kingfisher = pkgs.stdenvNoCC.mkDerivation rec {
    pname = "kingfisher";
    version = "2.20.0";
    src = pkgs.fetchzip {
      url = "https://github.com/mongodb/kingfisher/releases/download/v${version}/kingfisher-linux-arm64.tgz";
      hash = "sha256-kW7oieMnN8MKYqqtvdA3Zx8oGhNpB1MEOR1wbzuPEOQ=";
      stripRoot = false;
    };
    installPhase = "install -Dm755 kingfisher $out/bin/kingfisher";
  };

  # Picks the gh account by GitHub org path so HTTPS works on Workspaces without SSH agent forwarding.
  gitCredentialGh = pkgs.writeShellScript "git-credential-gh-work" ''
    [[ ''${1:-} == get ]] || exit 0
    input=$(cat)
    user=ava-silver
    while IFS='=' read -r k v; do
      if [[ $k == path ]]; then
        case "''${v,,}" in
          ddoghq/*|ddoghq-sandbox/*|ava-silver_ddog/*) user=ava-silver_ddog ;;
        esac
      fi
    done <<< "$input"
    token=$("${pkgs.gh}/bin/gh" auth token --user "$user" 2>/dev/null)
    [[ -n $token ]] && export GH_TOKEN=$token
    printf '%s\n' "$input" | "${pkgs.gh}/bin/gh" auth git-credential get
  '';

  # Declared in ~/.config/git/config (read before ~/.gitconfig) so first-longest-match beats
  # git-config-tool's HTTPS-to-SSH rewrites without modifying Datadog-managed ~/.gitconfig.
  ddoghqHttpsUrls = builtins.listToAttrs (
    map
      (org: {
        name = "https://github.com/${org}/";
        value.insteadOf = [
          "https://github.com/${org}/"
          "git@ddoghq.github.com:${org}/"
          "git@github.com:${org}/"
          "ssh://git@github.com/${org}/"
          "ssh://git@ddoghq.github.com/${org}/"
        ];
      })
      [
        "ddoghq"
        "ddoghq-sandbox"
        "ava-silver_ddog"
      ]
  );

  # The gh wrapper in bin/work shadows gh and calls the real binary by store path.
  replaced = [
    "gh"
    "kingfisher"
  ];
in
{
  imports = [
    ../../modules/home
    ../../modules/home/rex
    inputs.rex.homeManagerModules.default
  ];

  home.username = host.user;
  home.homeDirectory = "/home/${host.user}";

  home.packages = [
    kingfisher
  ]
  ++ lib.filter (p: !lib.elem (lib.getName p) replaced) (
    import ../../modules/common/cli-packages.nix { inherit pkgs host; }
  );

  # Workspaces have no systemd user session, so the first Rex client connection starts the server.
  # Workspaces manage ~/.ssh/config, so home-manager can't add Rex's ssh guard there.
  programs.rex = {
    enable = true;
    sshGuard = false;
  };

  # /etc/zsh/zshenv sources /etc/profile.d/00-workspace-env.sh before user dotfiles,
  # overwriting Rex's per-terminal SSH_AUTH_SOCK needed by `rex forward ssh-agent`.
  programs.zsh.envExtra = ''
    if [[ -n ''${REX_BLOCK:-} ]]; then
      _rex_sock=(''${XDG_STATE_HOME:-$HOME/.local/state}/rex/run/agent/*/t-''${REX_BLOCK##*-}(N))
      (( $#_rex_sock )) && export SSH_AUTH_SOCK=$_rex_sock[1]
      unset _rex_sock
    fi
  '';

  programs.git.settings = {
    credential."https://github.com" = {
      useHttpPath = true;
      helper = [
        ""
        "!${gitCredentialGh}"
      ];
    };
    url = {
      "https://github.com/".insteadOf = [
        "git@github.com:"
        "ssh://git@github.com/"
      ];
      "https://github.com/DataDog/".insteadOf = [
        "https://github.com/DataDog/"
        "https://github.com/datadog/"
      ];
    }
    // ddoghqHttpsUrls;
  };

  programs.home-manager.enable = true;
}
