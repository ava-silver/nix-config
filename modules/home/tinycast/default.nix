{ config, ... }:
{
  # Out-of-store so settings changed in Tinycast write back to the repo.
  xdg.configFile."tinycast/settings.json".source =
    config.lib.file.mkOutOfStoreSymlink "${config.thisRepoDir}/modules/home/tinycast/settings.json";
}
