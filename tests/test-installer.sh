#!/bin/sh
# Regression tests for the installer platform matrix. No router operations.
set -eu
installer=${1:-install.sh}
selector=$(sed -n '/^select_platform() {$/,/^}$/p' "$installer")
[ -n "$selector" ]
version=2.0.4-r53
die() { exit 1; }
eval "$selector"
check() (
    expected=$1; shift
    select_platform "$@"
    [ "$family/$ext" = "$expected" ]
)
reject() (
    if (select_platform "$@"); then exit 1; fi
)
check aarch64/apk 25.12.7 aarch64_generic aarch64 no
check aarch64/apk 25.12.7 aarch64_cortex-a53 aarch64 no
check aarch64/apk 25.12.7 aarch64_cortex-a72 aarch64 no
check aarch64/ipk 24.10.7 aarch64_cortex-a53 aarch64 no
check x86_64/apk 25.12.7 x86_64 x86_64 no
check x86_64/ipk 24.10.7 x86_64 x86_64 no
check armv7/apk 25.12.7 arm_cortex-a15_neon-vfpv4 armv7l yes
check armv7/ipk 24.10.7 arm_cortex-a9_vfpv3-d16 armv7l yes
reject 25.12.7 aarch64_generic x86_64 no
reject 25.12.7 arm_cortex-a7_neon-vfpv4 armv7l no
reject 25.12.7 mips_24kc mips no
reject 25.12.7 i386_pentium4 i686 no
reject 23.05.5 aarch64_generic aarch64 no
reject 25.12.7 arm_arm1176jzf-s_vfp armv6l yes
printf '%s\n' '14 platform selection cases passed'
