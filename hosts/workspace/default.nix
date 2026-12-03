{
  lib,
  pkgs,
  host,
  ...
}:
{
  imports = [ ../../modules/home ];

  home.username = host.user;
  home.homeDirectory = "/home/${host.user}";

  # The gh wrapper in bin/work shadows gh and calls the real binary by store path.
  home.packages = lib.filter (p: lib.getName p != "gh") (
    import ../../modules/common/cli-packages.nix { inherit pkgs host; }
  );

  programs.home-manager.enable = true;
}
