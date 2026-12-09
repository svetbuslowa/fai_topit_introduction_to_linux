# ОТЧЁТ ПО ЛАБОРАТОРНОЙ РАБОТЕ №5
## Основы контейнеризации в Linux: Docker

**Выполнила:** Буслова Светлана Андреевна
**Дата:** 07.12.2026

## Часть 1. Установка и проверка Docker

### 1. Вывод команды `docker run hello-world`:
```bash
Hello from Docker!
This message shows that your installation appears to be working correctly.

To generate this message, Docker took the following steps:
 1. The Docker client contacted the Docker daemon.
 2. The Docker daemon pulled the "hello-world" image from the Docker Hub.
    (amd64)
 3. The Docker daemon created a new container from that image which runs the
    executable that produces the output you are currently reading.
 4. The Docker daemon streamed that output to the Docker client, which sent it
    to your terminal.
```

### 2. Вывод команды `docker version`:
```bash
Client: Docker Engine - Community
 Version:           29.10.1
 API version:       1.57
 Go version:        go1.27.4
 Git commit:        c48360f
 Built:             Tue Nov 24 19:44:19 2026
 OS/Arch:           linux/amd64
 Context:           default

Server: Docker Engine - Community
 Engine:
  Version:          29.10.1
  API version:      1.57 (minimum version 1.40)
  Go version:       go1.27.4
  Git commit:       54cd494
  Built:            Tue Nov 24 19:44:41 2026
  OS/Arch:          linux/amd64
  Experimental:     false
 containerd:
  Version:          v2.4.2
  GitCommit:        b7a25261e029d68978bbf290df0a62fc819b3c51
 runc:
  Version:          1.5.3
  GitCommit:        v1.5.3-0-g46365c62
 docker-init:
  Version:          0.19.0
  GitCommit:        de40ad0
```

### 3. Фрагмент `docker system info`:
- Server Version: `29.10.1`
- Storage Driver: `overlayfs`
- Images: `3`
- Containers: `2`

---

## Часть 2. Первые контейнеры

### 1. Список образов (`docker images`):
```bash
IMAGE                ID             DISK USAGE   CONTENT SIZE   EXTRA
hello-world:latest   1e4c05b897a7       25.9kB         9.49kB    U   
nginx:latest         6a3df739b631        243MB         66.8MB        
ubuntu:latest        a8417def3fc3        163MB         45.9MB
```

### 2. Создание, запуск и остановка контейнера web1:
Команда создания: `sudo docker create --name web1 nginx`

Вывод `sudo docker ps` (только запущенные):
```bash
CONTAINER ID   IMAGE     COMMAND   CREATED   STATUS    PORTS     NAMES
```

Вывод `sudo docker ps -a` (все контейнеры):
```bash
CONTAINER ID   IMAGE         COMMAND                  CREATED          STATUS                      PORTS     NAMES
c8e657848b4f   nginx         "/docker-entrypoint.…"   11 seconds ago   Created                               web1
87f147b44e88   hello-world   "/hello"                 10 minutes ago   Exited (0) 10 minutes ago             relaxed_wu
4629f30fdf52   hello-world   "/hello"                 55 minutes ago   Exited (0) 55 minutes ago             sleepy_aryabhata
```

Команда запуска: `sudo docker start web1`
Вывод `sudo docker ps`:
```bash
CONTAINER ID   IMAGE     COMMAND                  CREATED          STATUS         PORTS     NAMES
c8e657848b4f   nginx     "/docker-entrypoint.…"   22 minutes ago   Up 4 seconds   80/tcp    web1
```

Команда остановки: `sudo docker stop web1`
Вывод `sudo docker ps -a`:
```bash
CONTAINER ID   IMAGE         COMMAND                  CREATED             STATUS                         PORTS     NAMES
c8e657848b4f   nginx         "/docker-entrypoint.…"   22 minutes ago      Exited (0) 3 seconds ago                 web1
87f147b44e88   hello-world   "/hello"                 32 minutes ago      Exited (0) 32 minutes ago                relaxed_wu
4629f30fdf52   hello-world   "/hello"                 About an hour ago   Exited (0) About an hour ago             sleepy_aryabhata
```

