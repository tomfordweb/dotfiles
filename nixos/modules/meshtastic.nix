{ pkgs, ... }:

# ------------------------------------------------------------------
# Meshtastic — CLI + serial access for LoRa boards
# ------------------------------------------------------------------
# Boards with a USB-UART bridge (CP210x, CH34x) or native USB CDC show
# up as /dev/ttyUSB* or /dev/ttyACM*, owned by root:dialout. Without
# the group, both the CLI and the browser flasher (Web Serial in
# Chromium) fail with "permission denied" on the port.
#
# Group changes only apply to new login sessions: log out and back in
# after the first rebuild.
#
# Quick verification with a board plugged in:
#   ls -l /dev/ttyUSB* /dev/ttyACM*   # group should be dialout
#   meshtastic --info                 # dumps node + radio config

{
  # Merges with the base list in modules/core.nix (NixOS concatenates
  # extraGroups across modules).
  users.users.tom.extraGroups = [ "dialout" ];

  environment.systemPackages = [
    pkgs.python3Packages.meshtastic   # `meshtastic` CLI
  ];
}
