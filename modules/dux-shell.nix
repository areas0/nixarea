{ ... }:
{
  # Dux Modular Shell, from nixpkgs' programs.dux-shell module (26.11 ships it;
  # the package there is 2.1.2). The module installs the `dms` CLI and its
  # dependencies and starts dms.service with graphical-session.target. Imported
  # only by the `<host>-dux` flake outputs.
  programs.dux-shell.enable = true;
}