### 3. Запуск контейнеров разными способами:
1. В фоновом режиме: `sudo docker run -d --name web2 nginx`
2. Интерактивный режим: `sudo docker run -it --name u1 ubuntu bash` (выполнен `exit`)
3. Одноразовый запуск: `sudo docker run --rm ubuntu echo "Hello, Docker!"`
4. С ограничением ресурсов: `sudo docker run -d --name web3 --memory=256m --cpus=0.5 nginx`

### 4. Исследование контейнера web2:
Команда: `sudo docker logs web2` (фрагмент)
```bash
2026/12/07 16:29:23 [notice] 1#1: using the "epoll" event method
2026/12/07 16:29:23 [notice] 1#1: nginx/1.31.10
2026/12/07 16:29:23 [notice] 1#1: start worker processes
2026/12/07 16:29:23 [notice] 1#1: start worker process 29
2026/12/07 16:29:23 [notice] 1#1: start worker process 30
```

Команда: `sudo docker top web2`
```bash
UID                 PID                 PPID                C                   STIME               TTY                 TIME                CMD
root                15028               15002               0                   11:29               ?                   00:00:00            nginx: master process nginx -g daemon off;
101                 15075               15028               0                   11:29               ?                   00:00:00            nginx: worker process
101                 15076               15028               0                   11:29               ?                   00:00:00            nginx: worker process
```

Команда: `ps -ef | grep '[n]ginx'`
```bash
root       15028   15002  0 11:29 ?        00:00:00 nginx: master process nginx -g daemon off;
101        15075   15028  0 11:29 ?        00:00:00 nginx: worker process
101        15076   15028  0 11:29 ?        00:00:00 nginx: worker process
```

Команда: `sudo docker inspect -f '{{.State.Pid}}' web2`
Вывод: `15028`

Команда: `grep NSpid /proc/15028/status`
Вывод: `NSpid:  15028   1`

Команда: `pstree -sp 15028`
```bash
systemd(1)───containerd-shim(15002)───nginx(15028)─┬─nginx(15075)
                                                   └─nginx(15076)
```

### 5. Статистика и инспекция ресурсов:
Команда: `sudo docker stats --no-stream`
```bash
CONTAINER ID   NAME      CPU %     MEM USAGE / LIMIT     MEM %     NET I/O         BLOCK I/O        PIDS
bf35440722ac   web3      0.00%     3.375MiB / 256MiB     1.32%     1.08kB / 126B   0B / 12.3kB      3
19db654ba49e   web2      0.00%     3.402MiB / 1.927GiB   0.17%     1.59kB / 126B   4.1kB / 16.4kB   3
```

Команда: `sudo docker inspect web3 | grep -E 'Memory|NanoCpus|IP'`
```bash
            "Memory": 268435456,
            "NanoCpus": 500000000,
            "MemoryReservation": 0,
            "MemorySwap": 536870912,
            "MemorySwappiness": null,
                    "IPAMConfig": null,
                    "IPAddress": "172.17.0.3",
```

### 6. Уборка:
Команда: `sudo docker rm -f $(sudo docker ps -aq)`
Вывод: удалены все учебные контейнеры (`web1`, `web2`, `web3`, `u1`, `hello-world`).

### 7. Задание: однострочник с подтверждением
Однострочник: `read -rp "Введите 'I AM SURE': " x; if [ "$x" = "I AM SURE" ]; then sudo docker ps -aq | xargs -r sudo docker rm -f; else echo "CANCELED"; fi`

**Тест №1. Неверный ввод (введено `nope`):**
```bash
$ read -rp "Введите 'I AM SURE': " x; if [ "$x" = "I AM SURE" ]; then sudo docker ps -aq | xargs -r sudo docker rm -f; else echo "CANCELED"; fi
Введите 'I AM SURE': nope
CANCELED
```
Результат: контейнеры остались, вывод `CANCELED`.

