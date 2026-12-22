{
  description = "Blender with CUDA for a Pascal GPU (ie. GTX 1070), built with capped parallelism for low RAM";

  # No inputs on purpose: the package is built from the nixpkgs that the caller
  # passes in (home-manager's `pkgs`), so every non-CUDA dependency keeps
  # coming from cache.nixos.org and only the CUDA parts compile locally.
  outputs = { self }: {
    lib.mkBlender =
      {
        pkgs,
        # Compute capabilities to build CUDA kernels for. 6.1 = GTX 10xx (Pascal).
        cudaCapabilities ? [ "6.1" ],
        # Parallel compile jobs (each C++ job can take ~1-2 GB of RAM).
        cores ? 6,
        # Jobs allowed at once for Blender's heaviest translation units.
        heavyJobs ? 2,
        # Concurrent link jobs. Linking Blender alone can take several GB.
        linkJobs ? 1,
      }:
      let
        inherit (pkgs) lib;

        # Run the build with at most `cores` jobs, whatever nix.conf allows.
        lowRam =
          drv:
          drv.overrideAttrs (old: {
            preConfigure = ''
              if [ "''${NIX_BUILD_CORES:-0}" -eq 0 ] || [ "$NIX_BUILD_CORES" -gt ${toString cores} ]; then
                export NIX_BUILD_CORES=${toString cores}
              fi
            '' + (old.preConfigure or "");
          });

        # Separate nixpkgs instance, only for the CUDA build:
        #  - CUDA 13 dropped Pascal, so cudaPackages points to CUDA 12 here.
        #  - Kernels are built only for the listed capabilities, not every
        #    architecture CUDA supports, which saves a lot of time and RAM.
        pkgsCuda = import pkgs.path {
          inherit (pkgs.stdenv.hostPlatform) system;
          config = {
            allowUnfree = true;
            inherit cudaCapabilities;
            cudaForwardCompat = false;
          };
          overlays = [
            (final: prev: {
              cudaPackages = final.cudaPackages_12;
              opensubdiv = lowRam prev.opensubdiv;
              openimagedenoise = lowRam prev.openimagedenoise;
              pythonPackagesExtensions = prev.pythonPackagesExtensions ++ [
                (pyFinal: pyPrev: { openusd = lowRam pyPrev.openusd; })
              ];
            })
          ];
        };
      in
      (lowRam (pkgsCuda.blender.override { cudaSupport = true; })).overrideAttrs (old: {
        # Use Ninja so Blender's job pools can keep heavy and link steps apart
        # from the normal compile jobs.
        nativeBuildInputs = (old.nativeBuildInputs or [ ]) ++ [ pkgsCuda.ninja ];
        cmakeFlags = (old.cmakeFlags or [ ]) ++ [
          (lib.cmakeBool "WITH_NINJA_POOL_JOBS" true)
          (lib.cmakeFeature "NINJA_MAX_NUM_PARALLEL_COMPILE_JOBS" (toString cores))
          (lib.cmakeFeature "NINJA_MAX_NUM_PARALLEL_COMPILE_HEAVY_JOBS" (toString heavyJobs))
          (lib.cmakeFeature "NINJA_MAX_NUM_PARALLEL_LINK_JOBS" (toString linkJobs))
          # Compile the CUDA kernels one at a time: each nvcc run uses several GB.
          (lib.cmakeBool "WITH_CYCLES_PARALLEL_DEVICE_KERNEL_BUILD" false)
        ];
      });

    overlays.default = final: prev: {
      blender-cuda-lowram = self.lib.mkBlender { pkgs = final; };
    };
  };
}
