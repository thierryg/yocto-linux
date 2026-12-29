# ACME gateway: choose the first slot of BOOT_ORDER that still has attempts left.
# RAUC reads and writes BOOT_ORDER, BOOT_A_LEFT, and BOOT_B_LEFT from Linux.
if test -z "${BOOT_ORDER}"; then
  # First boot. saveenv writes one of the two copies, and fw_printenv needs
  # both: save here, and again below.
  setenv BOOT_ORDER "A B"
  saveenv
fi
test -n "${BOOT_A_LEFT}" || setenv BOOT_A_LEFT 3
test -n "${BOOT_B_LEFT}" || setenv BOOT_B_LEFT 3

setenv slot
for s in ${BOOT_ORDER}; do
  if test -n "${slot}"; then
    true
  elif test "${s}" = "A"; then
    if test ${BOOT_A_LEFT} -gt 0; then
      setexpr BOOT_A_LEFT ${BOOT_A_LEFT} - 1
      setenv slot A
      setenv part 2
      setenv left ${BOOT_A_LEFT}
    fi
  elif test "${s}" = "B"; then
    if test ${BOOT_B_LEFT} -gt 0; then
      setexpr BOOT_B_LEFT ${BOOT_B_LEFT} - 1
      setenv slot B
      setenv part 3
      setenv left ${BOOT_B_LEFT}
    fi
  fi
done

if test -z "${slot}"; then
  echo "ACME: no bootable slot, counters set to 3"
  setenv BOOT_A_LEFT 3
  setenv BOOT_B_LEFT 3
  saveenv
  reset
fi

# Save the lower counter before the kernel starts: a hang must cost an attempt.
echo "ACME: slot ${slot}, attempts left after this one: ${left}"
setenv boot_part ${part}
setenv bootargs console=ttyAMA0 root=/dev/vda${part} rootwait ro panic=5 rauc.slot=${slot}
setenv slot
setenv part
setenv left
saveenv

load virtio 0:${boot_part} ${kernel_addr_r} /boot/Image && booti ${kernel_addr_r} - ${fdt_addr}

# The kernel is missing or damaged: try again, which uses the next attempt.
reset
