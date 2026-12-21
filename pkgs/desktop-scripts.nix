{ lib, runCommand, hostScripts, openRouter ? false }:
runCommand "hyprvibe-desktop-scripts" {} ''
  mkdir "$out"
  cp -r ${../configs/desktop-scripts}/* ${hostScripts}/* "$out/"
  ${lib.optionalString openRouter ''
    cp ${../configs/waybar-scripts/waybar-openrouter.sh} "$out/waybar-openrouter.sh"
  ''}
''
