#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-only
set -eu
umask 077
die() { echo "Skyline: $*" >&2; exit 1; }
case "$*" in
    -y|--check) mode=$1 ;;
    *) die "Использование: sh install.sh --check или sh install.sh -y" ;;
esac
app=skyline-2.0.4-r48-nanopi-r3s-generic.apk
core=tachyon-core-aarch64-v0.7.7.apk
app_sha=d120f4f2e714042072a7c7cf58e0803a7f299f1bcc2a8877ad5d8a85c996b01c
core_sha=068cb20715c95e358988fe24eaa3b8bedbe487aee2a715c86fcebb4ca9d1b4c8
bin_sha=61f1768401671afb6db0f34ad898315f21e010a85bfb1aa918bc5131fa1b7d3f
echo "Skyline Aurora 2.0.4-r48 • NanoPi R3S / Xiaomi AX3000T • тестовая сборка"
[ "$(id -u)" = 0 ] || die "Войдите через SSH как root."
[ -r /etc/openwrt_release ] || die "Нужна OpenWrt."
. /etc/openwrt_release
case "${DISTRIB_RELEASE:-}" in 25.12.*) ;; *) die "Нужна OpenWrt 25.12.x." ;; esac
board=$(cat /tmp/sysinfo/board_name)
case "$board/${DISTRIB_ARCH:-}" in
    friendlyarm,nanopi-r3s/aarch64_generic) ;;
    xiaomi,mi-router-ax3000t/aarch64_cortex-a53|xiaomi,mi-router-ax3000t-ubootmod/aarch64_cortex-a53)
        app=skyline-2.0.4-r48-ax3000t-cortex-a53.apk
        app_sha=b912b146168f6ff54840701f5d9af9949c5947113ff7281eb51d3d6652ad127f ;;
    *) die "Неподдерживаемая модель или архитектура: $board / ${DISTRIB_ARCH:-?}" ;;
esac
echo "$board → $app"
for tool in apk wget sha256sum tar mktemp; do
    command -v "$tool" >/dev/null || die "Отсутствует $tool"
done
installed() { apk info -e "$1" >/dev/null 2>&1; }
if installed luci-app-tachyon || [ -d /usr/lib/tachyon ] || [ -e /usr/libexec/rpcd/tachyon ]; then
    die "Обнаружен старый Tachyon. Для 1.x нужна отдельная миграция."
fi
old=$(apk list -I tachyon 2>/dev/null | sed -n 's/^tachyon-\([0-9][^ ]*\) .*/\1/p')
if installed tachyon; then
    case "$old" in
        2.0.4-r48) ;;
        2.*) [ "$(apk version -t "$old" 2.0.4-r48)" = '<' ] || die "Не понижаю версию $old." ;;
        *) die "Неподдерживаемая версия Tachyon: $old" ;;
    esac
    echo "Будет проверена замена пакета tachyon $old. Возможен перерыв связи."
elif [ -e /usr/bin/tachyon ]; then
    die "Обнаружена неуправляемая установка Tachyon."
fi
free_kb() { df -k "$1" | awk 'END {print $(NF-2)}'; }
ram_total=$(awk '/^MemTotal:/ {print $2}' /proc/meminfo)
ram_available=$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)
echo "Оперативная память: ${ram_available:-?} КиБ доступно из ${ram_total:-?} КиБ"
if [ -n "$ram_available" ] && [ "$ram_available" -lt 32768 ]; then
    die "Для установки освободите не менее 32 МиБ оперативной памяти."
fi
[ "$(free_kb /tmp)" -ge 24576 ] || die "Освободите 24 МиБ в /tmp."
tmp=$(mktemp -d /tmp/skyline.XXXXXX)
trap 'rm -rf "$tmp"' EXIT
trap 'exit 1' INT TERM HUP
fetch() {
    wget -O "$tmp/$1" "$2/$1" || die "Ошибка загрузки $1"
    echo "$3  $tmp/$1" | sha256sum -c - || die "Ошибка SHA-256 для $1"
}
fetch "$app" https://github.com/Sasha174ru/skyline/releases/download/v2.0.4-r48 "$app_sha"
need_core=yes
if [ -x /usr/bin/tachyon-core ]; then
    /usr/bin/tachyon-core version || die "Не работает установленное ядро."
    need_core=no
    echo "Сохраняю установленное ядро."
else
    fetch "$core" https://github.com/Dushnilin/tachyon-core/releases/download/v0.7.7 "$core_sha"
fi
deps=""
for p in ca-bundle curl nftables ip-full kmod-nft-tproxy kmod-tun kmod-inet-diag; do
    installed "$p" || deps="$deps $p"
done
echo "Недостающие зависимости:${deps:- нет}"
[ "$mode" = -y ] || { echo "Проверка загрузки завершена. Изменений нет."; exit 0; }
if [ "$old" = 2.0.4-r48 ] && echo "$bin_sha  /usr/bin/tachyon" | sha256sum -c - && [ "$need_core" = no ] && [ -z "$deps" ] && /etc/init.d/tachyon running; then
    echo "Skyline r48 уже запущен."
    exit 0
fi
required=48128
case "$(awk '$2=="/overlay" {print $3}' /proc/mounts)" in
    ubifs|jffs2) required=30720 ;;
esac
cd /
set --
for path in etc/config etc/tachyon etc/tachyon-core etc/crontabs etc/nftables.d; do
    if [ -e "$path" ]; then set -- "$@" "$path"; fi
done
[ "$#" -gt 0 ] || die "Не найдена конфигурация."
config_kb=$(du -sk "$@" | awk '{s+=$1} END {print s+0}')
[ "$(free_kb /etc)" -ge "$((required+config_kb))" ] || die "Недостаточно места для установки и копии настроек."
backup=$(mktemp -d /root/skyline-backup.XXXXXX)
tar -czf "$backup/config.tar.gz" "$@"
tar -tzf "$backup/config.tar.gz" >/dev/null
echo "Копия настроек: $backup/config.tar.gz"
if [ -n "$deps" ]; then
    apk update
    apk add $deps
fi
set -- "$tmp/$app"
if [ "$need_core" = yes ]; then set -- "$tmp/$core" "$@"; fi
[ "$(free_kb /etc)" -ge "$required" ] || die "Недостаточно места после установки зависимостей."
umask 022
apk add --allow-untrusted --no-network --repositories-file /dev/null --force-reinstall "$@" || die "Ошибка apk. Копия настроек в $backup."
echo "$bin_sha  /usr/bin/tachyon" | sha256sum -c - || die "Бинарный файл отличается от r48."
/usr/bin/tachyon --version
/usr/bin/tachyon-core version
/etc/init.d/tachyon enable
/etc/init.d/tachyon running >/dev/null 2>&1 || /etc/init.d/tachyon start
sleep 3
/etc/init.d/tachyon running || die "Служба не запустилась. Проверьте logread -e tachyon."
echo "Skyline установлен. Откройте LuCI → Службы → Tachyon."
