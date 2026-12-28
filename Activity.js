.pragma library

function time(s) {
    function two(n) { return String(n).padStart(2, "0"); }
    return (s >= 3600 ? Math.floor(s / 3600) + ":" : "") + two(Math.floor(s / 60) % 60) + ":" + two(s % 60);
}

function headphones(devices) {
    return (devices || []).filter(d => d && d.connected &&
        /headphones|headset|audio-card|earbuds/i.test(d.icon || "")).map(d => ({
            name: d.name || d.deviceName || "Bluetooth",
            charge: d.batteryAvailable && Number.isFinite(d.battery) && d.battery >= 0 && d.battery <= 1
                ? Math.round(d.battery * 100) + "%" : ""
        }));
}
