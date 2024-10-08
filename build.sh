#!/bin/sh

# Shell script for building the basetools.
#
# Usage: ./build.sh <VERSION> <TARGET-PLATFORM-SPEC>
#
#    <TARGET-PLATFORM-SPEC> is a formatted string that has form <TARGET-PLATFORM-NAME>-<TARGET-PLATFORM-VERSION>-<TARGET-PLATFORM-ARCH>
#
#    <TARGET-PLATFORM-NAME> : linux, freebsd, openbsd, netbsd, etc
#
#    <TARGET-PLATFORM-VERSION> : the platform version to be built with. It usually matches the pattern X.Y, e.g. 11.0, 12.0, 12.6
#
#    <TARGET-PLATFORM-ARCH> : x86_64, amd64, loongarch64, aarch64, riscv64, ppc64le, s390x, etc
#
#    <TARGET-PLATFORM-SPEC> examples:
#        freebsd-13.2-amd64
#        openbsd-7.4-amd64
#        netbsd-9.1-amd64
#
#        linux-x86_64
#
#############################################################

set -e

unset IFS

COLOR_GREEN='\033[0;32m'
COLOR_PURPLE='\033[0;35m'
COLOR_OFF='\033[0m'

run() {
    printf '%b\n' "${COLOR_PURPLE}==>${COLOR_OFF} ${COLOR_GREEN}$*${COLOR_OFF}" 2>&1
    "$@"
}

#############################################################

[ -f cacert.pem ] && run export SSL_CERT_FILE="$PWD/cacert.pem"

[ -f ppkg ] || {
    if command -v curl > /dev/null ; then
        run curl --fail -LO https://raw.githubusercontent.com/leleliu008/ppkg/master/ppkg
    elif command -v wget > /dev/null ; then
        run wget https://raw.githubusercontent.com/leleliu008/ppkg/master/ppkg
    fi
}

run chmod a+x ppkg

#############################################################

[ -z "$1" ] && abort 1 "Usage: $0 <VERSION> <TARGET-PLATFORM-SPEC>, <VERSION> is unspecified."
[ -z "$2" ] && abort 1 "Usage: $0 <VERSION> <TARGET-PLATFORM-SPEC>, <TARGET-PLATFORM-SPEC> is unspecified."

#############################################################

case $2 in
    linux-*)
        TARGET=
        PPKG_SETUP_ARGS=
        PPKG_INSTALL_ARGS='--static'
        ;;
    macos-*)
        TARGET="$2"
        PPKG_SETUP_ARGS=
        PPKG_INSTALL_ARGS="--target=$TARGET"
        ;;
    *)  TARGET="$2"
        PPKG_SETUP_ARGS='--syspm'
        PPKG_INSTALL_ARGS="--target=$TARGET --static"
esac

PPKG_PKGS='bash coreutils findutils diffutils patch grep gsed gawk gmake bsdtar tree xxd jq yq d2 elftool patchelf'

#############################################################

export GITHUB_ACTIONS=true

run ./ppkg setup $PPKG_SETUP_ARGS
run ./ppkg update
run ./ppkg install $PPKG_PKGS $PPKG_INSTALL_ARGS

#############################################################

run install -d out

DEST="$PWD/out"

for PKGNAME in $PPKG_PKGS
do
    if [ -z "$TARGET" ] ; then
        PKGSPEC="$PKGNAME"
    else
        PKGSPEC="$TARGET/$PKGNAME"
    fi

    PACKAGE_INSTALLED_DIR="$(./ppkg show "$PKGSPEC" --prefix)"

    run cd "$PACKAGE_INSTALLED_DIR"
    run mv .ppkg/RECEIPT.yml "$DEST/$PKGNAME.yml"
    run mv * "$DEST/"
    run cd -
done

XX="basetools-$1-$2"

run mv out "$XX"

run bsdtar cvaPf "$XX.tar.xz" "$XX"
