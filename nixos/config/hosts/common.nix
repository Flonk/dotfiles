{
  config,
  lib,
  pkgs,
  ...
}:
let
  adminUser = config.t3os.host.adminUser;
  authorizedKeys = config.t3os.host.ssh.authorizedKeys;
  pqSafeHostKeyAlgorithms = [
    "ssh-mldsa44-ed25519"
    "ssh-mldsa44-ed25519-cert"
    "ssh-ed25519"
    "ssh-ed25519-cert-v01@openssh.com"
    "sk-ssh-ed25519@openssh.com"
    "sk-ssh-ed25519-cert-v01@openssh.com"
    "rsa-sha2-512"
    "rsa-sha2-512-cert-v01@openssh.com"
    "rsa-sha2-256"
    "rsa-sha2-256-cert-v01@openssh.com"
  ];
in
{
  imports = [
    ../../modules/assorted/avahi/system.nix
    ../../modules/core/eventbus/system.nix
    ../../modules/core/t3os-scripts/system.nix
    ../../modules/core/sops/system.nix
    ../../modules/core/ssh/system.nix
    ../../modules/desktop/stylix/system.nix
    ../../modules/desktop/audio/system.nix
    ../../modules/development/dnsmasq/system.nix
    ../../modules/development/qemu/system.nix
    ../../modules/os/ipu6/system.nix
    ../../modules/os/memory-pressure/system.nix
    ../../modules/os/powersaver/system.nix
    ../../modules/projects/andamp/system.nix
    ../../modules/projects/andamp/CEFKM/system.nix
    ../../modules/projects/andamp/CEIFRS/system.nix
    ../../modules/projects/andamp/modules/vpn3it/system.nix
    ../../modules/projects/personal/smallweb/system.nix
  ];

  config = lib.mkMerge [
    {
      networking.hostName = config.t3os.whoami.host;

      nixpkgs.config.allowUnfree = true;

      nix.gc = {
        automatic = true;
        dates = "weekly";
        options = "--delete-older-than 7d";
      };

      nix.settings = {
        experimental-features = [
          "nix-command"
          "flakes"
        ];
        auto-optimise-store = true;
        max-jobs = "auto";
        cores = 0;
        substituters = [
          "https://nix-community.cachix.org"
        ];
        trusted-public-keys = [
          "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
        ];
      };

      security.pki.caCertificateBlacklist = [
        "emSign Root CA - G1"
      ];

      environment.systemPackages = with pkgs; [
        home-manager

        git
        micro

        curl
        wget

        iproute2
        nettools
        bind
        iputils
        nmap
        whois
      ];

      services.openssh.enable = true;
      services.openssh.settings.PubkeyAcceptedAlgorithms = lib.concatStringsSep "," pqSafeHostKeyAlgorithms;

      programs.ssh.kexAlgorithms = [
        "mlkem768x25519-sha256"
        "sntrup761x25519-sha512"
        "sntrup761x25519-sha512@openssh.com"
        "curve25519-sha256"
        "curve25519-sha256@libssh.org"
      ];
      programs.ssh.hostKeyAlgorithms = pqSafeHostKeyAlgorithms;

      sops.age = {
        keyFile = "/var/lib/sops-nix/key.txt";
        sshKeyPaths = [ ];
        generateKey = false;
      };

      programs.zsh.enable = true;
      users.defaultUserShell = pkgs.zsh;
    }
    (lib.mkIf (authorizedKeys != [ ]) {
      users.users.root.openssh.authorizedKeys.keys = authorizedKeys;
    })
    (lib.mkIf (adminUser != null) {
      users.users.${adminUser} = {
        isNormalUser = lib.mkDefault true;
        group = lib.mkForce adminUser;
        extraGroups = [ "wheel" ];
        linger = true;
        openssh.authorizedKeys.keys = authorizedKeys;
      };
      users.groups.${adminUser} = { };
    })
  ];

}
