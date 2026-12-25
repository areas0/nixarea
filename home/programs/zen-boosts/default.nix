{
  config,
  lib,
  pkgs,
  matugenScheme,
  ...
}:
let
  # A boost matches one exact hostname (no wildcard), so each site is listed.
  # Dropping a site here leaves its boost in Zen; delete it from the editor.
  # This repo is public: private or work hostnames go in sitesFile instead.
  domains = [
    "github.com"
    "www.youtube.com"
    "www.linkedin.com"
    "www.twitch.tv"
    "steelseries.com"
  ];

  # Zen's slider: higher means a weaker tint. 0.75 is Zen's default.
  contrast = 0.75;

  sitesFile = "${config.xdg.configHome}/zen-boost-sites";

  zen = config.programs.zen-browser;
  profile = "${config.home.homeDirectory}/${zen.configPath}/${zen.profiles.default.path}";

  zen-boost-sync = pkgs.writeShellScriptBin "zen-boost-sync" ''
    exec ${pkgs.python3.withPackages (ps: [ ps.lz4 ])}/bin/python3 ${./sync.py} \
      ${lib.escapeShellArg profile} ${lib.escapeShellArg sitesFile} \
      ${matugenScheme.base0D} ${matugenScheme.base0E} \
      ${toString contrast} ${lib.escapeShellArgs domains}
  '';
in
{
  home.packages = [ zen-boost-sync ];

  # Zen writes zen-boosts.jsonlz4 itself, so it is merged into, not linked.
  home.activation.zenBoosts = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    run ${lib.getExe zen-boost-sync}
  '';

  # What can safely be themed on every site; stylix already colours ::selection.
  programs.zen-browser.profiles.default.userContent = ''
    :root {
      accent-color: #${matugenScheme.base0D} !important;
      caret-color: #${matugenScheme.base0D} !important;
      scrollbar-color: #${matugenScheme.base03} transparent !important;
    }
  '';
}
