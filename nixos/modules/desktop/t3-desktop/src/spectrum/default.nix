{ stdenv, cmake, pkg-config, fftwFloat, pipewire }:
stdenv.mkDerivation {
  pname = "t3os-spectrum";
  version = "0.1.0";
  src = ./.;
  nativeBuildInputs = [ cmake pkg-config ];
  buildInputs = [ fftwFloat pipewire ];
  cmakeFlags = [ "-DCMAKE_BUILD_TYPE=Release" ];
}
