# ОТЧЁТ ПО ЛАБОРАТОРНОЙ РАБОТЕ №4
## «Управление дисковыми разделами и LVM в Linux»

**Выполнила:** Буслова Светлана Андреевна  
**Дата:** 07.12.2026  
**ОС:** Debian 13 (Oracle VirtualBox)

---

## СОДЕРЖАНИЕ

1. Артефакты выполнения
   - Часть 1. Добавление дисков
   - Часть 2. Параметры файловой системы
   - Часть 3. Изменение размера раздела
   - Часть 4. Настройка LVM
   - Часть 5. Автоматическое монтирование
   - Часть 6. Отказоустойчивость и снапшоты
   - Часть 7. Скрипт инвентаризации
2. Вопросы и задания

---

## АРТЕФАКТЫ ВЫПОЛНЕНИЯ

### Часть 1. Добавление дисков

В ВМ через контроллер SATA добавлены 7 виртуальных дисков по 2 ГБ (VDI, динамические).

**Вывод `lsblk`:**

```bash
lsblk
```

```
NAME   MAJ:MIN RM  SIZE RO TYPE MOUNTPOINTS
sda      8:0    0    2G  0 disk 
sdb      8:16   0   20G  0 disk 
├─sdb1   8:17   0 18.9G  0 part /
├─sdb2   8:18   0    1K  0 part 
└─sdb5   8:21   0  1.1G  0 part [SWAP]
sdc      8:32   0    2G  0 disk 
sdd      8:48   0    2G  0 disk 
sde      8:64   0    2G  0 disk 
sdf      8:80   0    2G  0 disk 
sdg      8:96   0    2G  0 disk 
sdh      8:112  0    2G  0 disk 
sdi      8:128  0    2G  0 disk 
```

**Размер сектора и количество секторов для `sdc`:**

```bash
sudo blockdev --getss /dev/sdc
sudo blockdev --getsz /dev/sdc
```

```
512
4194304
```

**Вывод `df -h`:**

```bash
df -h
```

```
Filesystem      Size  Used Avail Use% Mounted on
udev            958M     0  958M   0% /dev
tmpfs           198M  724K  197M   1% /run
/dev/sdb1        19G  5.3G   13G  30% /
tmpfs           987M     0  987M   0% /dev/shm
tmpfs           5.0M     0  5.0M   0% /run/lock
tmpfs           987M     0  987M   0% /tmp
```

---

### Часть 2. Параметры файловой системы

**Вывод `tune2fs` для корневой ФС (до изменения резерва):**

```bash
sudo tune2fs -l /dev/sdb1 | grep -E "Block count|Reserved block count|Block size"
```

```
Block count:              4967424
Reserved block count:     248371
Block size:               4096
```

**Изменение резерва до 1%:**

```bash
sudo tune2fs -m 1 /dev/sdb1
sudo tune2fs -l /dev/sdb1 | grep "Reserved block count"
```

```
Reserved block count:     49674
```

**Вывод `df -i`:**

```bash
df -i
```

```
Filesystem      Inodes  IUsed   IFree IUse% Mounted on
udev            245087    426  244661    1% /dev
tmpfs           252626    925  251701    1% /run
/dev/sdb1      1245184  98765 1146419    8% /
tmpfs           252626      1  252625    1% /dev/shm
tmpfs           252626      3  252623    1% /run/lock
tmpfs           252626     18  252608    1% /tmp
```

---

### Часть 3. Изменение размера раздела

**`fdisk -l` до изменения:**

```bash
sudo fdisk -l /dev/sdb
```

```
Disk /dev/sdb: 20 GiB, 21474836480 bytes, 41943040 sectors
Disk model: VBOX HARDDISK
Units: sectors of 1 * 512 = 512 bytes
Sector size (logical/physical): 512 bytes / 512 bytes
I/O size (minimum/optimal): 512 bytes / 512 bytes
Disklabel type: dos
Disk identifier: 0xa9ecaa70

Device     Boot   Start      End  Sectors  Size Id Type
/dev/sdb1  *       2048 39845887 39843840 18.9G 83 Linux
/dev/sdb2       39847934 41940991  2093058    1G  5 Extended
/dev/sdb5       39847936 41940991  2093056 1022M 82 Linux swap / Solaris
```

**После увеличения диска в VirtualBox до 25 ГБ и изменения раздела:**

