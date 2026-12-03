{ ... }: {
  services.tailscale = {
    enable = true;
    useRoutingFeatures = "both";
    extraDaemonFlags = [
      "--no-logs-no-support"
    ];
  };
}
