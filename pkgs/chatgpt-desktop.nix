{
  lib,
  stdenv,
  stdenvNoCC,
  buildFHSEnv,
  fetchurl,
  dpkg,
  patchelf,
  writeShellScript,
  preferNativeWayland ? true,
}: let
  version = "26.1218.102019";
  filename = "pool/main/c/chatgpt/chatgpt_${version}_amd64.deb";

  unpacked = stdenvNoCC.mkDerivation {
    pname = "chatgpt-desktop-unpacked";
    inherit version;

    src = fetchurl {
      url = "https://persistent.oaistatic.com/codex-app-prod/linux/deb/${filename}";
      hash = "sha256-G1G9SEyiwUj9e+4fECVNzpV1DcjIhT1uiqnBAHK26Qs=";
    };

    nativeBuildInputs = [
      dpkg
      patchelf
    ];

    dontUnpack = true;

    installPhase = ''
      runHook preInstall

      mkdir source "$out"
      dpkg-deb -x "$src" source
      cp -r source/usr/* "$out/"

      # Chrome starts this copied native-messaging host outside the app's FHS
      # environment, so it needs a NixOS interpreter and runtime search path.
      extension_host="$out/lib/chatgpt/resources/plugins/openai-bundled/plugins/chrome/extension-host/linux/x64/extension-host"
      if [ ! -x "$extension_host" ]; then
        echo "ChatGPT Chrome extension host not found at $extension_host" >&2
        exit 1
      fi
      patchelf \
        --set-interpreter ${stdenv.cc.bintools.dynamicLinker} \
        --set-rpath ${lib.makeLibraryPath [stdenv.cc.cc.lib stdenv.cc.libc]} \
        "$extension_host"

      substituteInPlace "$out/share/applications/chatgpt.desktop" \
        --replace-fail "Exec=chatgpt %U" "Exec=chatgpt-desktop %U"

      runHook postInstall
    '';
  };
in
  buildFHSEnv {
    pname = "chatgpt-desktop";
    inherit version;

    targetPkgs = pkgs:
      with pkgs; [
        unpacked
        alsa-lib
        atk
        at-spi2-atk
        at-spi2-core
        # The bundled Codex searches PATH for bwrap when sandboxing commands.
        # buildFHSEnv's own bwrap is outside this environment; expose it inside
        # /usr/bin as well, rather than weakening Codex's sandbox policy.
        bubblewrap
        cairo
        cups
        dbus
        expat
        gdk-pixbuf
        git
        glib
        gtk3
        libdrm
        libgbm
        libGL
        libnotify
        libsecret
        libusb1
        libx11
        libxcb
        libxcomposite
        libxdamage
        libxext
        libxfixes
        libxkbcommon
        libxrandr
        nspr
        nss
        openssl
        pango
        stdenv.cc.cc.lib
        systemd
        xdg-utils
        zlib
      ];

    # The vendor Electron binary does not consume NIXOS_OZONE_WL. XWayland
    # windows become blurry under fractional compositor scaling (e.g. 1.5x).
    # Select Wayland explicitly when available; retain X11-only sessions and
    # pass user flags last so an explicit --ozone-platform override still works.
    runScript = if !preferNativeWayland then "/lib/chatgpt/ChatGPT" else writeShellScript "chatgpt-desktop-launch" ''
      args=()
      if [ -n "''${WAYLAND_DISPLAY:-}" ]; then
        args+=(--ozone-platform=wayland)
      fi
      exec /lib/chatgpt/ChatGPT "''${args[@]}" "$@"
    '';

    extraInstallCommands = ''
      cp -r ${unpacked}/share "$out/share"
    '';

    passthru = {
      inherit unpacked;
    };

    meta = {
      description = "Official ChatGPT and Codex desktop application";
      homepage = "https://developers.openai.com/codex/app";
      license = lib.licenses.unfree;
      mainProgram = "chatgpt-desktop";
      platforms = ["x86_64-linux"];
      sourceProvenance = with lib.sourceTypes; [binaryNativeCode];
    };
  }
