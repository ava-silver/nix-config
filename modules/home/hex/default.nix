{
  config,
  lib,
  pkgs,
  inputs,
  host,
  ...
}:
let
  isDarwin = host.kind == "darwin";
  hex =
    if isDarwin then
      "/Applications/Hex.app/Contents/MacOS/hex"
    else
      lib.getExe config.programs.hex.package;
  hexSettings = lib.importJSON ./settings.json;
in
{
  imports = [ inputs.hex.homeManagerModules.hex ];

  # Hex rejects symlinks that resolve outside its config folder, so copy instead of linking.
  home.activation.hexConfig = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
    run install -Dm644 ${./hex.config.ts} ${config.xdg.configHome}/hex/hex.config.ts
  '';

  # Linux applies settings through programs.hex; the macOS app comes from Homebrew.
  home.activation.hexSettings = lib.mkIf isDarwin (
    lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      run ${hex} settings apply ${
        (pkgs.formats.json { }).generate "hex-settings.json" (
          hexSettings
          // {
            dictation_hotkey = "right-command";
            "transcription.model" = "cohere_transcribe_2";
          }
        )
      }
    ''
  );

  programs.hex = lib.mkIf (!isDarwin) {
    enable = true;
    package = pkgs.callPackage ./package.nix { };
    autostart = true;
    installModel = true;
    # Modifier-only shortcuts aren't supported on Linux, so dictation_hotkey keeps Hex's default.
    model = "cohere_transcribe_2";
    language = "en";
    settings = hexSettings;
  };
}