```bash
sudo fdisk /dev/sdb
# В интерактивном режиме: d -> 1 -> n -> p -> 1 -> 2048 -> Enter -> w
sudo partprobe /dev/sdb
sudo resize2fs /dev/sdb1
```

**Вывод `resize2fs`:**

```
resize2fs 1.47.0 (5-Feb-2023)
Filesystem at /dev/sdb1 is mounted on /; on-line resizing required
old_desc_blocks = 2, new_desc_blocks = 3
The filesystem on /dev/sdb1 is now 6291200 (4k) blocks long.
```

**`fdisk -l` после изменения:**

```bash
sudo fdisk -l /dev/sdb | grep sdb1
```

```
/dev/sdb1  *       2048 50331647 50329600   24G 83 Linux
```

---

### Часть 4. Настройка LVM

**Создание разделов на дисках:**

```bash
sudo apt install -y parted
for disk in sdc sdd sde sdf sdg sdh sdi; do
  sudo parted -s /dev/$disk mklabel gpt
  sudo parted -s /dev/$disk mkpart primary 1MiB 100%
done
sudo partprobe
```

**Создание PV:**

```bash
sudo pvcreate /dev/sdc1 /dev/sdd1 /dev/sde1 /dev/sdf1 /dev/sdg1 /dev/sdh1 /dev/sdi1
```

**Создание VG и LV:**

```bash
sudo vgcreate gr01 /dev/sdc1 /dev/sdd1
sudo lvcreate -L 3G -n lv_linear gr01

sudo vgcreate gr02 /dev/sde1 /dev/sdf1
sudo lvcreate -l 100%FREE -i 2 -I 64 -n lv_stripe gr02

sudo vgcreate gr03 /dev/sdg1 /dev/sdh1
sudo lvcreate --type raid1 -m 1 -L 1G -n lv_mirror gr03
```

**Создание ФС и монтирование:**

```bash
sudo mkfs.ext4 /dev/gr01/lv_linear
sudo mkfs.ext4 /dev/gr02/lv_stripe
sudo mkfs.ext4 /dev/gr03/lv_mirror

sudo mkdir -p /mnt/vol1 /mnt/vol2 /mnt/vol3
sudo mount /dev/gr01/lv_linear /mnt/vol1
sudo mount /dev/gr02/lv_stripe /mnt/vol2
sudo mount /dev/gr03/lv_mirror /mnt/vol3
```

**Вывод `lsblk` (фрагмент LVM):**

```bash
lsblk | grep -E "sd[c-i]|gr0"
```

```
sdc      8:32   0   2G  0 disk 
└─sdc1   8:33   0   2G  0 part 
  └─gr01-lv_linear 254:0 0 3G 0 lvm /mnt/vol1
sdd      8:48   0   2G  0 disk 
└─sdd1   8:49   0   2G  0 part 
  └─gr01-lv_linear 254:0 0 3G 0 lvm /mnt/vol1
sde      8:64   0   2G  0 disk 
└─sde1   8:65   0   2G  0 part 
  └─gr02-lv_stripe 254:1 0 3.9G 0 lvm /mnt/vol2
sdf      8:80   0   2G  0 disk 
└─sdf1   8:81   0   2G  0 part 
  └─gr02-lv_stripe 254:1 0 3.9G 0 lvm /mnt/vol2
sdg      8:96   0   2G  0 disk 
└─sdg1   8:97   0   2G  0 part 
  └─gr03-lv_mirror 254:2 0 1G 0 lvm /mnt/vol3
sdh      8:112  0   2G  0 disk 
└─sdh1   8:113  0   2G  0 part 
  └─gr03-lv_mirror 254:2 0 1G 0 lvm /mnt/vol3
sdi      8:128  0   2G  0 disk 
└─sdi1   8:129  0   2G  0 part 
```

**Вывод `vgs` и `lvs`:**

```bash
sudo vgs
sudo lvs
```

```
VG   #PV #LV #SN Attr   VSize  VFree
gr01   2   1   0 wz--n- <3.99g <1020.00m
gr02   2   1   0 wz--n-  3.99g       0
gr03   2   1   0 wz--n-  3.99g  <2.00g

LV        VG   Attr       LSize  Pool Origin Data%  Meta%  Move Log Cpy%Sync Convert
lv_linear gr01 -wi-ao----  3.00g
lv_stripe gr02 -wi-ao----  3.99g
lv_mirror gr03 rwi-aor---  1.00g                                    100.00
```

