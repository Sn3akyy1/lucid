.pragma library

// Kept with the standalone app so installing it does not require a newer shell.
function key(text) {
    return String(text === undefined || text === null ? "" : text).toLowerCase()
        .normalize("NFKD").replace(/[\u0300-\u036f]/g, "")
        .replace(/ı/g, "i").replace(/ß/g, "ss");
}
