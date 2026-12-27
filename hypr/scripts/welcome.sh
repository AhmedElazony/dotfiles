#!/bin/bash
case "$1" in
    unlock) sleep 0.25 ;;
    login) sleep 2 ;;
    *) exit 2 ;;
esac

# The default output may take a few seconds to return after sleep or login.
for attempt in {1..40}; do
    wpctl get-volume @DEFAULT_AUDIO_SINK@ >/dev/null 2>&1 && break
    sleep 0.25
done

# The greeting should still be audible if the desktop shell is restarting.
for attempt in {1..12}; do
    qs ipc call welcome play 2>/dev/null && exit 0
    sleep 0.25
done
exec pw-play "$HOME/.config/quickshell/extras/welcome-computer-voice.mp3"
