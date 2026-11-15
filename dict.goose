import std;

root struct dict<K, V> {
    count: i64 = 0,
    occupied: u8[>..] = [], // One bit per slot; zero means free.
    keys: K[>..] = [],
    vals: V[>..] = [],
}

fn dict_used<K, V>(d: dict<K, V>&, i: i64) -> bool {
    (d.occupied[i >> 3] & ((1 as u8) << (i & 7))) != 0
}

// The slot holding key, or else the unused slot where it goes, for a table
// that has one.
fn dict_slot<K, V>(d: dict<K, V>&, key: K, h: u64) -> i64 {
    let mask = d.keys.len - 1;
    var i = (h & (mask as u64)) as i64;
    loop {
        if !dict_used(d, i) { return i; }
        if d.keys[i] == key { return i; }
        i = (i + 1) & mask;
    }
}

// Room for one more entry: the table starts at 8 slots and doubles at 2/3
// load. With its two calls dict_grow stays a function of its own rather than
// being inlined into each caller, which keeps the callers small, and the
// stack top that resize fills through stays in a register there
// (docs/implementation.md §6.10).
fn dict_room<K, V>(d: dict<K, V>&) {
    if d.keys.len == 0 {
        dict_grow(d, 8);
    } else if (d.count + 1) * 3 > d.keys.len * 2 {
        dict_grow(d, d.keys.len * 2);
    }
}

// Grows the table to cap slots, a power of two above its length, in place:
// the new slots start unused, and every entry is re-placed by a walk over the
// old slots in cyclic order from just after an unused one. Each entry then
// lands within a run of slots that have all been walked already, so no
// entry yet to be moved ever lies on a moved entry's probe path.
fn dict_grow<K, V>(d: dict<K, V>&, cap: i64) {
    let old = d.keys.len;
    d.keys.resize(cap, default<K>());
    d.vals.resize(cap, default<V>());
    d.occupied.resize(cap >> 3, 0);
    if d.count == 0 { return; }
    let mask = cap - 1;
    var s = 0;
    while dict_used(d, s) { s += 1; }
    for k in 1..old {
        var p = s + k;
        if p >= old { p -= old; }
        if dict_used(d, p) {
            let key = d.keys[p];
            let val = d.vals[p];
            var q = (hash(key) & (mask as u64)) as i64;
            d.occupied[p >> 3] &= ~((1 as u8) << (p & 7));
            while dict_used(d, q) { q = (q + 1) & mask; }
            d.keys[q] = key;
            d.vals[q] = val;
            d.occupied[q >> 3] |= (1 as u8) << (q & 7);
        }
    }
}

// Sets key to val; true if the key was new. Like get_or_insert and update,
// it makes room for the key before the one walk that finds it or the unused
// slot where it goes.
fn insert<K, V>(d: dict<K, V>&, key: K, val: V) -> bool {
    dict_room(d);
    let h = key.hash();
    let i = dict_slot(d, key, h);
    if dict_used(d, i) {
        d.vals[i] = val;
        return false;
    }
    d.occupied[i >> 3] |= (1 as u8) << (i & 7);
    d.vals[i] = val;
    d.keys[i] = key;
    d.count += 1;
    return true;
}

// F(val&) on the value for key, inserted as v0 first if absent.
fn update<K, V, F>(d: dict<K, V>&, key: K, v0: V) {
    dict_room(d);
    let h = hash(key);
    let i = dict_slot(d, key, h);
    if !dict_used(d, i) {
        d.occupied[i >> 3] |= (1 as u8) << (i & 7);
        d.keys[i] = key;
        d.vals[i] = v0;
        d.count += 1;
    }
    F(&d.vals[i]);
}


// F(key, val&) for every entry, in no particular order.
// Values may be changed by F; inserting keys during iteration is unsupported.
fn each<K, V, F>(d: dict<K, V>&) {
    let end = d.occupied.len;
    var byte = 0;
    while byte < end {
        var bits: u64 = 0;
        if end - byte >= 8 {
            // std's little-endian word loader: eight bytes, one native load.
            bits = hash_le64(d.occupied, byte);
        } else {
            // Tables with 8, 16 or 32 slots have a partial bitmap word.
            for j in byte..end {
                bits |= (d.occupied[j] as u64) << ((j - byte) * 8);
            }
        }
        while bits != 0 {
            let i = byte * 8 + ctz(bits);
            bits &= bits - 1;
            F(d.keys[i], &d.vals[i]);
        }
        byte += 8;
    }
}