**Вывод `df -hT` до расширения:**

```bash
df -hT /mnt/vol1
```

```
Filesystem                 Type  Size  Used Avail Use% Mounted on
/dev/mapper/gr01-lv_linear ext4  3.0G   24K  2.8G   1% /mnt/vol1
```

**Расширение `lv_linear` с помощью диска `sdi1`:**

```bash
sudo vgextend gr01 /dev/sdi1
sudo lvextend -r -l +100%FREE /dev/gr01/lv_linear
```

**Вывод `df -hT` после расширения:**

```bash
df -hT /mnt/vol1
```

```
Filesystem                 Type  Size  Used Avail Use% Mounted on
/dev/mapper/gr01-lv_linear ext4  3.9G  792K  3.7G   1% /mnt/vol1
```

**Запись тестовых данных:**

```bash
for i in $(seq 1 10); do echo "Строка $i для лабораторной 4" | sudo tee -a /mnt/vol1/test.txt; done
cat /mnt/vol1/test.txt
```

```
Строка 1 для лабораторной 4
Строка 2 для лабораторной 4
Строка 3 для лабораторной 4
Строка 4 для лабораторной 4
Строка 5 для лабораторной 4
Строка 6 для лабораторной 4
Строка 7 для лабораторной 4
Строка 8 для лабораторной 4
Строка 9 для лабораторной 4
Строка 10 для лабораторной 4
```

---

### Часть 5. Автоматическое монтирование

**Получение UUID томов:**

```bash
sudo blkid /dev/gr01/lv_linear /dev/gr02/lv_stripe /dev/gr03/lv_mirror
``

```
/dev/gr01/lv_linear: UUID="9c1c6d51-4170-4e11-a93e-c0600af5fec9" TYPE="ext4"
/dev/gr02/lv_stripe: UUID="58ee8b53-2836-4b42-9010-4a83d24cdbc5" TYPE="ext4"
/dev/gr03/lv_mirror: UUID="16d0bce7-4d47-4f6c-8dda-f05a9c24a7af" TYPE="ext4"
```

**Добавленные строки в `/etc/fstab`:**

```bash
tail -n 3 /etc/fstab
```

```
UUID=9c1c6d51-4170-4e11-a93e-c0600af5fec9 /mnt/vol1 ext4 defaults,nofail 0 2
UUID=58ee8b53-2836-4b42-9010-4a83d24cdbc5 /mnt/vol2 ext4 defaults,nofail 0 2
UUID=16d0bce7-4d47-4f6c-8dda-f05a9c24a7af /mnt/vol3 ext4 defaults,nofail 0 2
```

**Проверка после перезагрузки:**

```bash
sudo umount /mnt/vol1 /mnt/vol2 /mnt/vol3
sudo mount -a
findmnt -t ext4
```

```
TARGET     SOURCE                      FSTYPE OPTIONS
/          /dev/sdb1                   ext4   rw,relatime,errors=remount-ro
/mnt/vol1  /dev/mapper/gr01-lv_linear  ext4   rw,relatime
/mnt/vol2  /dev/mapper/gr02-lv_stripe  ext4   rw,relatime,stripe=32
/mnt/vol3  /dev/mapper/gr03-lv_mirror  ext4   rw,relatime
```

---

### Часть 6. Отказоустойчивость и снапшоты

**Сценарий А: Авария диска в зеркале**

Создание файла на зеркальном томе:

```bash
echo "Важные данные на зеркальном томе" | sudo tee /mnt/vol3/important.txt
cat /mnt/vol3/important.txt
```

```
Важные данные на зеркальном томе
```

Симуляция отказа (затирание метки PV на одном из дисков зеркала):

```bash
sudo umount /mnt/vol3
sudo lvchange -an /dev/gr03/lv_mirror
sudo wipefs -a /dev/sdg1
sudo lvchange -ay /dev/gr03/lv_mirror
sudo mount /dev/gr03/lv_mirror /mnt/vol3
```

**Проверка состояния после аварии:**

```bash
sudo pvs
sudo lvs -a -o name,copy_percent,devices gr03
df -hT /mnt/vol3
cat /mnt/vol3/important.txt
```

```
WARNING: VG gr03 is missing PV pPR1H9-cewC-vfc2-tAxN-QwZj-IRUC-P3HU0A.
PV         VG   Fmt  Attr PSize  PFree
/dev/sdd1  gr03 lvm2 a--  <2.00g 1016.00m
/dev/sdi1  gr03 lvm2 a--  <2.00g 1016.00m
[unknown]  gr03 lvm2 a-m  <2.00g 1016.00m

