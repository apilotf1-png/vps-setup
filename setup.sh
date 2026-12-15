#!/usr/bin/env bash
set -e

# Проверка запуска от root
if [[ $EUID -ne 0 ]]; then
   echo "Ошибка: запустите скрипт от имени root (su - или sudo bash ...)"
   exit 1
fi

export DEBIAN_FRONTEND=noninteractive

echo "=== [1/5] Обновление системы и установка базовых пакетов ==="
apt-get update -y
apt-get -o Dpkg::Options::="--force-confdef" -o Dpkg::Options::="--force-confold" upgrade -y
apt-get install -y curl cron ufw fail2ban python3-systemd sudo nano

systemctl enable --now cron

echo "=== [2/5] Отключение IPv6 и входящего пинга (ICMP) ==="
cat <<EOF > /etc/sysctl.d/99-custom-hardening.conf
# Отключение IPv6
net.ipv6.conf.all.disable_ipv6 = 1
net.ipv6.conf.default.disable_ipv6 = 1
net.ipv6.conf.lo.disable_ipv6 = 1

# Игнорирование входящих ping-запросов (ICMP echo-request)
net.ipv4.icmp_echo_ignore_all = 1
EOF

sysctl --system

echo "=== [3/5] Настройка и включение UFW ==="
sed -i 's/^IPV6=yes/IPV6=no/' /etc/default/ufw

ufw default deny incoming
ufw default allow outgoing

# Разрешаем SSH, HTTP и HTTPS (TCP + UDP)
ufw allow 22/tcp
ufw allow 80/tcp
ufw allow 443/tcp
ufw allow 443/udp

ufw --force enable

echo "=== [4/5] Настройка и запуск Fail2ban ==="
cat <<EOF > /etc/fail2ban/jail.local
[sshd]
enabled  = true
port     = ssh
filter   = sshd
backend  = systemd
maxretry = 3
bantime  = 600
findtime = 60

[recidive]
enabled  = true
backend  = auto
bantime  = 24h
findtime = 12h
maxretry = 5
EOF

systemctl enable --now fail2ban

echo "=== [5/5] Первичная настройка завершена. Запуск установки 3x-ui ==="
bash <(curl -Ls https://raw.githubusercontent.com/mhsanaei/3x-ui/master/install.sh)
