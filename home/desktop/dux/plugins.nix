{ pkgs, lib, ... }:
let
  # The system dms (from programs.dux-shell): it has to match the running shell.
  dms = "/run/current-system/sw/bin/dms";

  # Plugins run inside the shell with full desktop-session permissions (DMS's own
  # warning), so each one is pinned to a commit and was read in full before being
  # added. Add one only after doing the same.
  plugins = {
    # GPU load and VRAM bar widgets for NVIDIA, the two noctalia had
    # (gpu_usage, gpu_vram_used); DMS 2.1.2 itself only has a GPU temperature
    # widget. Reviewed at these commits: each runs a fixed `nvidia-smi` query and
    # a ~2 KB sh collector that reads nvidia-smi and /proc/<pid>/{comm,cmdline,
    # cwd,stat}; no network, no writes. The one action is a "kill" button per row
    # in the popout (`kill <pid>` as an argv list, pid checked to be digits,
    # session processes such as Hyprland, dms, quickshell, pipewire and systemd
    # excluded), triggered only by a click.
    gpuMonitor = pkgs.fetchFromGitHub {
      owner = "rollecode";
      repo = "dms-gpu-monitor";
      rev = "a7609c381842fd33257f4a78d5e0ebc76bbbb579"; # 1.5.1
      hash = "sha256-rQ9wPZUBbcRbDvfUCS9RD9+0iyNLI9A9gQ0sjUCtexM=";
    };
    vramMonitor = pkgs.fetchFromGitHub {
      owner = "rollecode";
      repo = "dms-vram-monitor";
      rev = "aa37d72a7bdfb6ae524e96b02d19be3f60d1d77b"; # 1.5.1
      hash = "sha256-cgI8togj7VPy7rldstZkmfRFQ2eu90aIcrvWlRLbuOU=";
    };
  };

  enablePlugins = pkgs.writeShellScript "dux-enable-plugins" ''
    set -u
    dms="''${DUX_DMS:-${dms}}" # DUX_DMS: a stand-in for testing without a shell
    run() {
      if [ "''${DUX_APPLY_DRY_RUN:-}" = 1 ]; then echo "would run: $*"; else "$@"; fi
    }

    # The shell is "ready" once its IPC answers; wait a little for it.
    ready=""
    for _ in $(seq 1 "''${DUX_APPLY_WAIT:-60}"); do
      if "$dms" ipc call plugins list >/dev/null 2>&1; then
        ready=1
        break
      fi
      sleep 1
    done
    [ -n "$ready" ] || { echo "dms did not answer in time" >&2; exit 1; }

    run "$dms" ipc call plugin-scan scan
    ${lib.concatMapStringsSep "\n" (id: ''run "$dms" ipc call plugins enable ${id}'') (
      builtins.attrNames plugins
    )}
  '';
in
{
  xdg.configFile = lib.mapAttrs' (
    id: src: lib.nameValuePair "dms/plugins/${id}" { source = src; }
  ) plugins;

  systemd.user.services.dux-plugins = {
    Unit = {
      Description = "Scan and enable the pinned DMS plugins";
      After = [ "dms.service" ];
      Wants = [ "dms.service" ];
    };
    Service = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = "${enablePlugins}";
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };
}
