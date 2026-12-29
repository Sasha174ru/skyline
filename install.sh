#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-only
set -eu
umask 077
die() { echo "Skyline: $*" >&2; exit 1; }
case "$*" in
    -y|--check) mode=$1 ;;
    *) die "Использование: sh install.sh --check или sh install.sh -y" ;;
esac
version=2.0.4-r55
release_url="https://github.com/Sasha174ru/skyline/releases/download/v$version"
core_url=https://github.com/Dushnilin/tachyon-core/releases/download/v0.7.7
[ "$(id -u)" = 0 ] || die "Войдите через SSH как root."
[ -r /etc/openwrt_release ] || die "Нужна OpenWrt."
. /etc/openwrt_release
board=$(cat /tmp/sysinfo/board_name 2>/dev/null || true)
[ -n "$board" ] || board=$(cat /tmp/sysinfo/model 2>/dev/null || true)
board=${board:-unknown}
machine=$(uname -m)
arch=${DISTRIB_ARCH:-unknown}
echo "Skyline Aurora $version"
echo "Устройство: $board • OpenWrt ${DISTRIB_RELEASE:-?} • $arch / $machine"
select_platform() {
    case "$1" in
        25.12.*) manager=apk; ext=apk; package_version=$version ;;
        24.10.*) manager=opkg; ext=ipk; package_version=2.0.4-55 ;;
        *) die "Поддерживается OpenWrt 25.12.x (APK) и 24.10.x (OPKG)." ;;
    esac
    case "$2/$3" in
        aarch64_*/aarch64|aarch64/aarch64) family=aarch64 ;;
        x86_64/x86_64) family=x86_64 ;;
        arm_cortex-a5*/armv7l|arm_cortex-a7*/armv7l|arm_cortex-a8*/armv7l|arm_cortex-a9*/armv7l|arm_cortex-a12*/armv7l|arm_cortex-a15*/armv7l|arm_cortex-a17*/armv7l)
            [ "$4" = yes ] || die "ARMv7: требуется аппаратный VFPv3 или VFPv4."
            family=armv7 ;;
        *) die "Для $2 / $3 пока нет совместимой сборки Skyline." ;;
    esac
}
arm_vfp=no
if grep -Eq '^Features[[:space:]]*:.*[[:space:]](vfpv3|vfpv4|vfpv3d16)([[:space:]]|$)' /proc/cpuinfo; then arm_vfp=yes; fi
select_platform "${DISTRIB_RELEASE:-}" "$arch" "$machine" "$arm_vfp"
app=skyline-$family-v$version.$ext
core=tachyon-core-$family-v0.7.7.$ext
# Release manifest: replaced by the packaging script with verified digests.
case "$family/$ext" in
    # BEGIN RELEASE DIGESTS
    aarch64/apk) app_sha=f65ff9d99a3f7400c7c3f7459b9e00e07132eae883b16aa5c1efae6790861b9c; core_sha=068cb20715c95e358988fe24eaa3b8bedbe487aee2a715c86fcebb4ca9d1b4c8; bin_sha=d5a15b1d3358d9875288d59bae15c2ee2f6d860f0c41e659c09a7d208c36e707 ;;
    aarch64/ipk) app_sha=b829072eaba1e216923f9af13d5d992078c60635910178d18459d452cab3d633; core_sha=6be652ef95faaa83f847e92b60be11b4cc2e076cc003202fa1a5e76f9618b1e6; bin_sha=d5a15b1d3358d9875288d59bae15c2ee2f6d860f0c41e659c09a7d208c36e707 ;;
    armv7/apk) app_sha=cf8dfa03ee555a4640359193b2060860be2b9c123e0b4e518d741a337b511dd5; core_sha=284f9e74510dac1c8a0e37a32ba7f1e39695e05842ccda620c7d2529e0b4b6c9; bin_sha=bc2101e1de1821994441e86dccef65222f66c4ca28fcbe4b4c5b7a8df3a3390c ;;
    armv7/ipk) app_sha=4d8242ea7086b40de8f534d30d689811c8bb4bb7daf4a6b03485ec5c3b2c1921; core_sha=f73a191fa36b436e718b1b5d858d9e91b363fd62520aa9c71dc1ee057378c005; bin_sha=bc2101e1de1821994441e86dccef65222f66c4ca28fcbe4b4c5b7a8df3a3390c ;;
    x86_64/apk) app_sha=9d5439e873e071fb629715d07e407c106719bff2b8276a0593d43b302a412cc9; core_sha=543b3d82cad4abdc3f87635887608f834b1e1c78bf7aab7f59eccf788c5c5e30; bin_sha=5eb8a5a4f88c4561f5e5383268766559cefbe888c4fac6b68d60780a903ce697 ;;
    x86_64/ipk) app_sha=5528abc226a5bc57697a505fb24e3b0b5603a6b657060dc8b13826507819f8c0; core_sha=112f8a6da9a39d9b700a1a5be5a84a43557ae260182c978e52222dd42f143b75; bin_sha=5eb8a5a4f88c4561f5e5383268766559cefbe888c4fac6b68d60780a903ce697 ;;
    # END RELEASE DIGESTS
    *) die "Нет контрольных сумм для выбранного пакета." ;;
