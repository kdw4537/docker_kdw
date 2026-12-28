# Dockerfile
ARG BASE_IMAGE
FROM ${BASE_IMAGE}

ARG USERNAME
ARG USER_UID
ARG USER_GID
ARG PORT

RUN test -n "$USERNAME" && test -n "$USER_UID" && test -n "$USER_GID"

# update package
RUN apt-get update -y
RUN apt-get install -y --no-install-recommends sudo

# adduser
RUN if ! getent group ${USER_GID} > /dev/null; then \
        groupadd -g ${USER_GID} ${USERNAME}; \
    fi && \
    if ! id -u ${USERNAME} > /dev/null 2>&1; then \
        useradd -m -u ${USER_UID} -g ${USER_GID} -s /bin/bash ${USERNAME}; \
    fi && \
    usermod -aG sudo ${USERNAME} && \
    echo "${USERNAME} ALL=(ALL) NOPASSWD:ALL" > /etc/sudoers.d/${USERNAME} && \
    chmod 0440 /etc/sudoers.d/${USERNAME}

# Environment Variables
ENV DEBIAN_FRONTEND=noninteractive
ENV LANG=C.UTF-8 LC_ALL=C.UTF-8

# Install package dependencies
RUN apt-get install -y --no-install-recommends \
        apt-transport-https \
        ca-certificates \
        dbus \
        fontconfig \
        gnupg \
        libasound2 \
        libfreetype6 \
        libglib2.0-0 \
        libnss3 \
        libsqlite3-0 \
        libx11-xcb1 \
        libxcb-glx0 \
        libxcb-xkb1 \
        libxcomposite1 \
        libxcursor1 \
        libxdamage1 \
        libxi6 \
        libxml2 \
        libxrandr2 \
        libxrender1 \
        libxtst6 \
        libxkbfile1 \
        openssh-client \
        wget \
        curl \
        ca-certificates \
        xcb \
        xkb-data \
        build-essential

# misc tool install
RUN apt-get install -y --no-install-recommends \
        nano \
        vim \
        tmux \
        git \
        libxrender-dev \
        bzip2 \
        libxext6 \
        libsm6 \
        mercurial \
        subversion \
    	cmake

## conda install
#RUN wget --quiet https://repo.anaconda.com/archive/Anaconda3-2023.07-1-Linux-x86_64.sh -O ~/anaconda.sh
#RUN /bin/bash ~/anaconda.sh -b -p /opt/conda
#RUN rm ~/anaconda.sh
#RUN ln -s /opt/conda/etc/profile.d/conda.sh /etc/profile.d/conda.sh
#RUN echo ". /opt/conda/etc/profile.d/conda.sh" >> ~/.bashrc
#RUN conda update -n base -c defaults conda

# Miniconda latest install
#RUN wget --quiet https://repo.anaconda.com/miniconda/Miniconda3-latest-Linux-x86_64.sh -O /tmp/miniconda.sh && \
#    /bin/bash /tmp/miniconda.sh -b -p /opt/conda && \
#    rm /tmp/miniconda.sh && \
#    /opt/conda/bin/conda clean -afy
#
#ENV PATH="/opt/conda/bin:${PATH}"
#
#RUN ln -s /opt/conda/etc/profile.d/conda.sh /etc/profile.d/conda.sh && \
#    echo ". /opt/conda/etc/profile.d/conda.sh" >> /etc/bash.bashrc

# Python (python3.11 alongside the system python3 for tools that need 3.11+,
# e.g. workspace init.sh, which looks for python3.11 when python3 is older)
RUN apt-get update && apt-get install -y --no-install-recommends \
    python3 \
    python3-pip \
    python3-dev \
    python3.11 \
    && rm -rf /var/lib/apt/lists/*

# update pip
RUN python3 -m pip install --upgrade pip

# prerequisites
RUN apt-get update && apt-get install -y --no-install-recommends \
    curl \
    ca-certificates \
    git \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /home/${USERNAME}/workspace

#sshd port setting
RUN apt-get update && apt-get install -y --no-install-recommends net-tools rsync ssh openssh-server && rm -rf /var/lib/apt/lists/*

RUN cat >> /etc/ssh/sshd_config <<EOF
PermitRootLogin yes
PasswordAuthentication yes
PubkeyAuthentication yes
AuthorizedKeysFile .ssh/authorized_keys
Port ${PORT}
EOF

RUN mkdir -p /run/sshd

# SSH host keys: run_docker.sh mounts the container's persistent host keys
# read-only into /etc/ssh/host_keys. A bind mount keeps the host's owner and
# mode, which sshd may reject, so the entrypoint copies them into /etc/ssh as
# root-only 0600. Keys baked into the image are removed; if no keys are
# mounted, the entrypoint generates container-local ones instead.
RUN rm -f /etc/ssh/ssh_host_*
RUN cat > /usr/local/bin/docker-entrypoint.sh <<'EOF'
#!/bin/sh
set -e
for key in /etc/ssh/host_keys/ssh_host_*_key; do
    [ -f "$key" ] || continue
    name=$(basename "$key")
    install -m 600 -o root -g root "$key" "/etc/ssh/$name"
    if [ -f "$key.pub" ]; then
        install -m 644 -o root -g root "$key.pub" "/etc/ssh/$name.pub"
    fi
done
for type in rsa ecdsa ed25519; do
    key=/etc/ssh/ssh_host_${type}_key
    [ -f "$key" ] || ssh-keygen -q -t "$type" -N '' -f "$key"
done
exec "$@"
EOF
RUN chmod 755 /usr/local/bin/docker-entrypoint.sh

# Host supplementary groups (name:gid pairs from config.sh). SSH logins take
# their groups from this image's /etc/group, so docker run --group-add is not
# enough; recreate the groups with the host's gids and add the user to them.
ARG USER_GROUPS
RUN for entry in ${USER_GROUPS}; do \
        name="${entry%%:*}"; gid="${entry##*:}"; \
        if ! getent group "$gid" > /dev/null; then \
            groupadd -g "$gid" "$name" 2>/dev/null || groupadd -g "$gid" "host_$gid"; \
        fi; \
        usermod -aG "$(getent group "$gid" | cut -d: -f1)" ${USERNAME}; \
    done

# --------------------------------------------------
# AI CLIs: Codex, Claude Code, Antigravity (agy)
# --------------------------------------------------
# Kept last so only these layers rebuild. build_docker.sh passes a new
# AI_TOOLS_CACHEBUST on every build; changing it invalidates the cache from
# here on, so each build installs the latest release of every CLI.
ARG AI_TOOLS_CACHEBUST
USER ${USERNAME}
WORKDIR /home/${USERNAME}

RUN echo "AI_TOOLS_CACHEBUST=${AI_TOOLS_CACHEBUST}" && \
    curl -fsSL https://chatgpt.com/codex/install.sh | sh -s -- --release latest
RUN curl -fsSL https://claude.ai/install.sh | bash -s latest
RUN curl -fsSL https://antigravity.google/cli/install.sh | bash

USER root
WORKDIR /home/${USERNAME}/workspace

EXPOSE ${PORT}

ENTRYPOINT ["/usr/local/bin/docker-entrypoint.sh"]
CMD ["/usr/sbin/sshd", "-D", "-e"]
