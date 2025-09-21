set shell := ["nu", "-c"]

set positional-arguments

# Lists available commands
default:
	just --list

build verbosity="normal":
  #!/usr/bin/env nu
  if ("{{verbosity}}" == "verbose") {
    print "Building installer ISO image with verbosity level '{{verbosity}}'"
    (
      nix build
        -L
        --no-update-lock-file
        --show-trace
        '.#nixosConfigurations.nixblitzx86installer.config.system.build.isoImage'
    )
  } else {
    print "Building installer ISO image with verbosity level '{{verbosity}}'"
    (
      nix build
        --no-update-lock-file
        '.#nixosConfigurations.nixblitzx86installer.config.system.build.isoImage'
    )
  }

run-installer target='default':
  #!/usr/bin/env nu
  if not ('result/iso' | path exists) {
    print "Iso file not found. Run 'just build-installer' first."
    exit 1
  }

  let iso_name = ls result/iso | first | get name

  if not ('nixblitz-disk.qcow2' | path exists) {
    try {
      print "Enter the size of the image in GB:"
      let res = input | into int
      print $"Creating image file 'nixblitz-disk.qcow2' with ($res)G."
      qemu-img create -f qcow2 nixblitz-disk.qcow2 $'($res)G'
    } catch {
      print "Input must be a number."
      exit 1
    }
  }

  if ("{{target}}" == "default" or "{{target}}" == "single") {
    print "Running installer VM with a single virtio disk"
    (qemu-system-x86_64 -enable-kvm -m 16384 -smp 4
      -netdev user,id=mynet0,hostfwd=tcp::10022-:22,hostfwd=tcp::8080-:80
      -device virtio-net-pci,netdev=mynet0
      -drive file=nixblitz-disk.qcow2,if=none,id=virtio0,format=qcow2
      -device virtio-blk-pci,drive=virtio0
      -cdrom $iso_name)
  } else if ("{{target}}" == "dual") {
    print "Running installer with a local disk and usb attached disk"
  } else {
    print "Unknown target '{{target}}'. Valid targets are 'default', 'single' and 'dual'."
  }

run-installed-vm:
  #!/usr/bin/env bash
  nu installer/tools/run_vm.nu

ssh-installer-vm:
  ssh -oUserKnownHostsFile=/dev/null -oStrictHostKeyChecking=no nixos@localhost -p 10022

ssh-installed-vm:
  ssh -oUserKnownHostsFile=/dev/null -oStrictHostKeyChecking=no admin@localhost -p 10022

update-flake-locks mode="nixblitz":
  #!/usr/bin/env nu
  fd flake.lock | lines | path dirname | each { |d|
    cd $d
    print $"Updating flakes in ($d)"
    let cmd = if ("{{mode}}" == "full") {
      nix flake update
    } else if ("{{mode}}" == "nixblitz") {
      nix flake update nixblitz
    } else {
      print "Unknown mode '{{mode}}'. Valid modes are 'full' and 'nixblitz'."
    }
  }
