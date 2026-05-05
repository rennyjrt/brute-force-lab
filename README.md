# 🔐 Detección de Ataques de Fuerza Bruta SSH con Splunk

## 📌 Índice

1. [Introducción](#introducción)
2. [Arquitectura del laboratorio](#arquitectura-del-laboratorio)
3. [Requisitos previos](#requisitos-previos)
4. [Estructura del repositorio](#estructura-del-repositorio)
5. [Despliegue de la infraestructura](#despliegue-de-la-infraestructura)
6. [Configuración de Splunk](#configuración-de-splunk)
7. [Ejecución del ataque](#ejecución-del-ataque)
8. [Detección en Splunk](#detección-en-splunk)
9. [Conclusiones](#conclusiones)

---

## Introducción

Este laboratorio simula un escenario real de ataque de fuerza bruta sobre el protocolo SSH, y demuestra cómo un analista SOC puede detectarlo utilizando Splunk como SIEM.

**Objetivos:**

- Desplegar una infraestructura de laboratorio reproducible mediante Docker
- Simular un ataque de fuerza bruta SSH con Hydra desde Kali Linux
- Recolectar y analizar los logs de autenticación con Splunk
- Crear queries SPL para detectar el ataque y la credencial comprometida

**Herramientas utilizadas:**

| Herramienta | Rol | Versión |
|---|---|---|
| Docker + Docker Compose | Orquestación de contenedores | - |
| Splunk Enterprise | SIEM / Análisis de logs | 9.1.2 |
| Splunk Universal Forwarder | Recolección de logs | 9.2.1 |
| Hydra | Herramienta de fuerza bruta | 9.6 |
| Kali Linux | Host del atacante | - |
| Debian Bullseye | Máquina víctima | - |

> ⚠️ **Aviso legal:** Este laboratorio está diseñado exclusivamente para fines educativos en un entorno controlado. No utilizar estas técnicas contra sistemas sin autorización explícita.

---

## Arquitectura del laboratorio

```
┌───────────────────────────────────────────────────────┐
│                    Kali Linux (Host)                  │
│                                                       │
│  ┌──────────────────────┐   ┌──────────────────────┐  │
│  │    splunk_siem       │   │    servidor_ssh      │  │
│  │  splunk/splunk:9.1.2 │   │  debian:bullseye-slim│  │
│  │                      │   │                      │  │
│  │  Puerto 8000 (Web UI)│   │  Puerto 2222 (SSH)   │  │
│  │  Puerto 9997 (UF)    │   │                      │  │
│  │  Puerto 8088 (HEC)   │   │  OpenSSH Server      │  │
│  │                      │   │  Universal Forwarder │  │
│  └──────────┬───────────┘   └──────────┬───────────┘  │
│             │         soc_net          │              │
│             └──────────────────────────┘              │
│                    172.18.0.0/16                      │
└───────────────────────────────────────────────────────┘

Flujo de logs:
[auth.log] → [Universal Forwarder] → [splunk_siem:9997] → [index: ssh_logs]
```

**Descripción del flujo:**

1. El servidor SSH genera eventos de autenticación en `/var/log/auth.log`
2. El Splunk Universal Forwarder monitorea el archivo y envía los eventos por TCP al puerto 9997
3. Splunk indexa los eventos en el índice `ssh_logs` con sourcetype `linux_secure`
4. El analista ejecuta queries SPL para detectar patrones de ataque

---

## Requisitos previos

- **Sistema operativo:** Kali Linux (recomendado) o cualquier distribución Linux con Docker
- **RAM mínima:** 6 GB (4 GB para Splunk + 2 GB para el sistema)
- **Espacio en disco:** 5 GB libres mínimo
- **Software requerido:**

```bash
# Verificar Docker
docker version

# Verificar Docker Compose
docker compose version

# Verificar Hydra
hydra -h | head -3
```

**Instalación de dependencias en Kali:**

```bash
sudo apt-get update
sudo apt-get install -y docker.io docker-compose hydra
sudo systemctl start docker
sudo systemctl enable docker
```

---

## Estructura del repositorio

```
brute-force-lab/
├── assets/                     # Screenshots del laboratorio
├── docker-compose.yml          # Orquestación de servicios
├── wordlist.txt                # Diccionario de contraseñas para el ataque
├── victima/
│   ├── Dockerfile              # Imagen con SSH + Universal Forwarder
│   ├── entrypoint.sh           # Script de arranque del contenedor
│   └── inputs.conf             # Configuración del forwarder
├── splunk/
│   ├── inputs.conf             # Receptor TCP 9997
│   ├── indexes.conf            # Definición del índice ssh_logs
│   ├── props.conf              # Parseo del sourcetype linux_secure
│   └── transforms.conf         # Enrutamiento al índice ssh_logs
└── scripts/
    └── configure-splunk.sh     # Script de configuración post-arranque
```

---

## Despliegue de la infraestructura

### Paso 1 — Clonar el repositorio

```bash
git clone https://github.com/rennyjrt/brute-force-lab.git
cd brute-force-lab
```

### Paso 2 — Configurar DNS de Docker

Este paso es necesario para que los contenedores puedan resolver dependencias durante el build:

```bash
sudo nano /etc/docker/daemon.json
```

Agregar el siguiente contenido:

```json
{
  "dns": ["8.8.8.8", "8.8.4.4"]
}
```

Reiniciar Docker:

```bash
sudo systemctl restart docker
```

### Paso 3 — Levantar los contenedores

```bash
docker compose up --build
```

> 💡 La primera vez puede tardar **5-10 minutos** ya que descarga las imágenes base y el Universal Forwarder (~500 MB). Splunk tarda aproximadamente 2-3 minutos en inicializarse completamente.

Esperar hasta ver los siguientes mensajes en el output:

```
splunk_siem   | Ansible playbook complete, will begin streaming splunkd_stderr.log
servidor_ssh  | [*] Contenedor víctima listo.
servidor_ssh  | [*] SSH escuchando en puerto 22
servidor_ssh  | [*] Forwarder enviando logs a splunk_siem:9997
```

### Paso 4 — Verificar el estado de los contenedores

```bash
docker compose ps
```

![docker compose ps](assets/01-docker-compose-ps.png)

### Paso 5 — Configurar Splunk

Una vez que `splunk_siem` aparece como `healthy`, ejecutar el script de configuración:

```bash
bash scripts/configure-splunk.sh
```

Este script realiza las siguientes acciones:
- Crea el índice `ssh_logs`
- Habilita el receiver en el puerto 9997
- Copia `props.conf` y `transforms.conf` al contenedor
- Reinicia Splunk para aplicar los cambios

> ⚠️ Si el restart falla, ejecutar manualmente: `docker restart splunk_siem`

### Paso 6 — Verificar el pipeline

```bash
# Conectarse al servidor SSH para generar un evento de prueba
ssh victima@localhost -p 2222
# Contraseña: password123
# Luego: exit
```

```bash
# Verificar que el log fue generado
docker exec -it servidor_ssh cat /var/log/auth.log
```

![log generado](assets/02-auth-log-pipeline.png) 

```bash
# Verificar que el forwarder está activo
docker exec -it servidor_ssh /opt/splunkforwarder/bin/splunk list forward-server \
  -auth admin:CiberDefensa2026!
```

Resultado esperado del forwarder:

```
Active forwards:
        splunk_siem:9997
Configured but inactive forwards:
        None
```

Acceder a Splunk Web UI en `http://localhost:8000` con:
- **Usuario:** `admin`
- **Contraseña:** `CiberDefensa2026!`

Ejecutar en Search & Reporting:

```spl
index=ssh_logs sourcetype=linux_secure | head 10
```

Si aparecen eventos, el pipeline está funcionando correctamente ✅

---

## Ejecución del ataque

### Crear la wordlist

El repositorio incluye una wordlist básica en `wordlist.txt`. Se puede usar cualquier diccionario personalizado:

```
123456
password
admin
root
test
letmein
qwerty
abc123
welcome
password123
victima
...
```

### Lanzar el ataque con Hydra

```bash
hydra -l victima -P ~/Desktop/brute-force-lab/wordlist.txt -t 4 ssh://localhost:2222
```

**Parámetros:**

| Parámetro | Descripción |
|---|---|
| `-l victima` | Usuario objetivo |
| `-P wordlist.txt` | Diccionario de contraseñas |
| `-t 4` | Número de hilos paralelos |
| `ssh://localhost:2222` | Maquina y puerto SSH del objetivo |

**Output esperado:**

![Ataque con Hydra](assets/03-hydra-attack.png)

### Monitorear el ataque en tiempo real

En una segunda terminal, ejecutar:

```bash
docker exec -it servidor_ssh tail -f /var/log/auth.log
```

![Logs de autenticacion de ataque](assets/04-auth-log-attack.png)

---

## Detección en Splunk

Acceder a `http://localhost:8000` → **Search & Reporting** → seleccionar **All time** como rango temporal.

### Query 1 — Visualizar todos los eventos del ataque

```spl
index=ssh_logs sourcetype=linux_secure
| head 50
```

![Query 1](assets/05-splunk-query1.png)

Muestra todos los eventos SSH indexados incluyendo intentos fallidos, conexiones cerradas y logins exitosos.

### Query 2 — Contar intentos fallidos por IP atacante

```spl
index=ssh_logs sourcetype=linux_secure "Failed password"
| rex "from (?P<src_ip>[\d.]+) port"
| stats count as intentos by src_ip
| sort -intentos
```

**Resultado:**

![Query 2](assets/06-splunk-query2.png)

Una IP con 18 intentos fallidos es una señal clara de fuerza bruta.

### Query 3 — Detección de fuerza bruta (umbral temporal)

```spl
index=ssh_logs sourcetype=linux_secure "Failed password"
| rex "from (?P<src_ip>[\d.]+) port"
| bucket _time span=1m
| stats count as intentos by _time src_ip
| where intentos > 5
| sort -intentos
```

**Resultado:**

![Query 3](assets/07-splunk-query3.png)

**Varios intentos fallidos en 1 minuto** desde la misma IP → ataque de fuerza bruta confirmado.

### Query 4 — Detectar credencial comprometida

```spl
index=ssh_logs sourcetype=linux_secure "Accepted password"
| rex "for (?P<user>\w+) from (?P<src_ip>[\d.]+)"
| table _time user src_ip
```

**Resultado:**

![Query 4](assets/08-splunk-query4.png)

Un login exitoso desde la misma IP que realizó los intentos fallidos confirma que la credencial fue comprometida.

### Query 5 — Correlación completa del ataque

```spl
index=ssh_logs sourcetype=linux_secure
| rex "from (?P<src_ip>[\d.]+) port"
| eval resultado=if(match(_raw,"Accepted password"),"exitoso","fallido")
| stats count as total,
        sum(eval(if(resultado="fallido",1,0))) as fallidos,
        sum(eval(if(resultado="exitoso",1,0))) as exitosos
  by src_ip
| where fallidos > 5
| eval estado=if(exitosos > 0, "⚠️ CREDENCIAL COMPROMETIDA", "🔴 ATAQUE EN CURSO")
| table src_ip fallidos exitosos estado
```

**Resultado:**

![Query 5](assets/09-splunk-correlation.png)

---

## Conclusiones

La implementacion de este laboratorio demostró el ciclo completo de un ataque de fuerza bruta SSH y su detección con Splunk:

**Desde la perspectiva del atacante:**
- Hydra logró crackear la contraseña `password123` en aproximadamente 17 segundos usando una wordlist de 19 entradas y 4 hilos paralelos, evidenciando la debilidad de contraseñas simples.

**Desde la perspectiva del defensor:**
- Splunk capturó el 100% de los eventos gracias al pipeline Universal Forwarder → TCP 9997 → índice `ssh_logs`.
- Las queries SPL permitieron identificar: la IP atacante, el volumen de intentos, el timestamp exacto del ataque y la credencial comprometida.
- El umbral de **más de 5 intentos fallidos por minuto** desde la misma IP es una regla de detección efectiva para este tipo de ataque.

**Indicadores de compromiso (IoC) identificados:**

| IoC | Valor |
|---|---|
| IP atacante | 172.18.0.1 |
| Usuario objetivo | victima |
| Contraseña comprometida | password123 |
| Timestamp del ataque | 2026-04-29 01:57:00 |
| Intentos fallidos | 18 |
| Logins exitosos post-ataque | 4 |

**Recomendaciones de mitigación:**
- Deshabilitar autenticación por contraseña en SSH (usar solo claves públicas)
- Implementar `fail2ban` para bloquear IPs con múltiples intentos fallidos
- Configurar alertas automáticas en Splunk basadas en la Query 3
- Usar contraseñas de al menos 16 caracteres con complejidad alta

---

## Recursos adicionales

- [Documentación oficial de Splunk SPL](https://docs.splunk.com/Documentation/Splunk/latest/SearchReference)
- [Hydra - THC](https://github.com/vanhauser-thc/thc-hydra)
- [Splunk Universal Forwarder](https://docs.splunk.com/Documentation/Forwarder)
- [MITRE ATT&CK - T1110 Brute Force](https://attack.mitre.org/techniques/T1110/)

---

Si te sirvio, deja tu 🌟 en el repo.. Gracias ✌️
