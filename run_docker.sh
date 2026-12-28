#!/usr/bin/env bash
set -e

. ./config.sh

# USE_GPU comes from config.sh; without it, start a CPU-only container.
GPU_ARGS=()
if [ "${USE_GPU}" = 1 ]; then
    GPU_ARGS=(--gpus all --env NVIDIA_DRIVER_CAPABILITIES=all)
fi

# Data disks chosen by config.sh, mounted at the same path.
DATA_VOLUME_ARGS=()
for v in ${DATA_VOLUMES}; do
    DATA_VOLUME_ARGS+=(-v "${v}:${v}")
done

# Container-specific SSH host keys, generated once and kept outside the image
# so the container's fingerprint survives rebuilds. They are mounted into
# /etc/ssh/host_keys and copied into /etc/ssh by the image's entrypoint.
HOST_KEY_DIR=${CUR_PATH}/ssh_host_keys
mkdir -p "${HOST_KEY_DIR}"
chmod 700 "${HOST_KEY_DIR}"
for type in rsa ecdsa ed25519; do
    key=${HOST_KEY_DIR}/ssh_host_${type}_key
    if [ ! -f "$key" ]; then
        echo "Generating ${type} host key for ${DOCKER_NAME}"
        ssh-keygen -q -t "$type" -N '' -C "${DOCKER_NAME}" -f "$key"
    fi
done

# docker run -v{volume} {host volume path}:/{docker volume path}
docker run -dit \
    --privileged \
    "${GPU_ARGS[@]}" \
    --name ${DOCKER_NAME} \
    -e TZ=Asia/Seoul \
    -v ${VOLUME_PATH}:/home/${HOST_USER}/${VOLUME_NAME} \
    -v ${HOME_PATH}/.ssh:/home/${HOST_USER}/.ssh \
    "${DATA_VOLUME_ARGS[@]}" \
    -v ${HOST_KEY_DIR}:/etc/ssh/host_keys:ro \
    -p ${PORT}:${PORT} \
    ${IMAGE_NAME}:${IMAGE_TAG}

