#!/system/bin/sh
# 杰西卡温控 v1.0 · 频率写入接口监禁
# 原理: 参考上游 Uperf MIGT 方案——bind mount 锁定温控写入通道,
#       mi_thermald/温控HAL 照常运行(温度上报/充电保护正常),但它们的频率写入全部落在假节点上,内核收不到。
# 卸载: 执行 uninstall.sh 还原全部节点并删除备份。
MODDIR=${0%/*}
backup_dir=/cache/jessica_thermal_backup
mkdir -p "$backup_dir"

lock_node() { # $1=节点路径 $2=锁定值(空=仅锁定为当前值)
    [ -e "$1" ] || return 0
    umount "$1" 2>/dev/null
    b="$backup_dir$1"
    mkdir -p "${b%/*}"
    [ -f "$b" ] || cat "$1" > "$b" 2>/dev/null
    if [ -n "$2" ]; then
        echo "$2" > "$1" 2>/dev/null
        echo "$2" > "$b" 2>/dev/null
    fi
    mount -o bind "$b" "$1" 2>/dev/null
}

apply_locks() {
    # 1. GPU TPL: 锁 0 —— 斩断一切 GPU 钳制写入(不论写入者是谁)
    lock_node /sys/class/kgsl/kgsl-3d0/thermal_pwrlevel "0"
    # 2. mi_thermald CPU 限频通道: 锁空
    lock_node /sys/class/thermal/thermal_message/cpu_limits ""
    # 3. MIUI migt 频率写入通道(Uperf 同款清单,按本机实际存在的节点)
    migt=/sys/module/migt/parameters
    lock_node $migt/migt_freq "0:0 1:0 2:0 3:0 4:0 5:0 6:0 7:0"
    lock_node $migt/glk_freq_limit_start "0"
    lock_node $migt/glk_freq_limit_walt "0"
    lock_node $migt/glk_maxfreq "0,0,0"
    lock_node $migt/glk_minfreq "0,0,0"
    lock_node $migt/migt_ceiling_freq "0:0 1:0 2:0 3:0 4:0 5:0 6:0 7:0"
    lock_node $migt/glk_disable "1"
    lock_node $migt/mi_high_freq "0,0,0"
    lock_node $migt/mi_low_freq "0,0,0"
    lock_node $migt/force_stask_to_big "0"
    lock_node $migt/glk_fbreak_enable "0"
    lock_node $migt/force_reset_runtime "0"
    glk=/proc/sys/glk
    lock_node $glk/glk_disable "1"
    lock_node $glk/freq_break_enable "0"
    lock_node $glk/game_minfreq_limit "0,0,0"
    lock_node $glk/game_maxfreq_limit "0,0,0"
    lock_node $glk/glk_freq_limit_walt "0"
    pmigt=/proc/sys/migt
    lock_node $pmigt/force_stask_tob "0"
    lock_node $pmigt/enable_pkg_monitor "0"
}

apply_locks
# 自愈: 每 60 秒检查锁是否在位,掉了自动重挂(bind mount 重启后会失效)
while true; do
    sleep 60
    apply_locks
done
