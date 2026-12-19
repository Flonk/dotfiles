{ pkgs }:
pkgs.rustPlatform.buildRustPackage {
  pname = "t3cron";
  version = "0.1.0";
  src = ./.;
  cargoLock.lockFile = ./Cargo.lock;
  nativeBuildInputs = [ pkgs.pkg-config ];
  buildInputs = [ pkgs.sqlite ];
}
