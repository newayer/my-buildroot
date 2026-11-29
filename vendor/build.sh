#!/bin/bash

if [ "${BASH_SOURCE[0]}" != "$0" ]; then
    SOURCE_ACTION="yes"
fi

while getopts ':i' OPT; do
    case $OPT in
        i)
        INIT_DL="yes";;
        ?)
            echo "\nUsage: `basename $0` [-i] [xxxx_defconfig] [override_defconfig]"
        exit -1
        ;;
    esac
done

shift $(($OPTIND - 1))

config=$1
if [ -z $config ]; then
    config=tl_emmc_iop_defconfig
else
    config=$(basename $1)
fi

override_config=$2
if [ -n "$override_config" ]; then
    override_config=$(basename $override_config)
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

echo "make O=${output_dir} $build_config"

make O=${output_dir} $build_config

if [ "${SOURCE_ACTION}" != "yes" ]; then
    START_TIME=`date`
    make O=${output_dir}
    echo "build start time:${START_TIME}"
    echo " build  end time:`date`"
fi
