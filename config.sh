#!/bin/bash
set -e

if [ -n "$SUDO_USER" ]; then
    HOST_USER="$SUDO_USER"
else
    HOST_USER="$(id -un)"
fi

HOST_UID="$(id -u "$HOST_USER")"
HOST_GID="$(id -g "$HOST_USER")"
HOME_PATH=$(getent passwd "$HOST_USER" | cut -d: -f6)

echo "HOST_USER=${HOST_USER}"
echo "HOST_UID=${HOST_UID}"
echo "HOST_GID=${HOST_GID}"

# Host user's supplementary groups as name:gid. The image adds the container
# user to the same groups, so group-owned shared disks stay accessible.
HOST_GROUPS=""
for gid in $(id -G "$HOST_USER"); do
    [ "$gid" = "$HOST_GID" ] && continue
    name=$(getent group "$gid" | cut -d: -f1)
    HOST_GROUPS="${HOST_GROUPS:+$HOST_GROUPS }${name:-host_$gid}:$gid"
done
echo "HOST_GROUPS=${HOST_GROUPS}"

CUR_PATH=$(pwd)
VOLUME_NAME="workspace"
VOLUME_PATH=${CUR_PATH}/${VOLUME_NAME}

IMAGE_NAME="image_kdw"
IMAGE_TAG="ubuntu-22.04"
DOCKER_NAME="docker_kdw"
#CUDA_VER=11.8.0
#CUDA_VER=12.1.1
#CUDA_VER=12.2

# Use the CUDA base image and --gpus only when the host has the NVIDIA
# container runtime hook, which Docker needs to pass GPUs to a container.
if command -v nvidia-container-runtime-hook >/dev/null 2>&1; then
    USE_GPU=1
    BASE_IMAGE="nvidia/cuda:12.8.0-devel-ubuntu22.04"
else
    USE_GPU=0
    BASE_IMAGE="ubuntu:22.04"
fi
echo "USE_GPU=${USE_GPU}"
echo "BASE_IMAGE=${BASE_IMAGE}"

PORT=4537

# Extra data disks, mounted at the same path in the container. Only
# candidates that are mount points (or non-empty directories) on this host
# are used, so one list covers every server: e.g. /raid on one server,
# /data1 and /data2 on another.
DATA_VOLUME_CANDIDATES="/raid /data1 /data2"
DATA_VOLUMES=""
for v in $DATA_VOLUME_CANDIDATES; do
    if mountpoint -q "$v" 2>/dev/null || [ -n "$(ls -A "$v" 2>/dev/null | head -n 1)" ]; then
        DATA_VOLUMES="${DATA_VOLUMES:+$DATA_VOLUMES }$v"
    fi
done
echo "DATA_VOLUMES=${DATA_VOLUMES}"
