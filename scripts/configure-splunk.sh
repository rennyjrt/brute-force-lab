#!/bin/bash
set -e

echo "[*] Esperando que Splunk esté listo..."
until curl -s -o /dev/null -w "%{http_code}" \
  http://localhost:8000/en-US/account/login | grep -q "200"; do
    sleep 10
    echo "[*] Splunk aún no está listo, reintentando..."
done

echo "[*] Aplicando configuraciones..."

# Crear índice ssh_logs
docker exec splunk_siem sudo -u splunk /opt/splunk/bin/splunk add index ssh_logs \
  -auth admin:CiberDefensa2026! 2>/dev/null || echo "[!] Índice ya existe, continuando..."

# Habilitar receiver en 9997
docker exec splunk_siem sudo -u splunk /opt/splunk/bin/splunk enable listen 9997 \
  -auth admin:CiberDefensa2026! 2>/dev/null || echo "[!] Puerto 9997 ya configurado, continuando..."

# Copiar props.conf y transforms.conf
docker cp splunk/props.conf splunk_siem:/opt/splunk/etc/system/local/props.conf
docker cp splunk/transforms.conf splunk_siem:/opt/splunk/etc/system/local/transforms.conf

# Reiniciar Splunk para aplicar cambios
echo "[*] Reiniciando Splunk..."
docker restart splunk_siem

# Esperar que vuelva a estar healthy
echo "[*] Esperando que Splunk vuelva a estar disponible..."
until curl -s -o /dev/null -w "%{http_code}" \
  http://localhost:8000/en-US/account/login | grep -q "200"; do
    sleep 10
    echo "[*] Esperando..."
done

echo "[*] Configuración completada. Accedé a http://localhost:8000"
