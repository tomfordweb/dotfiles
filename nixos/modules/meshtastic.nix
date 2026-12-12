{ pkgs, ... }:

# ------------------------------------------------------------------
# Meshtastic — CLI + serial access for LoRa boards
# ------------------------------------------------------------------
# Boards with a USB-UART bridge (CP210x, CH34x) or native USB CDC show
# up as /dev/ttyUSB* or /dev/ttyACM*, owned by root:dialout. Without
# access, the CLI, esptool and the browser flasher (Web Serial in
# Chromium) all fail with "permission denied" on the port.
#
# Two grants, on purpose:
#   - uaccess udev tag: the user at the local seat gets an ACL on the
#     port the moment a board is plugged in. Works right after the
#     rebuild, no re-login.
#   - dialout group: covers ssh sessions and anything the uaccess list
#     below does not match. Only applies to new login sessions.
#
# Quick verification with a board plugged in:
#   getfacl /dev/ttyUSB0        # should list user:tom:rw-
#   meshtastic --info           # dumps node + radio config
#
# Flashing an ESP32 board from the terminal (the meshtastic CLI only
# configures, it does not flash): esptool, with the firmware zip from
# the meshtastic/firmware GitHub releases.

let
  # uaccess is applied by 73-seat-late.rules, so the tag has to be set
  # by a rules file that sorts before it. services.udev.extraRules lands
  # in 99-local.rules, which is too late: hence a packaged 70- file.
  serialUaccessRules = pkgs.writeTextFile {
    name = "lora-serial-uaccess-rules";
    destination = "/etc/udev/rules.d/70-lora-serial-uaccess.rules";
    text = ''
      # Silicon Labs CP210x USB-UART bridge
      SUBSYSTEM=="tty", ATTRS{idVendor}=="10c4", ATTRS{idProduct}=="ea60", TAG+="uaccess"
      # WCH CH340 / CH9102 USB-UART bridges
      SUBSYSTEM=="tty", ATTRS{idVendor}=="1a86", TAG+="uaccess"
      # Espressif native USB (ESP32-S3 / C3 CDC + JTAG)
      SUBSYSTEM=="tty", ATTRS{idVendor}=="303a", TAG+="uaccess"
    '';
  };
in
{
  # Merges with the base list in modules/core.nix (NixOS concatenates
  # extraGroups across modules).
  users.users.tom.extraGroups = [ "dialout" ];

  services.udev.packages = [ serialUaccessRules ];

  environment.systemPackages = [
    pkgs.python3Packages.meshtastic   # `meshtastic` CLI
    pkgs.esptool                      # flash ESP32 boards over serial
  ];
}