**Тест №2. Верный ввод (введено `I AM SURE`):**
```bash
$ read -rp "Введите 'I AM SURE': " x; if [ "$x" = "I AM SURE" ]; then sudo docker ps -aq | xargs -r sudo docker rm -f; else echo "CANCELED"; fi
Введите 'I AM SURE': I AM SURE
f9de4903362e
dbca9dc1d797
```
Результат: все контейнеры удалены.

**Тест №3. Пустой список контейнеров (введено `aboba`):**
```bash
$ read -rp "Введите 'I AM SURE': " x; if [ "$x" = "I AM SURE" ]; then sudo docker ps -aq | xargs -r sudo docker rm -f; else echo "CANCELED"; fi
Введите 'I AM SURE': aboba
CANCELED
```
Результат: ошибки нет, флаг `-r` у `xargs` предотвращает запуск `docker rm` при пустом списке.

---

## Часть 3. Образ и контейнер: commit и Dockerfile

### 1. Установка nano в контейнер и проверка diff:
Команда: `sudo docker diff base | head -20`
```bash
C /usr
C /usr/share
A /usr/share/nano
A /usr/share/nano/python.nanorc
A /usr/share/nano/yaml.nanorc
A /usr/share/nano/extra
A /usr/share/nano/extra/haskell.nanorc
A /usr/share/nano/extra/povray.nanorc
A /usr/share/nano/extra/spec.nanorc
A /usr/share/nano/extra/ada.nanorc
A /usr/share/nano/extra/fortran.nanorc
A /usr/share/nano/guile.nanorc
A /usr/share/nano/json.nanorc
A /usr/share/nano/nanohelp.nanorc
A /usr/share/nano/tex.nanorc
A /usr/share/nano/xml.nanorc
A /usr/share/nano/autoconf.nanorc
A /usr/share/nano/changelog.nanorc
A /usr/share/nano/debian.nanorc
A /usr/share/nano/ocaml.nanorc
```
Команда: `sudo docker run --rm ubuntu which nano`
Вывод: (пустой). Пояснение: образ `ubuntu` остался неизменным, изменения попали только в слой контейнера.

### 2. Фиксация изменений через commit:
Команда: `sudo docker commit base my_ubuntu_nano`
Команда: `sudo docker run --rm my_ubuntu_nano which nano`
Вывод: `/usr/bin/nano`

Команда: `sudo docker image history my_ubuntu_nano` (фрагмент)
```bash
IMAGE          CREATED         CREATED BY                                      SIZE      COMMENT
1318de0f381d   3 minutes ago   /bin/bash                                       46.6MB    
a8417def3fc3   2 weeks ago     umoci raw add-layer --image /home/buildd/roc…   12.3kB    Add rock control metadata
```

### 3. Сборка образа из Dockerfile:
Содержимое файла `Dockerfile`:
```bash
FROM ubuntu:24.04
RUN apt-get update && apt-get install -y nano iputils-ping && rm -rf /var/lib/apt/lists/*
CMD ["/bin/bash"]
```

Команда: `sudo docker run --rm my-ubuntu:1.0 which nano`
Вывод: `/usr/bin/nano`

Команда: `sudo docker images | grep -E 'my_ubuntu_nano|my-ubuntu'`
```bash
my-ubuntu:1.0           c24419db5e4c        121MB         30.4MB        
my_ubuntu_nano:latest   1318de0f381d        238MB         74.8MB        
```
Пояснение: образ из Dockerfile меньше, так как в нём выполнена очистка кэша `rm -rf /var/lib/apt/lists/*`.

---

## Часть 4. Данные и сеть

### 1. Bind mount (монтирование каталога):
```bash
$ mkdir -p /tmp/realdir && echo "hello from host" > /tmp/realdir/test.txt
$ sudo docker run -d --name d1 -v /tmp/realdir:/app ubuntu sleep infinity
$ sudo docker exec d1 ls /app
test.txt
$ sudo docker exec d1 sh -c 'echo "from container" > /app/new.txt'
$ ls /tmp/realdir
new.txt  test.txt
```

### 2. Именованный том (Volume):
```bash
$ sudo docker volume create my_data
$ sudo docker run -d --name d2 -v my_data:/data ubuntu sleep infinity
$ sudo docker exec d2 sh -c 'echo "volume data" > /data/file.txt'
$ sudo docker rm -f d2
$ sudo docker run --rm -v my_data:/data ubuntu cat /data/file.txt
volume data
```

