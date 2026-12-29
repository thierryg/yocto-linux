# Select the root file system slot. "slot" can be set in the U-Boot
# environment; slot A is the default.
test -n "${slot}" || setenv slot a

setenv partition 2
test "${slot}" = "b" && setenv partition 3

echo "Booting slot ${slot} (partition ${partition})"
setenv bootargs "root=PARTLABEL=rootfs_${slot} ro rootwait console=ttyAMA0,115200 net.ifnames=0"

load ${devtype} ${devnum}:${partition} ${kernel_addr_r} /boot/Image && booti ${kernel_addr_r} - ${fdtcontroladdr}
echo "Slot ${slot} does not boot"
