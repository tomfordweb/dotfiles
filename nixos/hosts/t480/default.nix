{ config, pkgs, lib, inputs, ... }:

# ------------------------------------------------------------------
# T480-only system config that must SURVIVE a reinstall.
# ------------------------------------------------------------------
# hardware-t480.nix is nixos-generate-config output and gets clobbered
# at install time — hand-written laptop config lives here instead
# (same pattern as minerva.nix for the desktop).

{
  imports = [
    ./hardware.nix              # nixos-generate-config output (T480 install)
    ../../modules/luks.nix      # cryptroot tuning; device UUID in hardware.nix
    ../../modules/laptop.nix    # brightnessctl, upower, power-profiles-daemon
    ../../modules/root-snapshots.nix # hourly btrbk snapshots of @ + @home
    ../../modules/scanner.nix   # CanoScan 9000F Mark II (SANE pixma) + xsane
    ../../modules/meshtastic.nix  # meshtastic CLI + dialout for LoRa board serial ports

    # Fingerprint driver for the Synaptics 06cb:009a sensor (see below).
    inputs.nixos-06cb-009a-fingerprint-sensor.nixosModules."06cb-009a-fingerprint-sensor"
  ];

  # Intel iGPU acceleration (VA-API). The generated hardware config
  # doesn't carry this, and without it video decode falls back to CPU.
  hardware.graphics = {
    enable = true;
    extraPackages = with pkgs; [
      intel-media-driver   # iHD — Broadwell+ (the T480's UHD 620)
      libvdpau-va-gl
    ];
  };
  environment.sessionVariables.LIBVA_DRIVER_NAME = "iHD";

  # ------------------------------------------------------------------
  # Fingerprint reader — Synaptics 06cb:009a "Prometheus" sensor.
  # ------------------------------------------------------------------
  # Mainline libfprint has no driver for this sensor (fprintd logs
  # "No driver found for USB device 06CB:009A"), so we use the
  # reverse-engineered python-validity backend behind open-fprintd, a
  # drop-in replacement that speaks the same net.reactivated.Fprint
  # D-Bus API. The module force-disables services.fprintd.
  #
  # One-time bring-up after the first rebuild (downloads the sensor
  # firmware blob, which is not redistributable so can't be baked in):
  #   sudo systemctl stop python3-validity
  #   sudo validity-sensors-firmware
  #   sudo systemctl start python3-validity
  #   fprintd-enroll                 # then touch the sensor a few times
  #   fprintd-verify                 # sanity check
  #
  # The LUKS boot passphrase is unaffected — it runs before any of this
  # exists — so disk unlock at boot still needs the password.
  services."06cb-009a-fingerprint-sensor" = {
    enable = true;
    backend = "python-validity";
  };

  # pam_fprintd talks to open-fprintd over D-Bus, but NixOS only wires
  # fingerprint into PAM when services.fprintd is enabled (it isn't here),
  # so opt the relevant stacks in by hand. sudo tries the finger first and
  # falls back to the password, so nothing is lost if the reader misbehaves.
  #
  # Fingerprint is for escalation INSIDE the session only: sudo and GUI
  # polkit prompts (hyprpolkitagent → polkit-1 PAM stack). NOT enabled for
  # login (TTY/getty), hyprlock, or sddm — hyprlock's native
  # auth{fingerprint} demanded password AND finger in practice, so it was
  # removed from config/hypr/hyprlock.conf; login and the lock screen are
  # password-only by design.
  security.pam.services = {
    sudo.fprintAuth = true;       # sudo prompts (CLI)
    polkit-1.fprintAuth = true;   # GUI privilege prompts via hyprpolkitagent
  };
}
