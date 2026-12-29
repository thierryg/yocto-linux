# Lab 17: choose the first slot of BOOT_ORDER that still has attempts left.
# RAUC reads and writes BOOT_ORDER, BOOT_A_LEFT, and BOOT_B_LEFT from Linux.
if test -z "${BOOT_ORDER}"; then
  # First boot. saveenv writes one of the two copies, and fw_printenv needs
  # both: save here, and again below.
  setenv BOOT_ORDER "A B"
  saveenv
fi
test -n "${BOOT_A_LEFT}" || setenv BOOT_A_LEFT 3
test -n "${BOOT_B_LEFT}" || setenv BOOT_B_LEFT 3

# TODO: for each slot of BOOT_ORDER:
#   - skip it if its counter is 0
#   - else decrement the counter, and keep the slot name and partition number
# TODO: if no slot is left, set both counters to 3, save, and reset
# TODO: set bootargs with root= and rauc.slot=, and SAVE the environment
# TODO: load /boot/Image from the partition of the slot, and start it
#   (load virtio 0:<partition> ${kernel_addr_r} ..., booti ... - ${fdt_addr})

echo "LAB17: boot.cmd is not complete"
