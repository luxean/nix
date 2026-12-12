{ lib, pkgs, ... }:

{
  networking.networkmanager.enable = true;

  nix.settings.experimental-features = [ "nix-command" "flakes" ];
  nixpkgs.config.allowUnfree = true;

  time.timeZone = "Europe/Bratislava";
  i18n.defaultLocale = "en_US.UTF-8";

  users.users.lukas = {
    isNormalUser = true;
    extraGroups = [ "wheel" "networkmanager" ];
    shell = pkgs.zsh;
  };
  programs.zsh.enable = true;

  programs.niri.enable = true;
  services.greetd = {
    enable = lib.mkDefault true;
    settings.default_session = {
      command = "${pkgs.tuigreet}/bin/tuigreet --time --cmd niri-session";
      user = "greeter";
    };
  };

  hardware.graphics.enable = true;

  services.pipewire = {
    enable = true;
    alsa.enable = true;
    pulse.enable = true;
  };
  security.rtkit.enable = true;

  services.libinput.enable = true;
  services.upower.enable = true;

  environment.etc."codex/config.toml".text = ''
    [tui]
    status_line = ["context-used", "five-hour-limit", "weekly-limit", "model-with-reasoning", "current-dir", "thread-name"]
  '';

  environment.systemPackages = [ pkgs.git ];
}
