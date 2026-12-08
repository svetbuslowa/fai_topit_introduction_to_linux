#!/bin/bash

REPORT_FILE="${1:-PASSPORT/inventory.txt}"
LOG_FILE="${2:-PASSPORT/script.log}"
TMP_DIR="/tmp/lab4_passport_$$"

# === ФУНКЦИИ ИЗ ПР №3 ===

usage() { echo "Использование: $0 [отчет] [лог]"; exit 0; }

die() { echo "ОШИБКА: $1" >&2; exit 1; }

check_privileges() {
    if [ "$EUID" -ne 0 ] && ! groups | grep -q '\bsudo\b'; then
        die "Недостаточно прав. Запустите: sudo $0"
    fi
}

check_tool() {
    command -v "$1" &>/dev/null || echo "ВНИМАНИЕ: утилита '$1' не найдена" >&2
}

write_section() {
    echo -e "\n=== $1 ===" >> "$REPORT_FILE"
}

log_run() {
    mkdir -p "$(dirname "$LOG_FILE")"
    # ИЗМЕНЕНО: v4 на v5
    echo "$(date '+%Y-%m-%d %H:%M:%S') - Запуск скрипта инвентаризации (формат v5)" >> "$LOG_FILE"
}

cleanup() {
    rm -rf "$TMP_DIR" 2>/dev/null
    rm -f /tmp/lab4_passport_*.tmp 2>/dev/null
}
trap cleanup EXIT INT TERM

# === НОВАЯ ФУНКЦИЯ ДЛЯ V5: ПРОВЕРКА DOCKER ===
collect_docker_info() {
    write_section "Docker Inventory (v5)"
    
    if ! command -v docker >/dev/null 2>&1; then
        echo "Docker не установлен" >> "$REPORT_FILE"
        return 0
    fi
    
    local docker_status
    docker_status=$(systemctl is-active docker 2>/dev/null)
    echo "Статус службы docker: $docker_status" >> "$REPORT_FILE"
    
    if [ "$docker_status" = "active" ]; then
        echo "--- Версии ---" >> "$REPORT_FILE"
        sudo docker version --format 'Client: {{.Client.Version}} | Server: {{.Server.Version}}' >> "$REPORT_FILE" 2>/dev/null || echo "Не удалось получить версии" >> "$REPORT_FILE"
        
        echo "--- Образы ---" >> "$REPORT_FILE"
        sudo docker images --format '{{.Repository}}\t{{.Tag}}\t{{.ID}}\t{{.Size}}' | column -t -s $'\t' >> "$REPORT_FILE" 2>/dev/null || echo "Нет образов или ошибка" >> "$REPORT_FILE"
        
        echo "--- Запущенные контейнеры ---" >> "$REPORT_FILE"
        local running
        running=$(sudo docker ps --format '{{.ID}}\t{{.Names}}\t{{.Image}}\t{{.Status}}' 2>/dev/null)
        if [ -z "$running" ]; then
            echo "Запущенных контейнеров нет" >> "$REPORT_FILE"
        else
            echo "$running" | column -t -s $'\t' >> "$REPORT_FILE"
        fi
    else
        echo "Служба не активна, информация о контейнерах и образах недоступна." >> "$REPORT_FILE"
    fi
}

# === ПРОВЕРКИ ===

[ "$1" = "-h" ] && usage

check_privileges
check_tool lsblk
check_tool blockdev
check_tool blkid
check_tool findmnt
check_tool pvs
check_tool vgs
check_tool lvs
log_run

# === ПОДГОТОВКА ===

mkdir -p "$(dirname "$REPORT_FILE")"
mkdir -p "$TMP_DIR"

# ИЗМЕНЕНО: v4 на v5
echo "=== Аудит безопасности (v5) ===" > "$REPORT_FILE"
echo "Дата: $(date)" >> "$REPORT_FILE"
echo "Запущен от: $(whoami)" >> "$REPORT_FILE"

# === СБОР СЫРЫХ ДАННЫХ ===

# Диски (исключаем loop и cdrom)
LC_ALL=C lsblk -dn -o NAME,SIZE,MODEL -e7,11 > "$TMP_DIR/disks_raw.txt"

