//! apps/server/src/space-config.ts: how the `config` column of space_entries stores a configuration.
//!
//! The column holds the JSON text the server made of the configuration, which the API, the live
//! updates and the snapshot embed as it is. SQLite keeps a BLOB exactly as given, also in a column
//! declared TEXT, so two forms live side by side in the column:
//!  - TEXT, the JSON itself: every entry written before 2026-12-02, and any whose packed form would
//!    not be shorter (a small configuration);
//!  - BLOB, the packed form (written since 2026-12-02, see pack_config): the UTF-8 bytes of the same
//!    text compressed without loss, to about 39 % on the entries sampled on 2026-12-02 [CALC].
//! Both are read and give back the same text. Existing rows are packed by the server's background
//! migration (SqliteStore::migrate_configs), and `polypack-server configs-unpack` undoes it for a
//! server from before this form.
use super::db::JsVal;
use super::error::{Result, StoreError};
use super::pieces::{crc32, frame_length};

/// space-config.ts: PACKED. The packed form: this tag byte, the length of the text in UTF-8 bytes
/// and their CRC-32 (little-endian Uint32s), one zstd frame.
const PACKED: u8 = 1;
/// Bytes of a packed value before its frame.
const PACKED_HEAD: usize = 9;
/// zstd's own default, as for pieces (pieces.rs).
const ZSTD_LEVEL: i32 = 3;
/// The most a packed value may unpack to, so that a damaged row cannot ask for the memory of the machine.
const UNPACKED_LIMIT: usize = 1 << 24;

/// space-config.ts: packConfig. The value to store for a configuration's JSON text: the packed form
/// when that is shorter, and the text itself when it is not. (A Rust string is always valid UTF-8,
/// so the source's check for lone surrogates has nothing to find here.) The frame is the one
/// zstdCompressSync writes at this level: one call of the same library on the whole input.
pub fn pack_config(text: &str) -> Result<JsVal> {
    let bytes = text.as_bytes();
    if bytes.is_empty() || bytes.len() > UNPACKED_LIMIT {
        return Ok(JsVal::Text(text.to_string()));
    }
    let frame = zstd::bulk::compress(bytes, ZSTD_LEVEL).map_err(|e| StoreError::Other(format!("zstd: {e}")))?;
    let length = PACKED_HEAD + frame.len();
    if length >= bytes.len() {
        return Ok(JsVal::Text(text.to_string()));
    }
    let mut packed = Vec::with_capacity(length);
    packed.push(PACKED);
    packed.extend_from_slice(&(bytes.len() as u32).to_le_bytes());
    packed.extend_from_slice(&crc32(bytes).to_le_bytes());
    packed.extend_from_slice(&frame);
    Ok(JsVal::Blob(packed))
}

/// space-config.ts: unpackConfig. The text of a packed value, read only when it is exactly that:
/// the tag, then one whole zstd frame and nothing else, which unpacks to the length and the CRC-32
/// written and to valid UTF-8. A value cut short or damaged on disk is refused.
pub fn unpack_config(bytes: &[u8]) -> Result<String> {
    let refuse = || StoreError::Range(format!("a stored configuration of {} bytes cannot be unpacked", bytes.len()));
    if bytes.len() <= PACKED_HEAD || bytes[0] != PACKED {
        return Err(refuse());
    }
    let word = |at: usize| u32::from_le_bytes(bytes[at..at + 4].try_into().expect("four bytes"));
    let length = word(1) as usize;
    if length == 0 || length > UNPACKED_LIMIT {
        return Err(refuse());
    }
    let frame = &bytes[PACKED_HEAD..];
    if frame_length(frame) != Some(frame.len()) {
        return Err(refuse());
    }
    // a frame that holds more than `length` does not fit, which is an error here
    let text = zstd::bulk::decompress(frame, length).map_err(|_| refuse())?;
    if text.len() != length || crc32(&text) != word(5) {
        return Err(refuse());
    }
    String::from_utf8(text).map_err(|_| refuse())
}

/// space-config.ts: readConfig. The JSON text held by a `config` value in either form.
pub fn read_config(value: &JsVal) -> Result<String> {
    match value {
        JsVal::Text(s) => Ok(s.clone()),
        JsVal::Blob(b) => unpack_config(b),
        other => Err(StoreError::Type(format!("unexpected stored configuration of type {}", other.type_of()))),
    }
}
