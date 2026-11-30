# SPDX-License-Identifier: MIT
{
  description = "Development shell for nullmark";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs =
    { nixpkgs, ... }:
    let
      system = "aarch64-darwin";
      pkgs = import nixpkgs { inherit system; };
      llvm = pkgs.llvmPackages_23;
      # The cc-wrapper's libc++ is not the Xcode SDK libc++. MuPDF's C++ then
      # fails in the SDK sys/resource.h (unknown type uint8_t). compiler-rt
      # still comes from the wrapper's resource dir, so libFuzzer and the
      # sanitizers link.
      clangUnwrapped = llvm.clang-unwrapped;
      resourceDir = "${llvm.clang}/resource-root";
      # One prefix so NULLMARK_LLVM_BIN can name clang, clang-tidy and clang-format together.
      llvmBin = pkgs.runCommand "nullmark-llvm-bin" { } ''
        mkdir -p "$out/bin"
        cat > "$out/bin/clang" <<EOF
        #!/bin/sh
        exec ${clangUnwrapped}/bin/clang -resource-dir ${pkgs.lib.escapeShellArg resourceDir} "\$@"
        EOF
        cat > "$out/bin/clang++" <<EOF
        #!/bin/sh
        exec ${clangUnwrapped}/bin/clang++ -resource-dir ${pkgs.lib.escapeShellArg resourceDir} "\$@"
        EOF
        chmod 755 "$out/bin/clang" "$out/bin/clang++"
        ln -s "${pkgs.lib.getExe' llvm.clang-tools "clang-format"}" "$out/bin/clang-format"
        ln -s "${pkgs.lib.getExe' llvm.clang-tools "clang-tidy"}" "$out/bin/clang-tidy"
        ln -s "${pkgs.lib.getExe' llvm.llvm "llvm-cov"}" "$out/bin/llvm-cov"
        ln -s "${pkgs.lib.getExe' llvm.llvm "llvm-symbolizer"}" "$out/bin/llvm-symbolizer"
        cat > "$out/bin/gcov" <<EOF
        #!/bin/sh
        exec ${pkgs.lib.getExe' llvm.llvm "llvm-cov"} gcov "\$@"
        EOF
        chmod 755 "$out/bin/gcov"
      '';
    in
    {
      # stdenv's cc wrapper puts its ld and libc++ ahead of the Xcode SDK.
      devShells.${system}.default = pkgs.mkShellNoCC {
        packages = [
          llvmBin
          pkgs.cppcheck
          pkgs.mise
          pkgs.just
          pkgs.cmake
          pkgs.ninja
          pkgs.uv
          pkgs.python3
          pkgs.pipx
          pkgs.ruff
          pkgs.swiftlint
          pkgs.xcodegen
          pkgs.lefthook
          pkgs.actionlint
          pkgs.zizmor
          pkgs.gitleaks
          pkgs.shellcheck
          pkgs.gcovr
          pkgs.reuse
          pkgs.osv-scanner
        ];

        shellHook = ''
          export NULLMARK_LLVM_BIN=${pkgs.lib.escapeShellArg "${llvmBin}/bin"}
          export NULLMARK_CPPCHECK=${pkgs.lib.escapeShellArg "${pkgs.cppcheck}/bin/cppcheck"}
          # The stdenv sets DEVELOPER_DIR to a Nix SDK before this hook runs.
          # xcode-select returns that value while it is set.
          unset DEVELOPER_DIR
          unset SDKROOT
          export DEVELOPER_DIR="$(/usr/bin/xcode-select -p)"
          export SDKROOT="$(/usr/bin/xcrun --sdk macosx --show-sdk-path)"
          export MACOSX_DEPLOYMENT_TARGET=27.0
          unset NIX_CFLAGS_COMPILE NIX_LDFLAGS NIX_CFLAGS_LINK \
            NIX_CXXSTDLIB_COMPILE NIX_CXXSTDLIB_LINK NIX_HARDENING_ENABLE
        '';
      };
    };
}
