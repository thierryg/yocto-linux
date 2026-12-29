# Lab 2: predict the final value of each P variable. This recipe is never built.
SUMMARY = "Variables to predict in Lab 2"
LICENSE = "MIT"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/MIT;md5=0835ade698e0bcf8506ecda2f7b4f302"
EXCLUDE_FROM_WORLD = "1"
BBCLASSEXTEND = "native"

require predict.inc

# Part A. Assignment operators
P01 ?= "one"
P01 ?= "two"

P02 ??= "recipe"

P03 ?= "recipe"

P04 ??= "one"
P04 += "two"

LEVEL = "1"
P05 = "v${LEVEL}"
P06 := "v${LEVEL}"
LEVEL = "2"

P07 = "mid"
P07 =+ "first"
P07 .= "-last"

# Part B. Append, prepend, and remove
P08 = "one"
P08:append = " two"
P08 = "three"
P08 += "four"

P09 = "a b a c"
P09:remove = "a"
P09:append = " a d"

P10 = "usb-host usb"
P10:remove = "usb"

# Part C. Conditional overrides, with MACHINE = "qemuarm64"
P11 = "generic"
P11:qemuarm64 = "board"
P11:aarch64 = "arch"

P12 = "base"
P12:append:qemuarm64 = " board"
P12:append:qemux86-64 = " pc"

P13 = "base"
P13:qemuarm64:append = " board"

P14 = "base"
P14:append = " all"
P14:qemuarm64 = "board"

# Part D. Several files
P15 ?= "recipe"
P16 = "recipe"
P17 = "recipe"
P18 = "recipe"

# Part E. Python, variants, and missing variables
P19 = "recipe"
P19:append = " more"
P20 = "recipe"
python () {
    d.setVar("P19", "python")
    d.appendVar("P20", " python")
}

P21 = "target"
P21:class-native = "host"

P22 = "${P_MISSING}/bin"
