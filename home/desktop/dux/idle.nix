{ ... }:
let
  dms = "/run/current-system/sw/bin/dms";
in
{
  # Idle lock and screen-off as noctalia had them (its idle.behavior: lock after
  # 180s, screen-off after 360s, and once locked the screen-off is re-armed 30s
  # after the lock, so in practice the screen goes off at 210s). DMS 2.1's docs
  # have no idle settings keys to set declaratively, so hypridle drives it
  # through DMS's own IPC. Hyprland's inhibitors (the idle_inhibit window rule
  # for fullscreen) are respected by hypridle, and Hyprland wakes the outputs on
  # key or mouse input (misc.key_press_enables_dpms and mouse_move_enables_dpms
  # default on).
  # Leave DMS's own idle timeouts at "never": two timers would fight.
  services.hypridle = {
    enable = true;
    settings = {
      general = {
        lock_cmd = "${dms} ipc call lock lock";
        ignore_dbus_inhibit = false;
      };

      listener = [
        {
          timeout = 180;
          on-timeout = "${dms} ipc call lock lock";
        }
        {
          timeout = 210;
          on-timeout = "${dms} ipc call lock lockAndOutputsOff";
        }
      ];
    };
  };
}
