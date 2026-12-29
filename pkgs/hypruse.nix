{
  lib,
  python3Packages,
  fetchFromGitHub,
  makeWrapper,
  hyprland,
  grim,
  wtype,
  systemd,
  imagemagick,
  libxkbcommon,
  jq,
}:
python3Packages.buildPythonApplication rec {
  pname = "hypruse";
  version = "0.17.1";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "IlyasKhallouki";
    repo = "hypruse";
    rev = "v${version}";
    hash = "sha256-ULrmPcXP10QAgZ6QJiOzhMoZaoJDOvD5TvuaFMn5rk0=";
  };

  build-system = [python3Packages.hatchling];
  dependencies = [python3Packages.mcp];
  nativeBuildInputs = [makeWrapper];
  nativeCheckInputs = [python3Packages.pytestCheckHook jq];

  # As in upstream's Nix package, resolve the keymap library in the store.
  postPatch = ''
    substituteInPlace src/hypruse/keymap.py \
      --replace-fail 'ctypes.util.find_library("xkbcommon")' \
                     '"${lib.getLib libxkbcommon}/lib/libxkbcommon.so.0"'
  '';

  postInstall = ''
    wrapProgram "$out/bin/hypruse" \
      --prefix PATH : ${lib.makeBinPath [hyprland grim wtype systemd imagemagick]}
  '';

  postCheck = ''
    journal="$TMPDIR/journal.ndjson"
    HYPRUSE_JOURNAL="$journal" HYPRUSE_JOURNAL_TEXT=0 \
      ${python3Packages.python.interpreter} - <<'PY'
    import json
    import os
    from hypruse import journal

    @journal.journaled("act")
    def keyboard(text):
        return "ok"

    keyboard("hypruse-redaction-check")
    entry = json.loads(open(os.environ["HYPRUSE_JOURNAL"]).readline())
    assert entry["args"]["text"] == {
        "redacted": True,
        "chars": 23,
        "sha256": "5292adf67c65",
    }
    PY
  '';

  pythonImportsCheck = ["hypruse" "hypruse.server"];

  meta = {
    description = "Computer use for Hyprland over MCP";
    homepage = "https://github.com/IlyasKhallouki/hypruse";
    license = lib.licenses.mit;
    mainProgram = "hypruse";
    platforms = lib.platforms.linux;
  };
}