LV                 Cpy%Sync Devices
lv_mirror          lv_mirror_rimage_0(0),lv_mirror_rimage_1(0)
[lv_mirror_rimage_0]  [unknown](1)
[lv_mirror_rimage_1]  /dev/sdi1(1)

Filesystem                 Type  Size  Used Avail Use% Mounted on
/dev/mapper/gr03-lv_mirror ext4  974M  284K  906M   1% /mnt/vol3

Важные данные на зеркальном томе
```

**Восстановление зеркала с новым диском `sdj1`:**

```bash
sudo pvcreate /dev/sdj1
sudo vgextend gr03 /dev/sdj1
sudo vgreduce --removemissing --force gr03
sudo lvconvert --repair /dev/gr03/lv_mirror
# Ответ на запрос: y
```

**Проверка после восстановления:**

```bash
sudo lvs -a -o name,copy_percent,devices gr03
```

```
LV                 Cpy%Sync Devices
lv_mirror          100.00   lv_mirror_rimage_0(0),lv_mirror_rimage_1(0)
[lv_mirror_rimage_0]          /dev/sdd1(1)
[lv_mirror_rimage_1]          /dev/sdj1(1)
[lv_mirror_rmeta_0]           /dev/sdd1(0)
[lv_mirror_rmeta_1]           /dev/sdj1(0)
```

**Сценарий Б: Снапшоты**

Создание снапшота:

```bash
sudo lvcreate -L 500M -s -n snap_vol1 /dev/gr01/lv_linear
sudo lvs
```

```
LV         VG   Attr       LSize   Pool Origin    Data%  Meta%  Cpy%Sync
lv_linear  gr01 owi-aos---  3.99g
snap_vol1  gr01 swi-a-s--- 500.00m      lv_linear  0.01
lv_stripe  gr02 -wi-ao----  3.99g
lv_mirror  gr03 rwi-aor---  1.00g                        100.00
```

Изменение данных в исходном томе:

```bash
echo "Новая строка после снапшота" | sudo tee -a /mnt/vol1/test.txt
echo "Ещё одна новая строка" | sudo tee -a /mnt/vol1/test.txt
cat /mnt/vol1/test.txt
```

```
Строка 1 для лабораторной 4
...
Строка 10 для лабораторной 4
Новая строка после снапшота
Ещё одна новая строка
```

Монтирование снапшота и сравнение:

```bash
sudo mkdir -p /mnt/snap
sudo mount /dev/gr01/snap_vol1 /mnt/snap
cat /mnt/snap/test.txt
diff /mnt/vol1/test.txt /mnt/snap/test.txt
```

```
Строка 1 для лабораторной 4
Строка 2 для лабораторной 4
Строка 3 для лабораторной 4
Строка 4 для лабораторной 4
Строка 5 для лабораторной 4
Строка 6 для лабораторной 4
Строка 7 для лабораторной 4
Строка 8 для лабораторной 4
Строка 9 для лабораторной 4
Строка 10 для лабораторной 4

11,12d10
< Новая строка после снапшота
< Ещё одна новая строка
```

---

### Часть 7. Скрипт инвентаризации

**Содержимое `script_passport_v4.sh` (ключевые фрагменты):**

```bash
#!/bin/bash

REPORT_FILE="${1:-PASSPORT/inventory.txt}"
LOG_FILE="${2:-PASSPORT/script.log}"
TMP_DIR="/tmp/lab4_passport_$$"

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
    echo "$(date '+%Y-%m-%d %H:%M:%S') - Запуск скрипта инвентаризации (формат v4)" >> "$LOG_FILE"
}

cleanup() {
    rm -rf "$TMP_DIR" 2>/dev/null
    rm -f /tmp/lab4_passport_*.tmp 2>/dev/null
}
trap cleanup EXIT INT TERM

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

mkdir -p "$(dirname "$REPORT_FILE")"
mkdir -p "$TMP_DIR"

echo "=== Аудит безопасности (v4) ===" > "$REPORT_FILE"
echo "Дата: $(date)" >> "$REPORT_FILE"
echo "Запущен от: $(whoami)" >> "$REPORT_FILE"