### 3. Копирование файлов (docker cp):
```bash
$ echo "host file" > /tmp/hostfile.txt
$ sudo docker cp /tmp/hostfile.txt d1:/app/
$ sudo docker cp d1:/app/new.txt /tmp/from_container.txt
$ cat /tmp/from_container.txt
from container
```

### 4. Публикация порта:
```bash
$ sudo docker run -d --name web -p 8080:80 nginx
$ curl -I http://localhost:8080
HTTP/1.1 200 OK
Server: nginx/1.31.10
Date: Mon, 07 Dec 2026 18:19:17 GMT
Content-Type: text/html
```

### 5. Сеть (Network):
```bash
$ sudo docker network create my_network
$ sudo docker run -dit --name u1 --network my_network my-ubuntu:1.0
$ sudo docker run -dit --name u2 --network my_network my-ubuntu:1.0
$ sudo docker exec u1 ping -c 2 u2
PING u2 (172.18.0.3) 56(84) bytes of data.
64 bytes from u2.my_network (172.18.0.3): icmp_seq=1 ttl=64 time=0.684 ms
64 bytes from u2.my_network (172.18.0.3): icmp_seq=2 ttl=64 time=0.074 ms
```

---

## Часть 5. Развёртывание связки WordPress + MySQL

### 1. Блок А: Первоначальный запуск
**Создание сети и каталогов:**
`sudo docker network create wp_net`
`sudo mkdir -p /wp/db_data /wp/wp_data`

**Запуск базы данных:**
```bash
sudo docker run -d --name wp_db --network wp_net -v /wp/db_data:/var/lib/mysql -e MYSQL_ROOT_PASSWORD=rootpass -e MYSQL_DATABASE=wordpress -e MYSQL_USER=wpuser -e MYSQL_PASSWORD=wppass mysql:8.0
```
*Пояснение ключей:* `-d` (фон), `--name` (имя), `--network` (пользовательская сеть для DNS), `-v` (сохранение данных БД на хосте), `-e` (переменные окружения для инициализации).

**Запуск WordPress:**
```bash
sudo docker run -d --name wp_web --network wp_net -p 8080:80 -v /wp/wp_data:/var/www/html/wp-content -e WORDPRESS_DB_HOST=wp_db -e WORDPRESS_DB_NAME=wordpress -e WORDPRESS_DB_USER=wpuser -e WORDPRESS_DB_PASSWORD=wppass wordpress:php8.3-apache
```
*Пояснение ключей:* `-p 8080:80` (проброс порта), `-v` (сохранение контента на хосте), `-e` (параметры подключения к БД).

### 2. Блок Б: Пересоздание с env-файлами и ограничениями ресурсов
**Содержимое env-файлов:**
`~/db.env`:
```bash
MYSQL_ROOT_PASSWORD=rootpass
MYSQL_DATABASE=wordpress
MYSQL_USER=wpuser
MYSQL_PASSWORD=wppass
```
`~/wp.env`:
```bash
WORDPRESS_DB_HOST=wp_db
WORDPRESS_DB_NAME=wordpress
WORDPRESS_DB_USER=wpuser
WORDPRESS_DB_PASSWORD=wppass
```

**Защита файлов и проверка прав:**
```bash
$ chmod 600 ~/db.env ~/wp.env
$ ls -l ~/db.env ~/wp.env
-rw------- 1 bsa-1 bsa-1  94 Dec  8 14:04 /home/bsa-1/db.env
-rw------- 1 bsa-1 bsa-1 106 Dec  8 14:07 /home/bsa-1/wp.env
```
*Пояснение:* права `600` разрешают чтение и запись только владельцу, что безопасно для паролей.

