.pragma library

function duration(player) {
    if (!player) return 0;
    // Only raw MPRIS metadata uses microseconds.
    if (player.length > 0) return player.length;
    return Math.max(0, Number(player.metadata?.["mpris:length"]) || 0) / 1000000;
}

function skip(player, direction) {
    if (!player) return;
    if (direction < 0 && player.canGoPrevious) player.previous();
    else if (direction > 0 && player.canGoNext) player.next();
    else if (player.canSeek) {
        const target = Math.max(0, player.position + direction * 10);
        const length = duration(player);
        player.position = length > 0 ? Math.min(target, length) : target;
    }
}
