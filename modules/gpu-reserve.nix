# "Gaming mode": while a game runs, the Talos cluster (recipe hub) can't use this GPU.
#
#   gpu-reserve.service (root, oneshot): reject cluster connections to Ollama/Speaches right away (tcp-reset,
#     so the cluster sees "unavailable" instead of a timeout), unload Ollama models from VRAM, stop Speaches.
#     Stopping the service undoes all of it.
#   gpu-reserve-watch (user service): starts/stops gpu-reserve when GameMode is active, a Steam game is running,
#     or ~/.gaming exists (manual override). 2 min grace after the game before giving the GPU back.
#
# The cluster reaches this host NATed by pfSense as 192.168.1.47 (see llm.nix). Local use (127.0.0.1,
# the local Open WebUI) is never blocked.
{ pkgs, lib, ... }:
let
  clusterSource = "192.168.1.47";
  ports = "8000,11434";
  rule = "-s ${clusterSource} -p tcp -m multiport --dports ${ports} -j REJECT --reject-with tcp-reset";
  iptables = "${pkgs.iptables}/bin/iptables";
  curl = "${pkgs.curl}/bin/curl";
  jq = "${pkgs.jq}/bin/jq";

  reserveOn = pkgs.writeShellScript "gpu-reserve-on" ''
    ${iptables} -C INPUT ${rule} 2>/dev/null || ${iptables} -I INPUT 1 ${rule}
    # Free VRAM: unload every model Ollama has loaded.
    for m in $(${curl} -s --max-time 5 http://127.0.0.1:11434/api/ps | ${jq} -r '.models[].name' 2>/dev/null); do
      ${curl} -s --max-time 30 http://127.0.0.1:11434/api/generate -d "{\"model\":\"$m\",\"keep_alive\":0}" >/dev/null || true
    done
    systemctl stop docker-speaches.service || true
  '';
  reserveOff = pkgs.writeShellScript "gpu-reserve-off" ''
    while ${iptables} -D INPUT ${rule} 2>/dev/null; do :; done
    systemctl start docker-speaches.service || true
  '';

  watcher = pkgs.writeShellScript "gpu-reserve-watch" ''
    PATH=${
      lib.makeBinPath [
        pkgs.procps
        pkgs.gamemode
        pkgs.systemd
        pkgs.coreutils
        pkgs.gnugrep
      ]
    }
    grace=120; last_game=0; reserved=0
    systemctl is-active --quiet gpu-reserve.service && reserved=1
    while true; do
      now=$(date +%s)
      if [ -e "$HOME/.gaming" ] \
         || gamemoded -s 2>/dev/null | grep -q "is active" \
         || pgrep -f 'SteamLaunch AppId=[1-9]' >/dev/null; then
        last_game=$now
        if [ $reserved = 0 ]; then systemctl start gpu-reserve.service && reserved=1 && echo "game detected: GPU reserved"; fi
      elif [ $reserved = 1 ] && [ $((now - last_game)) -ge $grace ]; then
        systemctl stop gpu-reserve.service && reserved=0 && echo "no game for ''${grace}s: GPU shared again"
      fi
      sleep 15
    done
  '';
in
{
  systemd.services.gpu-reserve = {
    description = "Reserve the GPU for gaming (block the recipe-hub cluster, free VRAM)";
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = reserveOn;
      ExecStop = reserveOff;
    };
  };

  systemd.user.services.gpu-reserve-watch = {
    description = "Reserve the GPU while a game runs";
    wantedBy = [ "graphical-session.target" ];
    partOf = [ "graphical-session.target" ];
    serviceConfig = {
      ExecStart = watcher;
      Restart = "always";
      RestartSec = 10;
    };
  };

  # Let local users toggle gpu-reserve.service (and only that unit) without a password.
  security.polkit.extraConfig = ''
    polkit.addRule(function(action, subject) {
      if (action.id == "org.freedesktop.systemd1.manage-units" &&
          action.lookup("unit") == "gpu-reserve.service" &&
          (action.lookup("verb") == "start" || action.lookup("verb") == "stop") &&
          subject.local && subject.active) {
        return polkit.Result.YES;
      }
    });
  '';
}
