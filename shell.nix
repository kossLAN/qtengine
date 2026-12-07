{
  pkgs ? import <nixpkgs> {},
  stdenv ? pkgs.clangStdenv,
  qtengine ? pkgs.callPackage ./nix/default.nix {inherit stdenv;},
  ...
}: let
  tidyfox = import (pkgs.fetchFromGitea {
    domain = "git.outfoxxed.me";
    owner = "outfoxxed";
    repo = "tidyfox";
    rev = "9d85d7e7dea2602aa74ec3168955fee69967e92f";
    hash = "sha256-77ERiweF6lumonp2c/124rAoVG6/o9J+Aajhttwtu0w=";
  }) {inherit pkgs;};

  inherit (pkgs.kdePackages) breeze;
in
  pkgs.mkShell.override {inherit (qtengine) stdenv;} {
    inputsFrom = [qtengine];

    buildInputs = with pkgs; [
      kdePackages.kconfig
      kdePackages.kcolorscheme
      kdePackages.kiconthemes
    ];

    nativeBuildInputs = with pkgs; [
      just
      clang-tools
      parallel
      makeWrapper
      gdb
    ];

    TIDYFOX = "${tidyfox}/lib/libtidyfox.so";
    QT_QPA_PLATFORMTHEME = "qtengine";
    QT_STYLE_OVERRIDE = "qtengine";
    # QT_DEBUG_PLUGINS = "1";
    QT_LOGGING_RULES = "qtengine.*=true";

    CMAKE_PREFIX_PATH = builtins.concatStringsSep ":" (with pkgs; [
      libsForQt5.qtbase.dev
      libsForQt5.qtdeclarative.dev
      libsForQt5.qtquickcontrols2.dev
      libsForQt5.__internalKF5.kconfig.dev
      libsForQt5.__internalKF5.kconfigwidgets.dev
      libsForQt5.__internalKF5.kiconthemes.dev
      libsForQt5.__internalKF5.kauth.dev
      libsForQt5.__internalKF5.kcoreaddons.dev
      libsForQt5.__internalKF5.kwidgetsaddons.dev
      libsForQt5.__internalKF5.kcodecs.dev
    ]);

    shellHook = ''
      export CMAKE_BUILD_PARALLEL_LEVEL=$(nproc)
      export LD_LIBRARY_PATH=$PWD/debug/lib64
      export QT_PLUGIN_PATH=$PWD/debug/lib/qt5/plugins:$PWD/debug/lib/qt6/plugins:${breeze}/${pkgs.qt6Packages.qtbase.qtPluginPrefix}:${breeze.qt5}/${pkgs.libsForQt5.qtbase.qtPluginPrefix}

      # Add Qt-related environment variables.
      # https://discourse.nixos.org/t/qt-development-environment-on-a-flake-system/23707/5
      setQtEnvironment=$(mktemp)
      random=$(openssl rand -base64 20 | sed "s/[^a-zA-Z0-9]//g")
      makeShellWrapper "$(type -p sh)" "$setQtEnvironment" "''${qtWrapperArgs[@]}" --argv0 "$random"
      sed "/$random/d" -i "$setQtEnvironment"
      source "$setQtEnvironment"

      # qmlls does not account for the import path and bases its search off qtbase's path.
      # The actual imports come from qtdeclarative. This directs qmlls to the correct imports.
      export QMLLS_BUILD_DIRS=$(pwd)/build:$QML2_IMPORT_PATH
    '';
  }
