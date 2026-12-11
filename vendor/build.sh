#!/bin/bash

if [ "${BASH_SOURCE[0]}" != "$0" ]; then
    SOURCE_ACTION="yes"
fi

# ============================================================
# 增量 1：defconfig 补全
#   source ./build.sh   （不带参数）即启用，不会执行任何编译
# ============================================================
if [ "${SOURCE_ACTION}" == "yes" ] && [ $# -eq 0 ]; then
    _build_sh_configs() {
        local d
        d=$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")
        ( cd "$d/configs" 2>/dev/null && ls -1 *_defconfig 2>/dev/null )
    }
    _build_sh_complete() {
        local cur
        cur=${COMP_WORDS[COMP_CWORD]}
        case "${COMP_WORDS[COMP_CWORD-1]}" in
        -c)
            COMPREPLY=( $(compgen -W "$(_build_sh_configs)" -- "$cur") ); return 0 ;;
        esac
        COMPREPLY=( $(compgen -W "-i -l --local -c $(_build_sh_configs)" -- "$cur") )
    }
    complete -F _build_sh_complete build.sh
    complete -F _build_sh_complete ./build.sh
    complete -F _build_sh_complete vendor/build.sh
    complete -F _build_sh_complete ./vendor/build.sh
    echo "build.sh 补全已启用" >&2
    return 0 2>/dev/null || exit 0
fi

# ============================================================
# 增量 2：docker 包装
#   默认在容器 buildroot-2023.02-compile 里编译；
#   加 -l / --local 则在本机编译。
# ============================================================
_USE_DOCKER=yes
for _arg in "$@"; do
    case "$_arg" in
        -l|--local) _USE_DOCKER=no ;;
    esac
done
_IN_DOCKER="${BUILD_SH_IN_DOCKER:-no}"
if [ "$_USE_DOCKER" == "yes" ] && [ "$_IN_DOCKER" != "yes" ]; then
    _script=$(readlink -f "$0")
    _args=""
    for _arg in "$@"; do
        case "$_arg" in
            -l|--local) ;;
            *) _args="$_args $(printf '%q' "$_arg")" ;;
        esac
    done
    _tty=""
    [ -t 0 ] && _tty="-t"
    _container=buildroot-2023.02-compile
    if ! docker inspect -f '{{.State.Running}}' $_container >/dev/null 2>&1; then
        echo "容器 $_container 未运行，尝试启动 ..."
        docker compose -f "$(dirname "$_script")/tools/docker-compile/docker-compose.yml" up -d
    fi
    echo "[docker] 在容器 $_container 中编译"
    # shellcheck disable=SC2086
    exec docker exec -i $_tty -e BUILD_SH_IN_DOCKER=yes $_container \
        bash -lc "cd $(printf '%q' "$PWD") && $(printf '%q' "$_script")$_args"
fi

while getopts ':il:c:' OPT; do
    case $OPT in
        i)
        INIT_DL="yes";;
        l)
        ;;
        c)
        PKG_CONFIG=$(basename "$OPTARG");;
        ?)
            echo "\nUsage: `basename $0` [-i] [-l] [-c defconfig] [xxxx_defconfig] [override_defconfig|make_target]"
        exit -1
        ;;
    esac
done

shift $(($OPTIND - 1))

_DEFAULT_CONFIG=rk3506_tronlong-tiantong_defconfig

config=$1
if [ -z $config ]; then
    config=rk3506_tronlong-tiantong_defconfig
else
    config=$(basename $1)
fi

override_config=$2
if [ -n "$override_config" ]; then
    override_config=$(basename $override_config)
fi

# ============================================================
# 增量 3：单包编译，三种写法
#   ./build.sh <pkg>                     用默认配置(rk3506_tronlong-tiantong_defconfig)的目录
#   ./build.sh <defconfig> <pkg>         用该 defconfig 对应的目录
#   ./build.sh -c <defconfig> <pkg>      同上，显式写法
# 例:
#   ./build.sh uboot-rebuild
#   ./build.sh my_mfgtool_initramfs_emmc_defconfig uboot-rebuild
#   ./build.sh -c my_mfgtool_initramfs_emmc_defconfig linux-rebuild
# ============================================================
_pkg=""
_pkg_cfg=""
if [ -n "${PKG_CONFIG}" ]; then
    _pkg_cfg=${PKG_CONFIG}
    _pkg=${1:-}
elif [ "${config%_defconfig}" == "$config" ]; then
    _pkg_cfg=${_DEFAULT_CONFIG}
    _pkg=${config}
elif [ -n "$override_config" ] && [ "${override_config%_defconfig}" == "$override_config" ]; then
    _pkg_cfg=${config}
    _pkg=${override_config}
fi

if [ -n "$_pkg" ]; then
    output_dir=../${_pkg_cfg/%_defconfig/-output}
    echo "make O=${output_dir} ${_pkg}"
    make O=${output_dir} ${_pkg}
    exit $?
fi

output_dir=../${config/%_defconfig/-output}

if [ "${INIT_DL}" == "yes" ]; then
    echo "init download dir for $config"
    make BR2_EXTERNAL=vendor O=${output_dir} ${config}
    make O=${output_dir} source
    if [ "${SOURCE_ACTION}" == "yes" ]; then
        return 0 2>/dev/null || exit 0
    fi
    exit 0
fi

export PATH=$(echo "$PATH" | sed 's/\/mnt\/[^:]*://g')
export BR2_EXTERNAL=vendor

build_config=${override_config:-$config}

# 应用某个 defconfig 之前，比较该 defconfig 与当前 output 里配置的 U-Boot 板型。
# 两者都是 buildroot 的配置项（BR2_TARGET_UBOOT_BOARDNAME），键相同可直接对比。
# 板型变了就必须 uboot-dirclean —— 否则 buildroot 的 make 不会重跑
# <boardname>_defconfig，U-Boot 仍沿用旧板型的 .config。
# 用法：uboot_check_clean <defconfig 文件名>
uboot_check_clean() {
    local cfgfile="vendor/configs/${1}"
    [ -f "${cfgfile}" ] || return 0

    local want have
    want=$(grep -m1 '^BR2_TARGET_UBOOT_BOARDNAME=' "${cfgfile}" | cut -d'"' -f2)
    have=$(grep -m1 '^BR2_TARGET_UBOOT_BOARDNAME=' "${output_dir}/.config" 2>/dev/null | cut -d'"' -f2)

    if [ "${want}" != "${have}" ]; then
        echo "U-Boot 板型: ${have:-<无>} -> ${want}，dirclean"
        make O=${output_dir} uboot-dirclean
    fi
}

uboot_check_clean "${build_config}"

echo "make O=${output_dir} $build_config"

make O=${output_dir} $build_config

if [ "${SOURCE_ACTION}" != "yes" ]; then
    START_TIME=`date`

    if [ -n "$override_config" ]; then
        echo "full build for ${build_config}"
        make O=${output_dir}

        # 切回第一个 config：先比较板型，必要时清 U-Boot
        uboot_check_clean "${config}"
        make O=${output_dir} ${config}
        echo "full build for ${config}"
        make O=${output_dir}
    else
        make O=${output_dir}
    fi

    echo "build start time:${START_TIME}"
    echo " build  end time:`date`"
fi
