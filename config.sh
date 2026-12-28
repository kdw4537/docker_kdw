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
SSD_VOLUME="/raid"
