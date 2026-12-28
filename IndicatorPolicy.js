.pragma library

function capsState(value) {
    // Missing, unsupported or uninitialized upstream data is unknown,
    // not equivalent to Caps Lock off.
    return value === 0 || value === 1 ? value : -1;
}

function announceCaps(previous, next, suppressed) {
    return !suppressed && capsState(previous) >= 0 &&
        capsState(next) >= 0 && previous !== next;
}

function kind(volume, lockMessage, notice, download, suppressed) {
    if (suppressed) return "";
    return volume ? "volume" : lockMessage ? "lock" :
        notice ? "notice" : download ? "download" : "";
}