# Для каждого диска получаем размер сектора и количество секторов
> "$TMP_DIR/disks_full.txt"
while read -r name size model; do
    [ -z "$name" ] && continue
    ss=$(LC_ALL=C blockdev --getss "/dev/$name" 2>/dev/null || echo "—")
    sz=$(LC_ALL=C blockdev --getsz "/dev/$name" 2>/dev/null || echo "—")
    [ -z "$model" ] && model="—"
    echo "$name	$size	$ss	$sz	$model" >> "$TMP_DIR/disks_full.txt"
done < "$TMP_DIR/disks_raw.txt"

# Разделы (используем -P для парсинга, только TYPE="part")
LC_ALL=C lsblk -n -P -o NAME,PKNAME,SIZE,PTTYPE,PARTUUID,TYPE -e7,11 > "$TMP_DIR/partitions_raw.txt"

# Файловые системы (все устройства с FSTYPE, используем -P)
LC_ALL=C lsblk -n -P -o NAME,FSTYPE,UUID,LABEL,SIZE,TYPE -e7,11 > "$TMP_DIR/fs_lsblk.txt"

# Использование дискового пространства (df)
LC_ALL=C df -hT -x tmpfs -x devtmpfs -x squashfs -x sysfs -x proc 2>/dev/null > "$TMP_DIR/fs_df.txt"

# Точки монтирования (только дисковые ФС)
LC_ALL=C findmnt -rn -o SOURCE,TARGET,FSTYPE,OPTIONS -t ext4,xfs,btrfs,vfat,ntfs,swap > "$TMP_DIR/mounts_raw.txt"
cp /etc/fstab "$TMP_DIR/fstab_raw.txt" 2>/dev/null || > "$TMP_DIR/fstab_raw.txt"

# LVM
LVM_AVAILABLE=false
if command -v pvs &>/dev/null && command -v vgs &>/dev/null && command -v lvs &>/dev/null; then
    LC_ALL=C pvs --noheadings --separator '|' -o pv_name,vg_name,pv_size,pv_free 2>/dev/null > "$TMP_DIR/lvm_pv.txt"
    LC_ALL=C vgs --noheadings --separator '|' -o vg_name,pv_count,lv_count,vg_size,vg_free 2>/dev/null > "$TMP_DIR/lvm_vg.txt"
    LC_ALL=C lvs --noheadings --separator '|' -o lv_name,vg_name,lv_size,lv_attr 2>/dev/null > "$TMP_DIR/lvm_lv.txt"
    LC_ALL=C lvs -a --noheadings --separator '|' -o lv_name,vg_name,lv_attr,devices 2>/dev/null > "$TMP_DIR/lvm_lv_dev.txt"
    if [ -s "$TMP_DIR/lvm_pv.txt" ] || [ -s "$TMP_DIR/lvm_vg.txt" ] || [ -s "$TMP_DIR/lvm_lv.txt" ]; then
        LVM_AVAILABLE=true
    fi
fi

# === РАЗДЕЛ: ПОЛЬЗОВАТЕЛИ (из v3) ===

write_section "Пользователи (root и UID>=1000)"
getent passwd | awk -F: '$3==0 || $3>=1000 {print $1}' | while read -r u; do
    echo "- $u" >> "$REPORT_FILE"
    id "$u" 2>/dev/null | sed 's/^/  /' >> "$REPORT_FILE"
    LC_ALL=C chage -l "$u" 2>/dev/null | grep -i "password change" | sed 's/^/  /' >> "$REPORT_FILE"
    if command -v lastlog2 &>/dev/null; then
        lastlog2 -u "$u" 2>/dev/null | tail -n +2 | sed 's/^/  Последний вход: /' >> "$REPORT_FILE"
    else
        echo "  Последний вход: lastlog2 не установлен" >> "$REPORT_FILE"
    fi
done

# === РАЗДЕЛ: ПАРАМЕТРЫ SSHD (из v3) ===

write_section "Параметры sshd (эффективные)"
sshd -T 2>/dev/null | grep -E '^(permitrootlogin|port|logingracetime|maxauthtries|passwordauthentication|pubkeyauthentication) ' >> "$REPORT_FILE"

# === РАЗДЕЛ: ТОП-5 ПРОЦЕССОВ (из v3) ===

write_section "Топ-5 процессов по памяти"
ps -eo pid,ppid,user,%mem,cmd --sort=-%mem | head -n 6 >> "$REPORT_FILE"

