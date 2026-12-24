{
  cmake,
  nasm,
  pkg-config,
  rustPlatform,
  src,
}:

rustPlatform.buildRustPackage {
  pname = "supertalk-archive";
  version = (builtins.fromTOML (builtins.readFile "${src}/Cargo.toml")).workspace.package.version;
  inherit src;

  cargoLock = {
    lockFile = "${src}/Cargo.lock";
    allowBuiltinFetchGit = true;
  };

  nativeBuildInputs = [
    cmake
    nasm
    pkg-config
  ];

  # The Cargo build script uses CMake for Koon's BoringSSL dependency.
  dontUseCmakeConfigure = true;
  cargoTestFlags = [ "--workspace" ];

  meta.mainProgram = "supertalk-archive";
}
