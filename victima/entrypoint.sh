#!/bin/bash
set -e

echo "[*] Preparando /var/log/auth.log..."
mkdir -p /var/log
touch /var/log/auth.log
chmod 666 /var/log/auth.log

echo "[*] Iniciando syslogd..."
/usr/sbin/syslogd --no-forward
sleep 2

echo "[*] Iniciando servicio SSH..."
/usr/sbin/sshd

echo "[*] Iniciando Splunk Universal Forwarder..."
/opt/splunkforwarder/bin/splunk start --accept-license --answer-yes --no-prompt

echo "[*] Contenedor víctima listo."
echo "[*] SSH escuchando en puerto 22"
echo "[*] Forwarder enviando logs a splunk_siem:9997"

exec tail -f /var/log/auth.log