# === РАЗДЕЛ: ПОДОЗРИТЕЛЬНЫЕ УЧЁТНЫЕ ЗАПИСИ (из v3) ===

write_section "Подозрительные учётные записи"
echo "UID 0 кроме root:" >> "$REPORT_FILE"
awk -F: '$3==0 && $1!="root" {print "  " $1}' /etc/passwd >> "$REPORT_FILE"
echo "Пустой пароль:" >> "$REPORT_FILE"
awk -F: '$2=="" {print "  " $1}' /etc/shadow 2>/dev/null >> "$REPORT_FILE" || echo "  (нет доступа к shadow)" >> "$REPORT_FILE"

# === РАЗДЕЛ: ФАЙЛЫ С SUID (из v3) ===

write_section "Файлы с SUID"
find /usr/bin /usr/sbin -perm -4000 2>/dev/null | head -n 15 >> "$REPORT_FILE"

# === РАЗДЕЛ: ДИСКИ (новый v4) ===

write_section "Диски"
printf "%-10s %-10s %-12s %-12s %s\n" "ИМЯ" "ОБЪЁМ" "СЕКТОР(Б)" "КОЛ-ВО СЕКТОРОВ" "МОДЕЛЬ" >> "$REPORT_FILE"
while IFS=$'\t' read -r name size ss sz model; do
    [ -z "$name" ] && continue
    printf "%-10s %-10s %-12s %-12s %s\n" "$name" "$size" "$ss" "$sz" "$model" >> "$REPORT_FILE"
done < "$TMP_DIR/disks_full.txt"

# === РАЗДЕЛ: РАЗДЕЛЫ (новый v4) ===

