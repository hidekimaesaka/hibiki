FROM hibiki-builder:24.04
RUN apt-get update && apt-get install -y --no-install-recommends pulseaudio pulseaudio-utils xvfb xauth xdotool
