# Конфигурация виртуальной машины devops-vm

## 1. Параметры машины
VirtualBox, Ubuntu Server 24.04.5 LTS, 2 ГиБ ОЗУ, динамический VDI 25 ГиБ.
В установщике использованы 2 vCPU. После сообщений soft lockup выбран 1 vCPU.
Имя стенда в VirtualBox: devops-voychuk-v6. Имя в гостевой ОС: devops-vm.

## 2. Сетевые интерфейсы
enp0s3 с NAT и DHCP используется для обновлений. enp0s8 Host-only использует
192.168.56.106/24. Windows-хост на этом сегменте имеет адрес 192.168.56.1.
Имя devops.local сопоставляется адресу 192.168.56.106 в резолвере хоста.

## 3. Правило проброса портов
В VirtualBox правило ssh, TCP 127.0.0.1:2222 → гостевой TCP 2222.
На исходном снимке целевой порт 22. При восстановлении сначала используйте
старое правило, затем замените его после перенастройки sshd.

## 4. Учётные записи
student — исходная локальная учётная запись. Создайте devops, добавьте его
в sudo и установите ключ ED25519 в ~/.ssh/authorized_keys (700 для .ssh,
600 для файла, владелец devops). Проверьте вход по ключу перед изменением SSH.

## 5. Служба SSH
Установите openssh-server. Запишите следующие параметры в
/etc/ssh/sshd_config.d/99-hardening.conf.

```sshconfig
Port 2222
PermitRootLogin no
PasswordAuthentication no
KbdInteractiveAuthentication no
PubkeyAuthentication yes
PermitEmptyPasswords no
MaxAuthTries 3
LoginGraceTime 30
AllowUsers devops
X11Forwarding no
ClientAliveInterval 300
ClientAliveCountMax 2
```

Устраните раннюю конфликтующую PasswordAuthentication
в конфигурации cloud-init. Проверьте sshd -t и sshd -T. Оставив текущий сеанс,
отключите ssh.socket, включите и перезапустите ssh.service. Проверьте порт
через ss, обновите NAT и проверьте отдельный SSH-сеанс.
В /etc/hosts гостя задайте 127.0.1.1 devops-vm.devops.local devops-vm.

## 6. Правила межсетевого экрана
Политики deny incoming и allow outgoing. Перед включением разрешите SSH и
HTTP/HTTPS: 2222/tcp, 80/tcp, 443/tcp. Для 2222/tcp примените ufw limit,
для журнала — ufw logging medium. Проверьте ufw status verbose и новый SSH-сеанс.

## 7. Снимки состояния
01-clean-install — Ubuntu Server после установки и начального обновления.
02-keys-configured — создан devops, подтверждён вход по ключу.
03-ssh-hardened — порт 2222, вход только devops по ключу.

## 8. Веб-сервер
Установите пакет nginx. Запишите конфигурацию ниже в /etc/nginx/sites-available/devops-site.
Включите её через ссылку в sites-enabled и отключите ссылку default. /var/www/devops-site принадлежит
devops:devops и имеет режим 755. Файлы получают режим 644 через rsync.
Команда формирования сертификата:
```bash
sudo openssl req -x509 -nodes -days 365 -newkey rsa:2048  -keyout /etc/ssl/private/devops.key -out /etc/ssl/certs/devops.crt  -subj '/CN=devops.local' -addext 'subjectAltName=DNS:devops.local'
```
Ключ root:root 600, сертификат root:root 644. Проверьте nginx -t и выполните
systemctl reload nginx. Перед запуском scripts/deploy.sh на хосте получите
сертификат через SSH и проверьте разрешение имени devops.local.

```nginx
server {
    listen 80;
    listen [::]:80;
    server_name devops.local;
    return 301 https://$host$request_uri;
    access_log /var/log/nginx/devops-site.access.log;
}
server {
    listen 443 ssl;
    listen [::]:443 ssl;
    ssl_certificate /etc/ssl/certs/devops.crt;
    ssl_certificate_key /etc/ssl/private/devops.key;
    ssl_protocols TLSv1.2 TLSv1.3;
    server_name devops.local;
    root /var/www/devops-site;
    index index.html;
    location / {
        try_files $uri $uri/ =404;
    }
    location /app/ {
        proxy_pass http://127.0.0.1:5000/;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }
    error_page 404 /404.html;
    access_log /var/log/nginx/devops-site.access.log;
    error_log /var/log/nginx/devops-site.error.log;
}
```

## 9. Контейнеризация
Docker Engine 29.10.1, Docker Compose version v5.8.1. Подключите официальный подписанный
APT-репозиторий Docker для noble и установите docker-ce, docker-ce-cli,
containerd.io, docker-buildx-plugin и docker-compose-plugin. Включите
docker.service. В группе docker состоит devops, затем требуется новый вход.
Доставьте каталог app/ в ~/app, исключив .env. Создайте на сервере .env
по .env.example с новым паролем, правами 600 и владельцем devops.
Запустите docker compose up -d --build. PostgreSQL хранит данные на томе
app_db_data. СУБД доступна по имени db во внутренней сети app_backend.
Снаружи контейнера приложение принимает трафик только на 127.0.0.1:5000.
Путь /app/ в конфигурации Nginx проксируется на этот адрес. Проверьте
nginx -t, перезагрузите конфигурацию и проверьте /app/health по HTTPS.

## 10. Ansible

Каталог `ansible/` описывает отдельный клон VirtualBox `devops-pr11-voychuk` с Ubuntu Server 24.04. Управляющий узел — Ubuntu в WSL. Ansible подключается по SSH через сеть Host-only к `192.168.56.101`, порт `22`. Отпечаток SSH проверяется по консоли виртуальной машины до первого подключения.

- `inventory/bootstrap.ini` использует `student` и первичный доступ с sudo. После проверки доступа `devops` временные полномочия для bootstrap следует отозвать.
- `inventory/prod.ini` использует `devops` и отдельный закрытый ключ из файловой системы управляющего узла. Публичный ключ для роли SSH должен находиться рядом с закрытым и иметь суффикс `.pub`.
- `base` устанавливает Docker Engine из официального репозитория и зависимости. `ssh` создаёт учётную запись, устанавливает ключ и включает UFW с входящими TCP-портами 22 и 80. `nginx` задаёт reverse proxy. `app` сначала скачивает образ, затем запускает его и ждёт здорового ответа.
- Источник образа — `ghcr.io/bombilaavtobusa/devops-ci-app`. Проверенный тег — `25defaa2478ac9555679a15d24420b53dae44328`. Порт контейнера 5000 опубликован на loopback ВМ. В сети Host-only `/health` доступен через Nginx на порту 80.

```bash
cd ansible
ansible-galaxy collection install -r requirements.yml
export DEVOPS_VM_HOST=192.168.56.101
export DEVOPS_APP_TAG=25defaa2478ac9555679a15d24420b53dae44328
export DEVOPS_SSH_KEY="$HOME/.ssh/devops_pr11_voychuk"
ansible-playbook -i inventory/bootstrap.ini --private-key "$DEVOPS_SSH_KEY" --ask-become-pass site.yml
ansible-playbook site.yml
ansible-playbook audit.yml
curl --fail "http://$DEVOPS_VM_HOST/health"
```

Для проверенного проброса на управляющем узле можно задать `DEVOPS_VM_PORT`. Порт SSH в гостевой системе остаётся 22. При отсутствии нового тега Ansible завершает задачу загрузки до смены контейнера. `audit.yml` сверяет состояние, точный тег и работоспособность работающего сервиса без внесения изменений.