esac
echo "Выбран пакет: $app ($manager)"
for tool in "$manager" wget sha256sum tar mktemp; do
    command -v "$tool" >/dev/null || die "Отсутствует $tool"
done
installed() {
    if [ "$manager" = apk ]; then
        apk info -e "$1" >/dev/null 2>&1
    else
        opkg status "$1" 2>/dev/null | grep -q '^Status: .* installed$'
    fi
}
if installed luci-app-tachyon || [ -d /usr/lib/tachyon ] || [ -e /usr/libexec/rpcd/tachyon ]; then
    die "Обнаружен старый Tachyon. Для 1.x нужна отдельная миграция."
fi
if [ "$manager" = apk ]; then
    old=$(apk list -I tachyon 2>/dev/null | sed -n 's/^tachyon-\([0-9][^ ]*\) .*/\1/p')
else
    old=$(opkg status tachyon 2>/dev/null | sed -n 's/^Version: //p')
fi
if installed tachyon; then
    case "$old" in
        "$package_version") ;;
        2.*)
            if [ "$manager" = apk ]; then
                [ "$(apk version -t "$old" "$package_version")" = '<' ] || die "Не понижаю версию $old."
            else
                opkg compare-versions "$old" '<' "$package_version" || die "Не понижаю версию $old."
            fi ;;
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
required=48128
case "$(awk '$2=="/overlay" {print $3}' /proc/mounts)" in
    ubifs|jffs2) required=30720 ;;
esac
echo "Свободно в разделе установки: $(free_kb /etc) КиБ (требуется $required КиБ)."
[ "$(free_kb /etc)" -ge "$required" ] || die "Недостаточно места в разделе установки."
[ "$(free_kb /tmp)" -ge 24576 ] || die "Освободите 24 МиБ в /tmp."
tmp=$(mktemp -d /tmp/skyline.XXXXXX)
trap 'rm -rf "$tmp"' EXIT
trap 'exit 1' INT TERM HUP
fetch() {
    wget -O "$tmp/$1" "$2/$1" || die "Ошибка загрузки $1"
    echo "$3  $tmp/$1" | sha256sum -c - || die "Ошибка SHA-256 для $1"
}
fetch "$app" "$release_url" "$app_sha"
need_core=yes
if [ -x /usr/bin/tachyon-core ]; then
    /usr/bin/tachyon-core version || die "Не работает установленное ядро."
    need_core=no
    echo "Сохраняю установленное ядро."
else
    fetch "$core" "$core_url" "$core_sha"
fi
deps=""
for p in ca-bundle curl nftables ip-full kmod-nft-tproxy kmod-tun kmod-inet-diag; do
    installed "$p" || deps="$deps $p"
done
echo "Недостающие зависимости:${deps:- нет}"
[ "$mode" = -y ] || { echo "Проверка загрузки завершена. Изменений нет."; exit 0; }
if [ "$old" = "$package_version" ] && echo "$bin_sha  /usr/bin/tachyon" | sha256sum -c - && [ "$need_core" = no ] && [ -z "$deps" ] && /etc/init.d/tachyon running; then
    echo "Skyline $version уже запущен."
    exit 0
fi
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
    "$manager" update
    if [ "$manager" = apk ]; then apk add $deps; else opkg install $deps; fi
fi
set -- "$tmp/$app"
if [ "$need_core" = yes ]; then set -- "$tmp/$core" "$@"; fi
[ "$(free_kb /etc)" -ge "$required" ] || die "Недостаточно места после установки зависимостей."
umask 022
if [ "$manager" = apk ]; then
    apk add --allow-untrusted --no-network --repositories-file /dev/null --force-reinstall "$@" || die "Ошибка apk. Копия настроек в $backup."
else
    opkg install --force-reinstall "$@" || die "Ошибка opkg. Копия настроек в $backup."
fi
echo "$bin_sha  /usr/bin/tachyon" | sha256sum -c - || die "Бинарный файл отличается от $version."
/usr/bin/tachyon --version
/usr/bin/tachyon-core version
/etc/init.d/tachyon enable
/etc/init.d/tachyon running >/dev/null 2>&1 || /etc/init.d/tachyon start
sleep 3
/etc/init.d/tachyon running || die "Служба не запустилась. Проверьте logread -e tachyon."
echo "Skyline установлен. Откройте веб-панель Skyline на порту 1680 → Маршруты → Мастер настройки."
