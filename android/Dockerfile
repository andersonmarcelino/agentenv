# Android emulator image: budtmo/docker-android plus VirtualGL.
#
# The emulator draws into the container's virtual X display (Xvfb), which only has
# Mesa's software OpenGL (llvmpipe). With -gpu host the emulator would render with
# that, on the CPU. VirtualGL intercepts the emulator's OpenGL calls, renders them
# on the NVIDIA GPU through its EGL back end (no X server with a GPU needed) and
# copies the finished frames to the virtual display.
ARG ANDROID_IMAGE_TAG=emulator_14.0
FROM budtmo/docker-android:${ANDROID_IMAGE_TAG}

ARG VIRTUALGL_VERSION=3.1.5

USER root

RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates curl \
    && curl -fsSL -o /tmp/virtualgl.deb \
       "https://github.com/VirtualGL/virtualgl/releases/download/${VIRTUALGL_VERSION}/virtualgl_${VIRTUALGL_VERSION}_amd64.deb" \
    && apt-get install -y --no-install-recommends /tmp/virtualgl.deb \
    && rm -rf /tmp/virtualgl.deb /var/lib/apt/lists/*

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