write_section "Разделы"
printf "%-10s %-10s %-10s %-12s %s\n" "ИМЯ" "ДИСК" "РАЗМЕР" "ТИП ТАБЛИЦЫ" "PARTUUID" >> "$REPORT_FILE"
while IFS= read -r line; do
    if [[ $line =~ NAME=\"([^\"]+)\".*PKNAME=\"([^\"]*)\".*SIZE=\"([^\"]+)\".*PTTYPE=\"([^\"]*)\".*PARTUUID=\"([^\"]*)\".*TYPE=\"([^\"]+)\" ]]; then
        name="${BASH_REMATCH[1]}"
        pkname="${BASH_REMATCH[2]:-—}"
        size="${BASH_REMATCH[3]}"
        pttype="${BASH_REMATCH[4]:-—}"
        partuuid="${BASH_REMATCH[5]:-—}"
        type="${BASH_REMATCH[6]}"
        
        if [ "$type" = "part" ]; then
            printf "%-10s %-10s %-10s %-12s %s\n" "$name" "$pkname" "$size" "$pttype" "$partuuid" >> "$REPORT_FILE"
        fi
    fi
done < "$TMP_DIR/partitions_raw.txt"

# === РАЗДЕЛ: ФАЙЛОВЫЕ СИСТЕМЫ (новый v4) ===

write_section "Файловые системы"
printf "%-25s %-12s %-38s %-12s %-10s %-10s %s\n" "УСТРОЙСТВО" "ТИП" "UUID" "МЕТКА" "РАЗМЕР" "ЗАНЯТО" "ИСПОЛЬЗ." >> "$REPORT_FILE"

# Ассоциативный массив для дедупликации
declare -A seen_devices

while IFS= read -r line; do
    if [[ $line =~ NAME=\"([^\"]+)\".*FSTYPE=\"([^\"]*)\".*UUID=\"([^\"]*)\".*LABEL=\"([^\"]*)\".*SIZE=\"([^\"]+)\".*TYPE=\"([^\"]+)\" ]]; then
        name="${BASH_REMATCH[1]}"
        fstype="${BASH_REMATCH[2]}"
        uuid="${BASH_REMATCH[3]:-—}"
        label="${BASH_REMATCH[4]:-—}"
        size="${BASH_REMATCH[5]}"
        type="${BASH_REMATCH[6]}"
        
        # Пропускаем, если нет ФС или это внутренний том LVM
        [ -z "$fstype" ] && continue
        [[ "$name" == *"_rimage_"* || "$name" == *"_rmeta_"* || "$name" == *"-cow"* || "$name" == *"-real"* ]] && continue
        
        # Дедупликация: пропускаем, если уже выводили это устройство
        if [ "${seen_devices[$name]+x}" ]; then
            continue
        fi
        seen_devices[$name]=1
        
        # Определяем путь устройства для df
        if [ "$type" = "lvm" ]; then
            dev_path="/dev/mapper/$name"
        else
            dev_path="/dev/$name"
        fi
        
        # Ищем использование в df
        used="—"
        usepct="—"
        while read -r df_fs df_type df_size df_used df_avail df_usepct df_mount; do
            if [ "$df_fs" = "$dev_path" ]; then
                used="$df_used"
                usepct="$df_usepct"
                break
            fi
        done < <(tail -n +2 "$TMP_DIR/fs_df.txt")
        
        printf "%-25s %-12s %-38s %-12s %-10s %-10s %s\n" "$dev_path" "$fstype" "$uuid" "$label" "$size" "$used" "$usepct" >> "$REPORT_FILE"
    fi
done < "$TMP_DIR/fs_lsblk.txt"

# === РАЗДЕЛ: ТОЧКИ МОНТИРОВАНИЯ (новый v4) ===

write_section "Точки монтирования"
printf "%-25s %-20s %-10s %s\n" "ИСТОЧНИК" "ТОЧКА МОНТИРОВАНИЯ" "ТИП" "ОПЦИИ" >> "$REPORT_FILE"
while read -r source target fstype options; do
    [ -z "$source" ] && continue
    printf "%-25s %-20s %-10s %s\n" "$source" "$target" "$fstype" "$options" >> "$REPORT_FILE"
done < "$TMP_DIR/mounts_raw.txt"

# Сверка с /etc/fstab
echo "" >> "$REPORT_FILE"
echo "Записи /etc/fstab без смонтированной ФС:" >> "$REPORT_FILE"
found_unmounted=false
while read -r fstab_line; do
    [[ "$fstab_line" =~ ^#.*$ ]] && continue
    [[ -z "$fstab_line" ]] && continue
    
    fstab_target=$(echo "$fstab_line" | awk '{print $2}')
    fstab_type=$(echo "$fstab_line" | awk '{print $3}')
    
    [[ "$fstab_type" == "swap" ]] && continue
    [[ "$fstab_line" =~ \bnoauto\b ]] && continue
    
    if ! grep -q " $fstab_target " "$TMP_DIR/mounts_raw.txt" 2>/dev/null; then
        echo "  $fstab_line" >> "$REPORT_FILE"
        found_unmounted=true
    fi
done < "$TMP_DIR/fstab_raw.txt"

if [ "$found_unmounted" = false ]; then
    echo "  (все записи fstab смонтированы)" >> "$REPORT_FILE"
fi

# === РАЗДЕЛ: LVM (новый v4) ===

write_section "LVM"
if [ "$LVM_AVAILABLE" = true ]; then
    echo "Физические тома (PV):" >> "$REPORT_FILE"
    echo "PV_NAME|VG_NAME|PV_SIZE|PV_FREE" >> "$REPORT_FILE"
    cat "$TMP_DIR/lvm_pv.txt" >> "$REPORT_FILE"
    
    echo "" >> "$REPORT_FILE"
    echo "Группы томов (VG):" >> "$REPORT_FILE"
    echo "VG_NAME|PV_COUNT|LV_COUNT|VG_SIZE|VG_FREE" >> "$REPORT_FILE"
    cat "$TMP_DIR/lvm_vg.txt" >> "$REPORT_FILE"
    
    echo "" >> "$REPORT_FILE"
    echo "Логические тома (LV):" >> "$REPORT_FILE"
    echo "LV_NAME|VG_NAME|LV_SIZE|LV_ATTR" >> "$REPORT_FILE"
    cat "$TMP_DIR/lvm_lv.txt" >> "$REPORT_FILE"
    
    echo "" >> "$REPORT_FILE"
    echo "Логические тома с устройствами:" >> "$REPORT_FILE"
    echo "LV_NAME|VG_NAME|LV_ATTR|DEVICES" >> "$REPORT_FILE"
    cat "$TMP_DIR/lvm_lv_dev.txt" >> "$REPORT_FILE"
else
    echo "LVM не используется" >> "$REPORT_FILE"
fi

# === ВЫЗОВ НОВОЙ ФУНКЦИИ V5 ===
collect_docker_info

echo "Готово: $REPORT_FILE"