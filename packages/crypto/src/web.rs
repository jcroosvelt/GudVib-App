//! The same JSON in, JSON out, for a browser.

use wasm_bindgen::prelude::wasm_bindgen;

#[wasm_bindgen]
pub fn gudvib_crypto_call(request: &[u8]) -> Vec<u8> {
    crate::handle(request)
}