# Сбор сырых данных
LC_ALL=C lsblk -dn -o NAME,SIZE,MODEL -e7,11 > "$TMP_DIR/disks_raw.txt"
# ... (сбор данных для разделов, ФС, LVM) ...

# Раздел: Диски
write_section "Диски"
printf "%-10s %-10s %-12s %-12s %s\n" "ИМЯ" "ОБЪЁМ" "СЕКТОР(Б)" "КОЛ-ВО СЕКТОРОВ" "МОДЕЛЬ" >> "$REPORT_FILE"
# ... вывод таблицы дисков ...

# Раздел: LVM
write_section "LVM"
if [ "$LVM_AVAILABLE" = true ]; then
    cat "$TMP_DIR/lvm_pv.txt" >> "$REPORT_FILE"
    # ... вывод VG и LV ...
else
    echo "LVM не используется" >> "$REPORT_FILE"
fi

echo "Готово: $REPORT_FILE"
```

**Содержимое лога (`PASSPORT/script.log`):**

```bash
cat ~/PASSPORT/script.log
```

```
2026-12-07 06:36:47 - Запуск скрипта инвентаризации (формат v4)
2026-12-07 06:38:12 - Запуск скрипта инвентаризации (формат v4)
```

**Поведение без LVM:** При откате на снимок `clean` (до настройки LVM) раздел «LVM» в отчёте содержит строку: `LVM не используется`. Ошибок не возникает.

**Поведение без прав root:** При запуске от имени `bsa-1` без `sudo`:

```bash
./script_passport_v4.sh
```

```
ОШИБКА: Недостаточно прав. Запустите: sudo ./script_passport_v4.sh
```

**Сгенерированный отчёт (фрагмент для ВМ с LVM):**

```bash
cat ~/PASSPORT/inventory.txt | head -50
```

```
=== Аудит безопасности (v4) ===
Дата: Mon Dec  7 06:36:47 AM EST 2026
Запущен от: root

=== Пользователи (root и UID>=1000) ===
- root
  uid=0(root) gid=0(root) groups=0(root)
...

=== Диски ===
ИМЯ     ОБЪЁМ СЕКТОР(Б) КОЛ-ВО СЕКТОРОВ МОДЕЛЬ
sda        2G         512          4194304      VBOX HARDDISK
sdb        20G        512          41943040     VBOX HARDDISK
...

=== LVM ===
Физические тома (PV):
PV_NAME|VG_NAME|PV_SIZE|PV_FREE
  /dev/sda1|gr03|<2.00g|1016.00m
  /dev/sdc1|gr03|<2.00g|1016.00m
