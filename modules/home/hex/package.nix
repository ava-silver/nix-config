{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  autoAddDriverRunpath,
  makeWrapper,
  symlinkJoin,
  alsa-lib,
  alsa-plugins,
  curl,
  ffmpeg-headless,
  fontconfig,
  libva,
  libx11,
  libxcb,
  libxcursor,
  libxi,
  libxkbcommon,
  openssl,
  pipewire,
  vulkan-loader,
  wayland,
  wl-clipboard,
  wtype,
}:
let
  version = "3.8.1";
  assets = {
    x86_64-linux = {
      name = "linux-x64";
      hash = "sha256-lfi1AGkb6QjJ5QHyuiDMh13r1ymr2fdLqyqkV8ssx+U=";
    };
    aarch64-linux = {
      name = "linux-arm64";
      hash = "sha256-YHM+INh5z+RK2pbuR2doxgYdJ9xoMYO377NhEEoyx5I=";
    };
  };
  asset = assets.${stdenv.hostPlatform.system};
  # The binary dlopens these at runtime, so autoPatchelf can't find them.
  dlopenLibs = [
    libx11
    libxcb
    libxcursor
    libxi
    fontconfig
    wayland
    pipewire
    libva
  ];
in
stdenv.mkDerivation {
  pname = "hex";
  inherit version;

  src = fetchurl {
    url = "https://github.com/anomalyco/hex/releases/download/v${version}/hex-${version}-${asset.name}";
    inherit (asset) hash;
  };
  dontUnpack = true;

  nativeBuildInputs = [
    autoPatchelfHook
    autoAddDriverRunpath
    makeWrapper
  ];
  buildInputs = [
    alsa-lib
    libxkbcommon
    openssl
    stdenv.cc.cc.lib
    vulkan-loader
  ];

  installPhase = ''
    install -Dm755 $src $out/bin/hex
  '';

  postFixup = ''
    wrapProgram $out/bin/hex \
      --prefix PATH : ${
        lib.makeBinPath [
          curl
          ffmpeg-headless
          wl-clipboard
          wtype
        ]
      } \
      --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath dlopenLibs} \
      --set ALSA_PLUGIN_DIR ${
        symlinkJoin {
          name = "hex-alsa-plugins";
          paths = [
            "${pipewire}/lib/alsa-lib"
            "${alsa-plugins}/lib/alsa-lib"
          ];
        }
      }
  '';

  meta = {
    description = "Local-first voice dictation";
    homepage = "https://anoma.ly/hex/";
    license = lib.licenses.mit;
    mainProgram = "hex";
    platforms = builtins.attrNames assets;
  };
}
