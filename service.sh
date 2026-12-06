#!/system/bin/sh
# 杰西卡的私人订制 v4.0 · 自研调度引擎启动入口（带看门狗）
MODDIR=${0%/*}
(
    until [ "$(getprop sys.boot_completed)" = "1" ]; do sleep 5; done
    sleep 8
    # 看门狗：前台跑引擎，意外退出（如被 OOM 杀掉）5 秒内自动拉起
    # 引擎自带单实例锁，重复拉起会被锁挡住，不会多开
    while true; do
        sh "$MODDIR/script/jessica_sched.sh" < /dev/null > /dev/null 2>&1
        sleep 5
    done
) &

# 内存拓展由 scene_swap_controller 等外部方案管理，本模块不再插手

# 线程优化（AppOpt 整合版）：按 applist.conf 给应用线程绑核 + core_ctl 修复
(
    until [ "$(getprop sys.boot_completed)" = "1" ]; do sleep 5; done
    sleep 10
    # 压制系统温控调度干预：mi_thermald/thermal-hal 停止，CPU/GPU 频率归引擎，仅留硬件级保护
    while true; do
        [ "$(getprop init.svc.mi_thermald)" = "running" ] && stop mi_thermald
        [ "$(getprop init.svc.android.thermal-hal)" = "running" ] && stop android.thermal-hal
        sleep 30
    done &
    cd "$MODDIR"
    chmod 755 ./AppOpt 2>/dev/null
    # AppOpt 偶发自退（exit 0），看门狗式拉起保持续运行
    while true; do
        ./AppOpt -s 2 > /dev/null 2>&1
        sleep 3
    done &
    for MAX_CPUS in /sys/devices/system/cpu/cpu*/core_ctl/max_cpus; do
        if [ -e "$MAX_CPUS" ] && [ "$(cat $MAX_CPUS)" != "$(cat ${MAX_CPUS%/*}/min_cpus)" ]; then
            chmod a+w "${MAX_CPUS%/*}/min_cpus"
            echo "$(cat $MAX_CPUS)" > "${MAX_CPUS%/*}/min_cpus"
            chmod a-w "${MAX_CPUS%/*}/min_cpus"
        fi
    done
) &

# 显示守卫（v4.8，2026-12-02）：HyperOS 重启后会把分辨率压回 1080p 并乱设密度，
# 导致全机图标/字体变大。守卫每 15 秒检查一次，发现非 2K 覆盖立即撤销。
# 关闭方法：touch /data/adb/modules/jessica_perf/display_guard.off
(
    until [ "$(getprop sys.boot_completed)" = "1" ]; do sleep 5; done
    sleep 15
    while true; do
        if [ ! -f "$MODDIR/display_guard.off" ]; then
            CUR="$(wm size 2>/dev/null | grep 'Override size' | grep -o '[0-9x]*$')"
            if [ -n "$CUR" ] && [ "$CUR" != "1440x3200" ]; then
                wm size reset 2>/dev/null
                echo "$(date '+%m-%d %H:%M:%S') 撤销分辨率覆盖 $CUR" >> "$MODDIR/display_guard.log"
            fi
            DOV="$(wm density 2>/dev/null | grep 'Override density' | grep -o '[0-9]*$')"
            if [ -n "$DOV" ] && [ "$DOV" != "560" ]; then
                wm density reset 2>/dev/null
                echo "$(date '+%m-%d %H:%M:%S') 撤销密度覆盖 $DOV" >> "$MODDIR/display_guard.log"
            fi
        fi
        sleep 15
    done
) &
