//! A narrow interface over OpenMLS. No cryptography is designed here.
//!
//! The engine keeps nothing between calls: each request carries the device
//! state and each success returns the new one. The state holds private keys,
//! so the caller must keep it in protected storage and save it **before**
//! using the result. A failed call changes nothing.

mod engine;
mod ffi;

pub use engine::{handle, MlsError};