**Запуск с ограничениями:**
```bash
sudo docker run -d --name wp_db --network wp_net -v /wp/db_data:/var/lib/mysql --memory=512m --cpus=0.5 --env-file ~/db.env mysql:8.0
sudo docker run -d --name wp_web --network wp_net -p 8080:80 -v /wp/wp_data:/var/www/html/wp-content --memory=512m --cpus=0.5 --env-file ~/wp.env wordpress:php8.3-apache
```
*Пояснение новых ключей:* `--memory=512m` (ограничение ОЗУ), `--cpus=0.5` (ограничение CPU), `--env-file` (загрузка переменных из файла).

**Проверка:**
```bash
$ sudo docker ps
CONTAINER ID   IMAGE                     COMMAND                  CREATED          STATUS          PORTS                                     NAMES
c78cc5c98272   wordpress:php8.3-apache   "docker-entrypoint.s…"   35 seconds ago   Up 34 seconds   0.0.0.0:8080->80/tcp, [::]:8080->80/tcp   wp_web
6fcc7362d0ab   mysql:8.0                 "docker-entrypoint.s…"   39 seconds ago   Up 39 seconds   3306/tcp, 33060/tcp                       wp_db

$ curl -I http://localhost:8080
HTTP/1.1 200 OK
Date: Tue, 08 Dec 2026 19:08:38 GMT
Server: Apache/2.4.71 (Debian)
X-Powered-By: PHP/8.3.37

$ sudo docker inspect wp_db | grep -E 'Memory|NanoCpus'
            "Memory": 536870912,
            "NanoCpus": 500000000,
```
*Пояснение:* `536870912` байт = 512 МБ, `500000000` нано-CPU = 0.5 ядра. Статус `200 OK` подтверждает работу сайта.

---

## Часть 6. Скрипт инвентаризации v5

### 1. Содержимое скрипта `script_passport_v5.sh` (фрагмент новой функции):
```bash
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
        sudo docker version --format 'Client: {{.Client.Version}} | Server: {{.Server.Version}}' >> "$REPORT_FILE" 2>/dev/null
        echo "--- Образы ---" >> "$REPORT_FILE"
        sudo docker images --format '{{.Repository}}\t{{.Tag}}\t{{.ID}}\t{{.Size}}' | column -t -s $'\t' >> "$REPORT_FILE" 2>/dev/null
        echo "--- Запущенные контейнеры ---" >> "$REPORT_FILE"
        local running=$(sudo docker ps --format '{{.ID}}\t{{.Names}}\t{{.Image}}\t{{.Status}}' 2>/dev/null)
        if [ -z "$running" ]; then echo "Запущенных контейнеров нет" >> "$REPORT_FILE"
        else echo "$running" | column -t -s $'\t' >> "$REPORT_FILE"; fi
    else
        echo "Служба не активна, информация о контейнерах и образах недоступна." >> "$REPORT_FILE"
    fi
}
```

### 2. Отчёты для трёх состояний Docker:

**Состояние 1: Docker работает (контейнеры запущены)**
```bash
=== Docker Inventory (v5) ===
Статус службы docker: active
--- Версии ---
Client: 29.10.1 | Server: 29.10.1
--- Образы ---
my-ubuntu    1.0            c24419db5e4c  121MB
wordpress    php8.3-apache  5514072bf6fa  1.12GB
nginx        latest         6a3df739b631  243MB
mysql        8.0            7dcddc01f13b  1.1GB
hello-world  latest         1e4c05b897a7  25.9kB
ubuntu       latest         a8417def3fc3  163MB
--- Запущенные контейнеры ---
c78cc5c98272  wp_web  wordpress:php8.3-apache  Up 12 minutes
6fcc7362d0ab  wp_db   mysql:8.0                Up 12 minutes
```

**Состояние 2: Docker остановлен**
```bash
=== Docker Inventory (v5) ===
Статус службы docker: inactive
Служба не активна, информация о контейнерах и образах недоступна.
```

**Состояние 3: Docker запущен, но контейнеры остановлены/удалены**
```bash
=== Docker Inventory (v5) ===
Статус службы docker: active
--- Версии ---
Client: 29.10.1 | Server: 29.10.1
--- Образы ---
my-ubuntu    1.0            c24419db5e4c  121MB
wordpress    php8.3-apache  5514072bf6fa  1.12GB
nginx        latest         6a3df739b631  243MB
mysql        8.0            7dcddc01f13b  1.1GB
hello-world  latest         1e4c05b897a7  25.9kB
ubuntu       latest         a8417def3fc3  163MB
--- Запущенные контейнеры ---
Запущенных контейнеров нет
```

