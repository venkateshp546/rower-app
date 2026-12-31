//! Decoder for FTMS Rower Data (characteristic 0x2AD1), shared by iOS and Android.

/// One notification. A value of -1 means the field was not in this packet.
#[repr(C)]
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct RowerSample {
    pub stroke_rate: f32,
    pub strokes: i32,
    pub distance_m: i32,
    pub pace_s: i32,
    pub power_w: i32,
    pub resistance: i32,
    pub kcal: i32,
    pub heart_rate: i32,
    pub elapsed_s: i32,
}

impl Default for RowerSample {
    fn default() -> Self {
        Self { stroke_rate: -1.0, strokes: -1, distance_m: -1, pace_s: -1, power_w: -1, resistance: -1, kcal: -1, heart_rate: -1, elapsed_s: -1 }
    }
}

struct Reader<'a>(&'a [u8]);

impl Reader<'_> {
    /// Little-endian unsigned integer of `n` bytes, or None if the packet is too short.
    fn uint(&mut self, n: usize) -> Option<i32> {
        if self.0.len() < n {
            self.0 = &[];
            return None;
        }
        let (head, tail) = self.0.split_at(n);
        self.0 = tail;
        Some(head.iter().rev().fold(0, |v, b| (v << 8) | *b as i32))
    }
    fn sint16(&mut self) -> Option<i32> {
        self.uint(2).map(|v| v as u16 as i16 as i32)
    }
}

pub fn parse(data: &[u8]) -> Option<RowerSample> {
    let mut r = Reader(data);
    let flags = r.uint(2)?;
    let has = |bit: u32| flags & (1 << bit) != 0;
    let mut s = RowerSample::default();
    // Bit 0 is inverted: 0 means stroke rate and stroke count are present.
    if !has(0) {
        if let Some(v) = r.uint(1) { s.stroke_rate = v as f32 / 2.0; }
        if let Some(v) = r.uint(2) { s.strokes = v; }
    }
    if has(1) { r.uint(1); }
    if has(2) { if let Some(v) = r.uint(3) { s.distance_m = v; } }
    if has(3) { if let Some(v) = r.uint(2) { if v != 0 && v != 0xffff { s.pace_s = v; } } }
    if has(4) { r.uint(2); }
    if has(5) { if let Some(v) = r.sint16() { s.power_w = v.max(0); } }
    if has(6) { r.sint16(); }
    if has(7) { if let Some(v) = r.sint16() { s.resistance = v.max(0); } }
    if has(8) {
        if let Some(v) = r.uint(2) { if v != 0xffff { s.kcal = v; } }
        r.uint(2);
        r.uint(1);
    }
    if has(9) { if let Some(v) = r.uint(1) { if v != 0 { s.heart_rate = v; } } }
    if has(10) { r.uint(1); }
    if has(11) { if let Some(v) = r.uint(2) { s.elapsed_s = v; } }
    Some(s)
}

/// # Safety
/// `data` must point to `len` readable bytes and `out` to a writable `RowerSample`.
#[no_mangle]
pub unsafe extern "C" fn rower_parse(data: *const u8, len: usize, out: *mut RowerSample) -> bool {
    if data.is_null() || out.is_null() {
        return false;
    }
    match parse(std::slice::from_raw_parts(data, len)) {
        Some(s) => {
            *out = s;
            true
        }
        None => false,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn decodes_rate_distance_pace_power() {
        // flags 0x002C: distance, pace, power. Rate 24 spm, 6 strokes, 30 m, 2:05 /500m, 110 W.
        let s = parse(&[0x2c, 0x00, 48, 6, 0, 30, 0, 0, 125, 0, 110, 0]).unwrap();
        assert_eq!((s.stroke_rate, s.strokes, s.distance_m, s.pace_s, s.power_w), (24.0, 6, 30, 125, 110));
        assert_eq!(s.kcal, -1);
    }

    #[test]
    fn more_data_packet_has_no_stroke_fields() {
        // flags 0x0901: more data, energy, elapsed time.
        let s = parse(&[0x01, 0x09, 12, 0, 0, 0, 0, 13, 0]).unwrap();
        assert_eq!((s.strokes, s.kcal, s.elapsed_s), (-1, 12, 13));
    }

    #[test]
    fn short_packet_does_not_panic() {
        assert!(parse(&[0x2c]).is_none());
        assert_eq!(parse(&[0x2c, 0x00, 48]).unwrap().distance_m, -1);
    }
}
