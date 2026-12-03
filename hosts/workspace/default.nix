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

  programs.home-manager.enable = true;
}
