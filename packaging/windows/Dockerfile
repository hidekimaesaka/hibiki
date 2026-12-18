FROM debian:trixie-slim
RUN apt-get update && apt-get install -y --no-install-recommends \
    g++-mingw-w64-x86-64-posix wine64 nsis fonts-dejavu-core \
    xvfb xauth zstd file ca-certificates
WORKDIR /src
ENV PATH="/usr/lib/wine:${PATH}" WINEDEBUG=-all WINEPREFIX=/work/wine
