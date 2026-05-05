FROM debian:bullseye-slim

# ── Fix repositorios GPG ────────────────────────────────────────────────────
RUN echo 'Acquire::AllowInsecureRepositories "true";' > /etc/apt/apt.conf.d/99insecure && \
    echo 'Acquire::AllowDowngradeToInsecureRepositories "true";' >> /etc/apt/apt.conf.d/99insecure && \
    echo 'APT::Get::AllowUnauthenticated "true";' >> /etc/apt/apt.conf.d/99insecure

# ── Variables ───────────────────────────────────────────────────────────────
ARG SPLUNK_FORWARDER_URL=https://download.splunk.com/products/universalforwarder/releases/9.2.1/linux/splunkforwarder-9.2.1-78803f08aabb-Linux-x86_64.tgz
ARG SPLUNK_HOME=/opt/splunkforwarder

# ── Dependencias ────────────────────────────────────────────────────────────
RUN apt-get update --allow-insecure-repositories && \
    DEBIAN_FRONTEND=noninteractive apt-get install -y --allow-unauthenticated \
    openssh-server \
    wget \
    curl \
    procps \
    inetutils-syslogd \
    && rm -rf /var/lib/apt/lists/*

# ── Configuración de syslog ─────────────────────────────────────────────────
RUN echo "auth.* /var/log/auth.log" > /etc/syslog.conf && \
    echo "authpriv.* /var/log/auth.log" >> /etc/syslog.conf

# ── Preparar directorios y logs ─────────────────────────────────────────────
RUN mkdir -p /var/run/sshd /var/log && \
    touch /var/log/auth.log && \
    chmod 666 /var/log/auth.log

# ── Usuario víctima (contraseña débil intencional para el lab) ──────────────
RUN useradd -m -s /bin/bash victima && \
    echo "victima:password123" | chpasswd

# ── Configuración SSH ───────────────────────────────────────────────────────
RUN sed -i 's/#PermitRootLogin prohibit-password/PermitRootLogin yes/' /etc/ssh/sshd_config && \
    sed -i 's/#PasswordAuthentication yes/PasswordAuthentication yes/' /etc/ssh/sshd_config && \
    sed -i 's/PasswordAuthentication no/PasswordAuthentication yes/' /etc/ssh/sshd_config && \
    echo "SyslogFacility AUTH" >> /etc/ssh/sshd_config && \
    echo "LogLevel VERBOSE" >> /etc/ssh/sshd_config

# ── Instalación Universal Forwarder ─────────────────────────────────────────
RUN wget -q $SPLUNK_FORWARDER_URL -O /tmp/splunkforwarder.tgz && \
    tar -xzf /tmp/splunkforwarder.tgz -C /opt && \
    rm /tmp/splunkforwarder.tgz

RUN $SPLUNK_HOME/bin/splunk start --accept-license --answer-yes --no-prompt \
    --seed-passwd CiberDefensa2026! && \
    $SPLUNK_HOME/bin/splunk stop

RUN $SPLUNK_HOME/bin/splunk add forward-server splunk_siem:9997 \
    -auth admin:CiberDefensa2026!

# ── Copiar configuraciones ──────────────────────────────────────────────────
COPY inputs.conf $SPLUNK_HOME/etc/system/local/inputs.conf
COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

EXPOSE 22
ENTRYPOINT ["/entrypoint.sh"]