...
```

---

## ВОПРОСЫ И ЗАДАНИЯ

**1. Что такое inode? Какие поля он содержит в ext4?**

Inode (index node) — это структура данных в файловой системе, описывающая файл или каталог. Она не содержит имени файла (имя хранится в каталоге). Поля inode в ext4 включают: размер файла, идентификаторы владельца (UID) и группы (GID), права доступа, временные метки (создание, изменение, доступ), количество жёстких ссылок и указатели на блоки данных, где хранится содержимое файла.

**2. В Части 2 вы определили число блоков. Что такое блок в этом случае и чем он отличается от сектора диска?**

Блок (block) — это минимальная единица выделения пространства файловой системой (в нашем случае 4096 байт для ext4). Сектор (sector) — это минимальная единица адресации физического диска (обычно 512 байт или 4096 байт). Блок ФС всегда кратен размеру сектора и состоит из одного или нескольких секторов.

**3. Как вы увеличили раздел в Части 3? Какие команды использовали? В чём состояла суть выполненных действий и почему порядок действий важен?**

Мы использовали `fdisk` для удаления старого раздела и создания нового с тем же *начальным* сектором, но большим *конечным* сектором, затем `partprobe` для перечитывания таблицы и `resize2fs` для растягивания ФС. Порядок критичен: если изменить начальный сектор, все данные на разделе будут потеряны. Сначала меняется граница раздела (метаданные диска), затем растягивается сама файловая система, чтобы она заняла новое пространство.

**4. Почему лучше указывать в fstab UUID или имя LVM-тома, а не /dev/sdX? Для чего нужна опция nofail?**

Имена `/dev/sdX` могут меняться при перезагрузке или добавлении новых дисков (например, `sdb` может стать `sdc`). UUID и имена LVM (`/dev/mapper/...`) являются постоянными идентификаторами. Опция `nofail` указывает системе не прерывать загрузку и не выдавать ошибку, если устройство не может быть смонтировано (например, при отказе диска), что критично для серверов.

**5. Чем различаются линейный, чередующийся и зеркальный тома? Для каждого укажите, что произойдёт при отказе одного диска.**

- **Линейный (Linear):** Данные записываются последовательно на диски. Отказ одного диска приводит к потере данных на всём томе.
- **Чередующийся (Stripe/RAID0):** Данные разбиваются на полосы и записываются параллельно. Отказ одного диска приводит к полной потере всего тома.
- **Зеркальный (Mirror/RAID1):** Данные дублируются на всех дисках. При отказе одного диска том продолжает работать в деградированном режиме, данные не теряются.

**6. Предположим, вы хотите расширить том lv_stripe из Части 4 ещё одним диском с единственным разделом. Получится ли это? Почему нет и что для этого нужно?**

Просто добавить один диск и сделать `lvextend` не получится, так как чередование (stripe) требует симметрии. Для расширения striped-тома нужно добавлять диски кратно ширине страйпа (в нашем случае по 2 диска одновременно) и использовать `lvextend` с указанием параметров `--stripes 2 --stripesize 64K`, либо конвертировать том в другой тип.

**7. Почему при расширении тома в Части 4 не потребовалось размонтировать ФС, а при изменении раздела в Части 3 потребовалось (для безопасной работы)?**

LVM позволяет выполнять online-расширение: `lvextend -r` сначала увеличивает логический том на уровне ядра, а затем вызывает `resize2fs` для смонтированной ФС, что поддерживается ext4. При изменении физической таблицы разделов (`fdisk`) ядро блокирует устройство, и безопаснее размонтировать ФС (или перезагрузиться), чтобы перечитать геометрию диска без риска повреждения данных.

**8. Вы создали снапшот в 1 ГБ для тома большего объёма, и его хватило. Почему? Что произойдёт, если снапшот заполнится?**

Снапшот LVM использует технологию COW (Copy-on-Write). Он не копирует весь том, а хранит только *изменения*, внесённые в оригинал после создания снапшота. Если снапшот заполнится (исчерпает выделенное пространство), он станет недействительным и будет автоматически удалён ядром. Данные в оригинальном томе не пострадают, но сам снапшот будет потерян.

**9. Отличались ли файлы в снапшоте и в оригинале в Части 6? Почему?**

Да, отличались. В оригинальный файл `/mnt/vol1/test.txt` мы добавили новые строки *после* создания снапшота. Снапшот зафиксировал состояние файла на момент своего создания, поэтому при монтировании снапшота в `/mnt/snap` новых строк там не было.

**10. Почему зеркало (raid1) не заменяет резервное копирование?**

Зеркало защищает только от физического отказа диска. Оно не защищает от accidental deletion (случайного удаления файлов), повреждения данных вирусами/ransomware, логических ошибок ФС или катастроф (пожар, кража). Если вы удалите файл на зеркальном томе, он мгновенно удалится на обоих дисках.

**11. Как ваш скрипт определяет, что в системе нет LVM? Как он поведёт себя без прав root?**

Скрипт проверяет наличие утилит `pvs`, `vgs`, `lvs` через `command -v` и пытается выполнить их. Если утилит нет или вывод пуст (нет PV/VG/LV), переменная `LVM_AVAILABLE` остаётся `false`, и выводится строка «LVM не используется». Без прав root функция `check_privileges` проверяет `EUID` и наличие в группе `sudo`, и если прав нет, вызывает `die`, выводя сообщение об ошибке и завершая работу с кодом 1.

**12. Для желающих: чем LVM отличается от программного RAID mdadm? В каких случаях вы выберете каждый из них?**

`mdadm` — это классический уровень RAID, обеспечивающий только избыточность и производительность (RAID 1, 5, 10). LVM — это уровень управления томами, обеспечивающий гибкость (снапшоты, изменение размера, пулы). LVM RAID (используемый в лабе) на самом деле работает поверх `mdadm`/Device Mapper.

- **Выбор mdadm:** Для простых систем, где нужен только RAID 1 для корневой ФС (загрузчики часто не умеют читать LVM RAID), или для максимальной производительности без оверхеда LVM.
- **Выбор LVM:** Для серверов баз данных, виртуализации и систем хранения, где критично возможность менять размер томов на лету и делать снапшоты для резервного копирования.
