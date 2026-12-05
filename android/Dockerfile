# Android emulator image: budtmo/docker-android plus VirtualGL.
#
# The emulator draws into the container's virtual X display (Xvfb), which only has
# Mesa's software OpenGL (llvmpipe). With -gpu host the emulator would render with
# that, on the CPU. VirtualGL intercepts the emulator's OpenGL calls, renders them
# on the NVIDIA GPU through its EGL back end (no X server with a GPU needed) and
# copies the finished frames to the virtual display.
ARG ANDROID_IMAGE_TAG=emulator_14.0

# glxfix (see glxfix.c), built on the same base so it links against the same glibc
FROM budtmo/docker-android:${ANDROID_IMAGE_TAG} AS glxfix
USER root
RUN apt-get update && apt-get install -y --no-install-recommends gcc libc6-dev
COPY glxfix.c /src/glxfix.c
RUN gcc -shared -fPIC -O2 -Wall -Wextra -Werror -o /src/libagentenv-glxfix.so /src/glxfix.c -ldl

FROM budtmo/docker-android:${ANDROID_IMAGE_TAG}

ARG VIRTUALGL_VERSION=3.1.5

USER root

RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates curl \
    && curl -fsSL -o /tmp/virtualgl.deb \
       "https://github.com/VirtualGL/virtualgl/releases/download/${VIRTUALGL_VERSION}/virtualgl_${VIRTUALGL_VERSION}_amd64.deb" \
    && apt-get install -y --no-install-recommends /tmp/virtualgl.deb \
    && rm -rf /tmp/virtualgl.deb /var/lib/apt/lists/*

# Register the NVIDIA driver with glvnd (EGL) and the Vulkan loader. The NVIDIA
# Container Toolkit mounts the driver's libraries (libEGL_nvidia, libGLX_nvidia) but
# not these JSON files, so without them only Mesa (llvmpipe) is found. On a host
# without an NVIDIA GPU the libraries are absent and both loaders skip these entries.
RUN mkdir -p /usr/share/glvnd/egl_vendor.d /usr/share/vulkan/icd.d \
    && printf '%s\n' '{"file_format_version":"1.0.0","ICD":{"library_path":"libEGL_nvidia.so.0"}}' \
       > /usr/share/glvnd/egl_vendor.d/10_nvidia.json \
    && printf '%s\n' '{"file_format_version":"1.0.0","ICD":{"library_path":"libGLX_nvidia.so.0","api_version":"1.3.242"}}' \
       > /usr/share/vulkan/icd.d/nvidia_icd.json

COPY --from=glxfix /src/libagentenv-glxfix.so /usr/local/lib/libagentenv-glxfix.so

# Put the wrapper in place of the emulator binary, wherever the image installed it,
# so every way of starting it (PATH or full path) goes through VirtualGL.
COPY emulator-vgl /usr/local/bin/emulator-vgl
RUN set -e; \
    real="$(readlink -f "$(command -v emulator)")"; \
    mv "$real" "$real.real"; \
    sed -i "s|@EMULATOR_REAL@|$real.real|" /usr/local/bin/emulator-vgl; \
    chmod 755 /usr/local/bin/emulator-vgl; \
    ln -s /usr/local/bin/emulator-vgl "$real"; \
    echo "emulator wrapped: $real -> /usr/local/bin/emulator-vgl -> $real.real"

# Back to the image's own user (the compose entrypoint runs as root anyway).
USER 1300:1301
