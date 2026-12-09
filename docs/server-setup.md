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