### 3. Содержимое лога:
```bash
sudo ~/script_passport_v5.sh
2026-12-08 14:20:51 - Запуск скрипта инвентаризации (формат v5)
2026-12-08 14:21:00 - Запуск скрипта инвентаризации (формат v5)
2026-12-08 14:21:06 - Запуск скрипта инвентаризации (формат v5)
```

---

## Вопросы и задания

**1. Чем контейнер отличается от виртуальной машины? Какие механизмы ядра Linux обеспечивают изоляцию контейнера?**
Контейнер виртуализирует операционную систему (все контейнеры используют общее ядро хоста), тогда как виртуальная машина виртуализирует аппаратное обеспечение и имеет собственное полноценное ядро и гостевую ОС. Изоляцию в Linux обеспечивают три основных механизма:
- **Namespaces** (пространства имен): изолируют процессы (PID), сеть (NET), файловую систему (MNT), имена хостов (UTS), межпроцессное взаимодействие (IPC) и пользователей (User).
- **Cgroups** (контрольные группы): ограничивают и учитывают использование ресурсов (CPU, RAM, I/O) для группы процессов.
- **UnionFS** (например, `overlayfs`): обеспечивает работу с многослойной файловой системой, разделяя read-only слои образа и read-write слой контейнера.

**2. Чем образ отличается от контейнера? Что происходит с данными в контейнере при его удалении? Почему nano не появился в исходном образе ubuntu, когда вы установили его в контейнере?**
Образ — это неизменяемый (read-only) шаблон, состоящий из слоев. Контейнер — это запущенный экземпляр образа, к которому добавляется один тонкий изменяемый (read-write) верхний слой. При удалении контейнера этот верхний слой и все несохраненные внутри него данные безвозвратно удаляются (данные во внешних томах или bind mount сохраняются). `nano` не появился в исходном образе `ubuntu`, потому что команда установки записала файлы только в изменяемый слой конкретного контейнера `base`, а базовые слои образа остаются read-only и не модифицируются.

**3. Что делает docker commit и что показывает docker diff? Какой слой контейнера попадает в новый образ, а что в образ не попадает?**
`docker commit` создает новый read-only образ из текущего состояния файловой системы контейнера. `docker diff` показывает изменения в файловой системе контейнера относительно его базового образа (A — added/добавлено, C — changed/изменено, D — deleted/удалено). В новый образ попадает только содержимое верхнего изменяемого слоя контейнера (файлы, которые были добавлены или изменены). В образ **не попадают**: запущенные процессы, содержимое оперативной памяти, переменные окружения, заданные через `-e` при запуске, и данные, хранящиеся во внешних томах (volumes/bind mounts).

**4. Чем образ, созданный через commit, хуже образа из Dockerfile? Назовите не менее трёх причин и скажите, в каких случаях commit всё же уместен.**
1. **Отсутствие воспроизводимости и документации:** Dockerfile служит явной документацией процесса сборки, а `commit` создает "черный ящик", историю изменений в котором отследить сложно.
2. **Раздутый размер:** При `commit` в образ попадают все временные файлы и кэш пакетного менеджера (например, `/var/lib/apt/lists`), тогда как в Dockerfile можно выполнить очистку в том же слое (`RUN ... && rm -rf ...`), минимизируя размер.
3. **Сложность аудита безопасности:** Трудно понять, какие именно пакеты или настройки были изменены вручную.
`commit` уместен для быстрого сохранения состояния при отладке, создания снапшота сложной ручной конфигурации legacy-приложения или экстренного бэкапа состояния контейнера перед рискованными изменениями.

**5. Был ли контейнер MySQL доступен из внешней сети? Почему?**
Нет, контейнер MySQL не был доступен из внешней сети (с хост-машины или из интернета). При его запуске мы не использовали флаг публикации портов (`-p` или `--publish`). Он был подключен только к пользовательской сети `wp_net`, что обеспечивало изолированное DNS-разрешение и связь только с другими контейнерами в этой же сети (например, с `wp_web` по имени хоста `wp_db`).

