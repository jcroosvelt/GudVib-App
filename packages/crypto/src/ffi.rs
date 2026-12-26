//! JSON in, JSON out, over two C functions.

use std::panic::{catch_unwind, AssertUnwindSafe};

/// # Safety
/// `input` must point to `len` readable bytes and `out_len` must be writable.
/// The result is released with [`gudvib_crypto_free`].
#[no_mangle]
pub unsafe extern "C" fn gudvib_crypto_call(
    input: *const u8,
    len: usize,
    out_len: *mut usize,
) -> *mut u8 {
    let request = std::slice::from_raw_parts(input, len);
    let response = catch_unwind(AssertUnwindSafe(|| crate::handle(request)))
        .unwrap_or_else(|_| br#"{"ok":false,"error":"internal"}"#.to_vec())
        .into_boxed_slice();
    *out_len = response.len();
    Box::into_raw(response) as *mut u8
}

/// # Safety
/// `pointer` and `len` must come from [`gudvib_crypto_call`], used once.
#[no_mangle]
pub unsafe extern "C" fn gudvib_crypto_free(pointer: *mut u8, len: usize) {
    drop(Box::from_raw(std::ptr::slice_from_raw_parts_mut(
        pointer, len,
    )));
}
