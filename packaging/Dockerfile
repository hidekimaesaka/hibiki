FROM ubuntu:24.04
ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates curl build-essential cmake ninja-build pkg-config \
    qt6-base-dev qt6-declarative-dev qt6-multimedia-dev qt6-image-formats-plugins libqt6svg6 qt6-wayland \
    qml6-module-qtquick qml6-module-qtquick-window qml6-module-qtquick-dialogs \
    qml6-module-qtqml-workerscript qml6-module-qtquick-controls qml6-module-qtquick-templates \
    qml6-module-qtquick-layouts qml6-module-qtqml-models qml6-module-qtqml qml6-module-qtcore \
    qml6-module-qt-labs-folderlistmodel \
    libasound2-dev libavformat-dev libavcodec-dev libswresample-dev libavutil-dev libtag1-dev \
    libsqlite3-dev ffmpeg squashfs-tools file desktop-file-utils libfuse2t64 libgl1-mesa-dri
WORKDIR /src