**6. Почему сайт после пересоздания контейнеров в Блоке Б остался доступным и с теми же данными?**
Потому что данные базы данных и файлы WordPress (темы, плагины, загрузки) были привязаны к файловой системе хоста через механизмы монтирования (`-v /wp/db_data:/var/lib/mysql` и `-v /wp/wp_data:/var/www/html/wp-content`). При удалении контейнеров (`docker rm -f`) удаляется только их изменяемый слой, а данные на диске хоста остаются нетронутыми. Новые контейнеры при запуске подключились к тем же самым каталогам и подхватили существующие данные.

**7. Как в Docker автоматически запускать контейнеры при старте системы без docker-compose?**
Необходимо использовать политику перезапуска при создании или обновлении контейнера с помощью флага `--restart`. Например: `--restart=always` (всегда запускать при старте демона Docker и после сбоев) или `--restart=unless-stopped` (запускать всегда, кроме случаев, когда контейнер был явно остановлен пользователем). Также сама служба Docker должна быть включена в автозагрузку ОС (`systemctl enable docker`).

**8. Как поставить конкретную версию образа и почему тег latest нежелателен в учебных и производственных конфигурациях?**
Конкретная версия указывается через тег после двоеточия, например: `docker pull ubuntu:24.04` или `mysql:8.0.32`. Тег `latest` нежелателен, потому что он является плавающим (mutable): он может указывать на разные версии образа в разное время. Это нарушает принцип воспроизводимости: сборка, которая работала вчера, может сломаться сегодня, если автор образа обновил `latest`, добавив туда breaking changes или новые уязвимости.

**9. Как в Linux посмотреть строку запуска процесса (команду и её ключи), в том числе процесса контейнера?**
С помощью команды `ps` с форматированным выводом или чтения псевдофайловой системы `/proc`:
```bash
# Общий список с полными аргументами
ps -eo pid,user,args

# Для конкретного PID (заменяет нулевые байты на пробелы)
cat /proc/<PID>/cmdline | tr '\0' ' '

# Специфично для Docker
docker inspect <container> --format='{{.Config.Cmd}}'
```

**10. В чём преимущество передачи параметров через файл (--env-file) по сравнению с ключами -e в командной строке?**
1. **Безопасность:** Параметры, переданные через `-e`, сохраняются в истории команд оболочки (например, `.bash_history`) и видны в выводе `ps` или `docker inspect`, что опасно для паролей. Файл `.env` можно защитить правами доступа (например, `chmod 600`).
2. **Удобство управления:** При большом количестве переменных файл делает команду запуска чистой и читаемой, а также позволяет легко переиспользовать одни и те же настройки для разных окружений (dev, stage, prod).

**11. Чем опасна команда docker rm -f $(docker ps -aq)? Зачем в однострочнике нужен запрос подтверждения и что происходит с данными в bind mount после такой очистки?**
Эта команда принудительно (`-f`) удаляет **все** контейнеры в системе (как запущенные, так и остановленные), что может привести к мгновенному падению важных сервисов и потере данных внутри них. Запрос подтверждения (`read -rp`) нужен как защита от случайного нажатия Enter или ошибки копирования команды. Данные в bind mount (примонтированных каталогах хоста) при этом **не удаляются** и остаются в безопасности на файловой системе хост-машины, так как `docker rm` удаляет только метаданные и изменяемый слой контейнера, но не трогает файлы за его пределами.

**12. Как ваш скрипт определяет, что Docker установлен и работает? Что покажет скрипт, если служба остановлена?**
Скрипт проверяет наличие исполняемого файла командой `command -v docker`. Если он найден, скрипт проверяет статус системной службы через `systemctl is-active docker`. Если служба остановлена (статус `inactive`), скрипт не пытается выполнять команды `docker` (чтобы избежать ошибок или зависаний), а выводит в отчёт сообщение: *"Служба не активна, информация о контейнерах и образах недоступна"*, после чего корректно завершает эту секцию и переходит к следующим проверкам.
