. ./config.sh

# docker build -{option} {name} {path}
docker build \
  --build-arg BASE_IMAGE=${BASE_IMAGE} \
  --build-arg PORT=${PORT} \
  --build-arg USERNAME=${HOST_USER} \
  --build-arg USER_UID=${HOST_UID} \
  --build-arg USER_GID=${HOST_GID} \
  --build-arg USER_GROUPS="${HOST_GROUPS}" \
  --build-arg AI_TOOLS_CACHEBUST="$(date +%s)" \
  -t ${IMAGE_NAME}:${IMAGE_TAG} .

