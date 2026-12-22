{
  config,
  inputs,
  lib,
  pkgs,
  ...
}: let
  # Use the same upstream Vulkan recipe without the deprecated platform
  # tests in the flake's packages output or its default Metal selection.
  upstreamLlamaCpp = inputs.llama-cpp.legacyPackages.${pkgs.stdenv.hostPlatform.system}.llamaPackages.llama-cpp.override (args: {
    useVulkan = true;
    useMetalKit = false;
    effectiveStdenv = args.stdenv // {inherit (args.stdenv.hostPlatform) isDarwin;};
  });
  llamaCpp = upstreamLlamaCpp.overrideAttrs (old: {
    webui = old.webui.overrideAttrs (uiOld: {
      # npm writes host-relative tarball paths into this cache metadata. It is
      # unused by npm run build and differs even when every package file matches.
      npmDeps = uiOld.npmDeps.overrideAttrs (npmOld: {
        postInstall = (npmOld.postInstall or "") + ''
          rm -f $out/node_modules/.package-lock.json
        '';
      });

      # SvelteKit defaults kit.version.name to Date.now(). Pin it to the UI
      # source and npm dependency identities for reproducible embedded assets.
      LLAMA_UI_BUILD_VERSION = builtins.hashString "sha256" (
        toString uiOld.src + ":" + toString uiOld.npmDeps
      );
      postPatch = (uiOld.postPatch or "") + ''
        substituteInPlace svelte.config.js \
          --replace-fail "kit: {" \
          "kit: { version: { name: process.env.LLAMA_UI_BUILD_VERSION },"
      '';
    });
  });
  modelRoot = "/scary/ai-models/qwen3.8";
  officialModel = "${modelRoot}/official/Qwen3.8-27B-Q4_K_M.gguf";
  abliteratedModel = "${modelRoot}/abliterated/Qwen3.8-27B-ABLITERATED-Q4_K_S.gguf";
  apiKeySource = "${config.hyprvibe.user.home}/.config/secrets/nixstation_qwen_api_key";

  modelPresets = pkgs.writeText "qwen38-models.ini" ''
    version = 1

    [*]
    c = 16384
    parallel = 1
    threads = 6
    threads-batch = 6
    fit = on
    fit-target = 2048
    flash-attn = auto
    jinja = true

    [qwen3.8-27b]
    model = ${officialModel}
    load-on-startup = false

    [qwen3.8-27b-abliterated]
    model = ${abliteratedModel}
    load-on-startup = false
    spec-type = draft-mtp
    spec-draft-n-max = 3
  '';

  verifyModels = pkgs.writeShellScript "verify-qwen38-models" ''
    set -euo pipefail

    check_model() {
      path="$1"
      expected_size="$2"

      if [ ! -f "$path" ]; then
        echo "Qwen3.8 model is not downloaded yet: $path" >&2
        exit 1
      fi

      actual_size="$(${pkgs.coreutils}/bin/stat -c %s "$path")"
      if [ "$actual_size" -ne "$expected_size" ]; then
        echo "Qwen3.8 model has unexpected size: $path ($actual_size != $expected_size)" >&2
        exit 1
      fi
    }

    check_model ${lib.escapeShellArg officialModel} 16810714336
    check_model ${lib.escapeShellArg abliteratedModel} 15825300704
  '';

  waitForTailscale = pkgs.writeShellScript "wait-for-tailscale" ''
    set -euo pipefail

    for _attempt in $(${pkgs.coreutils}/bin/seq 1 60); do
      state="$(${pkgs.tailscale}/bin/tailscale status --json 2>/dev/null \
        | ${pkgs.jq}/bin/jq -r '.BackendState // empty' 2>/dev/null || true)"
      if [ "$state" = "Running" ]; then
        exit 0
      fi
      ${pkgs.coreutils}/bin/sleep 1
    done

    echo "Tailscale did not reach the Running state within 60 seconds" >&2
    exit 1
  '';
in {
  environment.systemPackages = [llamaCpp];

  systemd.services.qwen38-llama-server = {
    description = "Qwen3.8 llama.cpp OpenAI-compatible router";
    wantedBy = ["multi-user.target"];
    after = ["local-fs.target"];
    unitConfig.RequiresMountsFor = [modelRoot];

    environment = {
      HOME = "/var/lib/qwen38-llama-server";
      LLAMA_CACHE = "/var/cache/qwen38-llama-server";
    };

    serviceConfig = {
      Type = "exec";
      User = config.hyprvibe.user.name;
      Group = config.hyprvibe.user.group;
      SupplementaryGroups = [
        "video"
        "render"
      ];
      StateDirectory = "qwen38-llama-server";
      CacheDirectory = "qwen38-llama-server";
      LoadCredential = ["api-key:${apiKeySource}"];
      ExecStartPre = verifyModels;
      ExecStart = lib.concatStringsSep " " [
        "${llamaCpp}/bin/llama-server"
        "--models-preset ${modelPresets}"
        "--models-max 1"
        "--host 127.0.0.1"
        "--port 11435"
        "--api-key-file %d/api-key"
        "--sleep-idle-seconds 900"
        "--no-webui"
      ];
      Restart = "on-failure";
      RestartSec = "5min";
      Nice = 5;
      NoNewPrivileges = true;
      PrivateTmp = true;
      ProtectHome = "read-only";
      ProtectSystem = "strict";
      ReadOnlyPaths = [modelRoot];
      DevicePolicy = "closed";
      DeviceAllow = [
        "/dev/dri/card0 rw"
        "/dev/dri/renderD128 rw"
      ];
      RestrictAddressFamilies = [
        "AF_UNIX"
        "AF_INET"
        "AF_INET6"
      ];
      IPAddressDeny = "any";
      IPAddressAllow = ["localhost"];
      MemoryMax = "48G";
    };
  };

  systemd.services.qwen38-tailscale-serve = {
    description = "Tailnet HTTPS proxy for the Qwen3.8 API";
    wantedBy = ["multi-user.target"];
    after = [
      "network-online.target"
      "qwen38-llama-server.service"
      "tailscaled.service"
    ];
    wants = [
      "network-online.target"
      "qwen38-llama-server.service"
      "tailscaled.service"
    ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStartPre = waitForTailscale;
      ExecStart = "${pkgs.tailscale}/bin/tailscale serve --yes --bg --https=443 http://127.0.0.1:11435";
      ExecStop = "-${pkgs.tailscale}/bin/tailscale serve --yes --https=443 off";
      Restart = "on-failure";
      RestartSec = "10s";
    };
  };
}
