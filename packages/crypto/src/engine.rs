use base64::{engine::general_purpose::STANDARD, Engine as _};
use openmls::prelude::{tls_codec::Deserialize as _, tls_codec::Serialize as _, *};
use openmls_basic_credential::SignatureKeyPair;
use openmls_rust_crypto::OpenMlsRustCrypto;
use serde::{Deserialize, Serialize};
use serde_json::{json, Value};
use sha2::{Digest, Sha512};

const CIPHERSUITE: Ciphersuite = Ciphersuite::MLS_128_DHKEMX25519_AES128GCM_SHA256_Ed25519;
/// Ciphertext sizes are rounded up to a multiple of this.
const PADDING: usize = 256;
const MAX_KEY_PACKAGES: usize = 100;

/// Error codes only: no message ever carries content or key material.
#[derive(Debug, PartialEq, Eq)]
pub struct MlsError(pub &'static str);

trait Code<T> {
    fn code(self, code: &'static str) -> Result<T, MlsError>;
}

impl<T, E> Code<T> for Result<T, E> {
    fn code(self, code: &'static str) -> Result<T, MlsError> {
        self.map_err(|_| MlsError(code))
    }
}

#[derive(Serialize, Deserialize)]
struct State {
    version: u8,
    identity: String,
    signature_key: String,
    entries: Vec<(String, String)>,
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct Contact {
    identity: String,
    signature_key: String,
    data: String,
}

#[derive(Deserialize)]
#[serde(tag = "op", rename_all = "camelCase", rename_all_fields = "camelCase")]
enum Request {
    Init {
        identity: String,
    },
    KeyPackages {
        state: String,
        count: usize,
        last_resort: bool,
    },
    CreateGroup {
        state: String,
        group_id: String,
    },
    Add {
        state: String,
        group_id: String,
        contacts: Vec<Contact>,
    },
    Remove {
        state: String,
        group_id: String,
        identities: Vec<String>,
    },
    /// Applies or drops the pending change, once the server has ordered it.
    Commit {
        state: String,
        group_id: String,
        accepted: bool,
    },
    Join {
        state: String,
        welcome: String,
    },
    Encrypt {
        state: String,
        group_id: String,
        plaintext: String,
    },
    Process {
        state: String,
        group_id: String,
        message: String,
    },
    /// Drops a group that the server did not accept.
    ForgetGroup {
        state: String,
        group_id: String,
    },
    Members {
        state: String,
        group_id: String,
    },
}

struct Device {
    provider: OpenMlsRustCrypto,
    identity: String,
    signer: SignatureKeyPair,
}

fn decode(value: &str) -> Result<Vec<u8>, MlsError> {
    STANDARD.decode(value).code("bad_encoding")
}

fn encode(value: impl AsRef<[u8]>) -> String {
    STANDARD.encode(value)
}

impl Device {
    fn new(identity: String) -> Result<Self, MlsError> {
        if identity.is_empty() || identity.len() > 128 {
            return Err(MlsError("bad_identity"));
        }
        let provider = OpenMlsRustCrypto::default();
        let signer = SignatureKeyPair::new(CIPHERSUITE.signature_algorithm()).code("crypto")?;
        signer.store(provider.storage()).code("storage")?;
        Ok(Self {
            provider,
            identity,
            signer,
        })
    }

    fn open(state: &str) -> Result<Self, MlsError> {
        let state: State = serde_json::from_slice(&decode(state)?).code("bad_state")?;
        if state.version != 1 {
            return Err(MlsError("bad_state"));
        }
        let provider = OpenMlsRustCrypto::default();
        {
            let mut values = provider.storage().values.write().code("storage")?;
            for (key, value) in &state.entries {
                values.insert(decode(key)?, decode(value)?);
            }
        }
        let signer = SignatureKeyPair::read(
            provider.storage(),
            &decode(&state.signature_key)?,
            CIPHERSUITE.signature_algorithm(),
        )
        .ok_or(MlsError("bad_state"))?;
        Ok(Self {
            provider,
            identity: state.identity,
            signer,
        })
    }

    fn save(&self) -> Result<String, MlsError> {
        let values = self.provider.storage().values.read().code("storage")?;
        let state = State {
            version: 1,
            identity: self.identity.clone(),
            signature_key: encode(self.signer.public()),
            entries: values.iter().map(|(k, v)| (encode(k), encode(v))).collect(),
        };
        Ok(encode(serde_json::to_vec(&state).code("storage")?))
    }

    fn credential(&self) -> CredentialWithKey {
        CredentialWithKey {
            credential: BasicCredential::new(self.identity.clone().into_bytes()).into(),
            signature_key: self.signer.public().into(),
        }
    }

    fn key_package(&self, last_resort: bool) -> Result<String, MlsError> {
        let mut builder = KeyPackage::builder();
        if last_resort {
            builder = builder.mark_as_last_resort();
        }
        let bundle = builder
            .build(CIPHERSUITE, &self.provider, &self.signer, self.credential())
            .code("crypto")?;
        Ok(encode(
            bundle
                .key_package()
                .tls_serialize_detached()
                .code("crypto")?,
        ))
    }

    fn group(&self, group_id: &str) -> Result<MlsGroup, MlsError> {
        let id = GroupId::from_slice(&decode(group_id)?);
        MlsGroup::load(self.provider.storage(), &id)
            .code("storage")?
            .ok_or(MlsError("unknown_group"))
    }

    /// Checks a fetched key package: signed, and by the key the directory announced.
    fn verified(&self, contact: &Contact) -> Result<KeyPackage, MlsError> {
        let bytes = decode(&contact.data)?;
        let package = KeyPackageIn::tls_deserialize_exact(&bytes)
            .code("bad_key_package")?
            .validate(self.provider.crypto(), ProtocolVersion::Mls10)
            .code("bad_key_package")?;
        if package.ciphersuite() != CIPHERSUITE {
            return Err(MlsError("bad_key_package"));
        }
        let leaf = package.leaf_node();
        if leaf.credential().serialized_content() != contact.identity.as_bytes()
            || leaf.signature_key().as_slice() != decode(&contact.signature_key)?
        {
            return Err(MlsError("identity_mismatch"));
        }
        Ok(package)
    }
}

fn join_config() -> MlsGroupJoinConfig {
    MlsGroupJoinConfig::builder()
        .padding_size(PADDING)
        .use_ratchet_tree_extension(true)
        .build()
}

fn members(group: &MlsGroup) -> Vec<(String, Vec<u8>)> {
    let mut list: Vec<_> = group
        .members()
        .map(|m| {
            let identity = String::from_utf8_lossy(m.credential.serialized_content()).into_owned();
            (identity, m.signature_key)
        })
        .collect();
    list.sort();
    list
}

/// Sixty digits over every member's identity and key: two people who read the
/// same number share the same keys, with no one in between.
fn safety_number(members: &[(String, Vec<u8>)]) -> String {
    let mut hash = Sha512::new();
    hash.update(b"gudvib-safety-number-v1");
    for (identity, key) in members {
        for part in [identity.as_bytes(), key] {
            hash.update((part.len() as u32).to_be_bytes());
            hash.update(part);
        }
    }
    hash.finalize()
        .as_chunks::<5>()
        .0
        .iter()
        .take(12)
        .map(|chunk| {
            let value = chunk.iter().fold(0u64, |acc, b| (acc << 8) | u64::from(*b));
            format!("{:05}", value % 100_000)
        })
        .collect()
}

fn describe(group: &MlsGroup) -> Value {
    let list = members(group);
    json!({
        "epoch": group.epoch().as_u64(),
        "safetyNumber": safety_number(&list),
        "members": list.iter()
            .map(|(identity, key)| json!({"identity": identity, "signatureKey": encode(key)}))
            .collect::<Vec<_>>(),
    })
}

fn serialize(message: MlsMessageOut) -> Result<String, MlsError> {
    Ok(encode(message.tls_serialize_detached().code("crypto")?))
}

fn run(request: Request) -> Result<(Device, Value), MlsError> {
    Ok(match request {
        Request::Init { identity } => {
            let device = Device::new(identity)?;
            let key = encode(device.signer.public());
            (device, json!({ "signatureKey": key }))
        }
        Request::KeyPackages {
            state,
            count,
            last_resort,
        } => {
            let device = Device::open(&state)?;
            if count > MAX_KEY_PACKAGES {
                return Err(MlsError("too_many"));
            }
            let packages = (0..count)
                .map(|_| device.key_package(false))
                .collect::<Result<Vec<_>, _>>()?;
            let fallback = last_resort.then(|| device.key_package(true)).transpose()?;
            let key = encode(device.signer.public());
            let result =
                json!({ "signatureKey": key, "keyPackages": packages, "lastResort": fallback });
            (device, result)
        }
        Request::CreateGroup { state, group_id } => {
            let device = Device::open(&state)?;
            if device.group(&group_id).is_ok() {
                return Err(MlsError("group_exists"));
            }
            let group = MlsGroup::builder()
                .with_group_id(GroupId::from_slice(&decode(&group_id)?))
                .ciphersuite(CIPHERSUITE)
                .padding_size(PADDING)
                .use_ratchet_tree_extension(true)
                .build(&device.provider, &device.signer, device.credential())
                .code("crypto")?;
            let result = describe(&group);
            (device, result)
        }
        Request::Add {
            state,
            group_id,
            contacts,
        } => {
            let device = Device::open(&state)?;
            let packages = contacts
                .iter()
                .map(|c| device.verified(c))
                .collect::<Result<Vec<_>, _>>()?;
            let (commit, welcome, _) = device
                .group(&group_id)?
                .add_members(&device.provider, &device.signer, &packages)
                .code("cannot_add")?;
            let result = json!({ "commit": serialize(commit)?, "welcome": serialize(welcome)? });
            (device, result)
        }
        Request::Remove {
            state,
            group_id,
            identities,
        } => {
            let device = Device::open(&state)?;
            let mut group = device.group(&group_id)?;
            let leaves: Vec<_> = group
                .members()
                .filter(|m| {
                    identities
                        .iter()
                        .any(|i| i.as_bytes() == m.credential.serialized_content())
                })
                .map(|m| m.index)
                .collect();
            if leaves.is_empty() {
                return Err(MlsError("not_a_member"));
            }
            let (commit, _, _) = group
                .remove_members(&device.provider, &device.signer, &leaves)
                .code("cannot_remove")?;
            let result = json!({ "commit": serialize(commit)? });
            (device, result)
        }
        Request::Commit {
            state,
            group_id,
            accepted,
        } => {
            let device = Device::open(&state)?;
            let mut group = device.group(&group_id)?;
            if accepted {
                group
                    .merge_pending_commit(&device.provider)
                    .code("no_pending_commit")?;
            } else {
                group
                    .clear_pending_commit(device.provider.storage())
                    .code("storage")?;
            }
            let result = describe(&group);
            (device, result)
        }
        Request::Join { state, welcome } => {
            let device = Device::open(&state)?;
            let message =
                MlsMessageIn::tls_deserialize_exact(decode(&welcome)?).code("bad_message")?;
            let MlsMessageBodyIn::Welcome(welcome) = message.extract() else {
                return Err(MlsError("bad_message"));
            };
            let group =
                StagedWelcome::new_from_welcome(&device.provider, &join_config(), welcome, None)
                    .code("cannot_join")?
                    .into_group(&device.provider)
                    .code("cannot_join")?;
            let mut result = describe(&group);
            result["groupId"] = json!(encode(group.group_id().as_slice()));
            (device, result)
        }
        Request::Encrypt {
            state,
            group_id,
            plaintext,
        } => {
            let device = Device::open(&state)?;
            let message = device
                .group(&group_id)?
                .create_message(&device.provider, &device.signer, &decode(&plaintext)?)
                .code("cannot_encrypt")?;
            let result = json!({ "message": serialize(message)? });
            (device, result)
        }
        Request::Process {
            state,
            group_id,
            message,
        } => {
            let device = Device::open(&state)?;
            let mut group = device.group(&group_id)?;
            let message = MlsMessageIn::tls_deserialize_exact(decode(&message)?)
                .code("bad_message")?
                .try_into_protocol_message()
                .code("bad_message")?;
            let processed = group
                .process_message(&device.provider, message)
                .code("cannot_process")?;
            let sender =
                String::from_utf8_lossy(processed.credential().serialized_content()).into_owned();
            let result = match processed.into_content() {
                ProcessedMessageContent::ApplicationMessage(application) => json!({
                    "kind": "message",
                    "sender": sender,
                    "plaintext": encode(application.into_bytes()),
                }),
                ProcessedMessageContent::StagedCommitMessage(commit) => {
                    group
                        .merge_staged_commit(&device.provider, *commit)
                        .code("cannot_process")?;
                    let mut result = describe(&group);
                    result["kind"] = json!("commit");
                    result["sender"] = json!(sender);
                    // False once this device has been removed.
                    result["active"] = json!(group.is_active());
                    result
                }
                // The app never sends standalone proposals.
                _ => return Err(MlsError("unsupported_message")),
            };
            (device, result)
        }
        Request::ForgetGroup { state, group_id } => {
            let device = Device::open(&state)?;
            device
                .group(&group_id)?
                .delete(device.provider.storage())
                .code("storage")?;
            (device, json!({}))
        }
        Request::Members { state, group_id } => {
            let device = Device::open(&state)?;
            let result = describe(&device.group(&group_id)?);
            (device, result)
        }
    })
}

/// Answers one JSON request.
pub fn handle(request: &[u8]) -> Vec<u8> {
    let outcome = serde_json::from_slice(request)
        .code("bad_request")
        .and_then(run)
        .and_then(|(device, result)| {
            Ok(json!({ "ok": true, "state": device.save()?, "result": result }))
        });
    let response = match outcome {
        Ok(response) => response,
        Err(MlsError(code)) => json!({ "ok": false, "error": code }),
    };
    response.to_string().into_bytes()
}
