#!/system/bin/sh
# 杰西卡温控卸载: 拆除全部监禁 bind mount 并还原原始节点值
backup_dir=/cache/jessica_thermal_backup
[ -d "$backup_dir" ] || exit 0
cd "$backup_dir" || exit 1
find . -type f | while read -r b; do
    rel=${b#./}
    node="/$rel"
    umount "$node" 2>/dev/null
    if [ -e "$node" ]; then
        cat "$b" > "$node" 2>/dev/null
    fi
done
rm -rf "$backup_dir"
echo "杰西卡温控已卸载,全部节点已还原"
