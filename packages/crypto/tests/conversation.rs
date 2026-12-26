//! Three devices exchanging real MLS messages through the public interface.

use base64::{engine::general_purpose::STANDARD, Engine as _};
use serde_json::{json, Value};

struct Device {
    identity: &'static str,
    state: String,
    key: Value,
}

fn call(request: Value) -> Value {
    serde_json::from_slice(&gudvib_crypto::handle(request.to_string().as_bytes())).unwrap()
}

impl Device {
    fn new(identity: &'static str) -> Self {
        let response = call(json!({"op": "init", "identity": identity}));
        Self {
            identity,
            state: response["state"].as_str().unwrap().into(),
            key: response["result"]["signatureKey"].clone(),
        }
    }

    /// Runs an operation and keeps the new state; `Err` leaves it unchanged.
    fn run(&mut self, mut request: Value) -> Result<Value, String> {
        request["state"] = json!(self.state);
        let response = call(request);
        if response["ok"] != true {
            return Err(response["error"].as_str().unwrap().into());
        }
        self.state = response["state"].as_str().unwrap().into();
        Ok(response["result"].clone())
    }

    fn contact(&mut self) -> Value {
        let result = self
            .run(json!({"op": "keyPackages", "count": 1, "lastResort": false}))
            .unwrap();
        json!({
            "identity": self.identity,
            "signatureKey": self.key,
            "data": result["keyPackages"][0],
        })
    }

    fn send(&mut self, group: &str, text: &str) -> Value {
        let result = self
            .run(json!({"op": "encrypt", "groupId": group, "plaintext": STANDARD.encode(text)}))
            .unwrap();
        result["message"].clone()
    }

    fn read(&mut self, group: &str, message: &Value) -> Result<String, String> {
        let result = self.run(json!({"op": "process", "groupId": group, "message": message}))?;
        let bytes = STANDARD
            .decode(result["plaintext"].as_str().unwrap())
            .unwrap();
        Ok(String::from_utf8(bytes).unwrap())
    }
}

#[test]
fn members_talk_and_a_removed_one_no_longer_reads() {
    let (mut alice, mut bob, mut carol) = (
        Device::new("u1:alice"),
        Device::new("u2:bob"),
        Device::new("u3:carol"),
    );
    let group = STANDARD.encode("chat-1");
    alice
        .run(json!({"op": "createGroup", "groupId": group}))
        .unwrap();

    let contacts = [bob.contact(), carol.contact()];
    let added = alice
        .run(json!({"op": "add", "groupId": group, "contacts": contacts}))
        .unwrap();
    let seen_by_alice = alice
        .run(json!({"op": "commit", "groupId": group, "accepted": true}))
        .unwrap();
    for device in [&mut bob, &mut carol] {
        let joined = device
            .run(json!({"op": "join", "welcome": added["welcome"]}))
            .unwrap();
        assert_eq!(joined["groupId"], json!(group));
        assert_eq!(joined["safetyNumber"], seen_by_alice["safetyNumber"]);
    }
    assert_eq!(seen_by_alice["safetyNumber"].as_str().unwrap().len(), 60);

    let hello = alice.send(&group, "Bonjour à tous");
    let wire = STANDARD.decode(hello.as_str().unwrap()).unwrap();
    assert!(!wire.windows(7).any(|w| w == b"Bonjour"));
    assert_eq!(bob.read(&group, &hello).unwrap(), "Bonjour à tous");
    assert_eq!(carol.read(&group, &hello).unwrap(), "Bonjour à tous");
    // A replayed message is refused.
    assert_eq!(bob.read(&group, &hello).unwrap_err(), "cannot_process");

    let removal = alice
        .run(json!({"op": "remove", "groupId": group, "identities": ["u3:carol"]}))
        .unwrap();
    alice
        .run(json!({"op": "commit", "groupId": group, "accepted": true}))
        .unwrap();
    for device in [&mut bob, &mut carol] {
        let result = device
            .run(json!({"op": "process", "groupId": group, "message": removal["commit"]}))
            .unwrap();
        assert_eq!(result["active"], json!(device.identity != "u3:carol"));
    }
    let secret = bob.send(&group, "Entre nous");
    assert_eq!(alice.read(&group, &secret).unwrap(), "Entre nous");
    assert!(carol.read(&group, &secret).is_err());
}

#[test]
fn a_substituted_key_is_refused() {
    let (mut alice, mut bob, mut mallory) = (
        Device::new("u1:alice"),
        Device::new("u2:bob"),
        Device::new("u2:bob"),
    );
    let group = STANDARD.encode("chat-2");
    alice
        .run(json!({"op": "createGroup", "groupId": group}))
        .unwrap();
    // A server hands out its own key package under Bob's announced key.
    let mut forged = mallory.contact();
    forged["signatureKey"] = bob.key.clone();
    let error = alice
        .run(json!({"op": "add", "groupId": group, "contacts": [forged]}))
        .unwrap_err();
    assert_eq!(error, "identity_mismatch");

    let mut tampered = bob.contact();
    let mut bytes = STANDARD.decode(tampered["data"].as_str().unwrap()).unwrap();
    let middle = bytes.len() / 2;
    bytes[middle] ^= 1;
    tampered["data"] = json!(STANDARD.encode(bytes));
    assert!(alice
        .run(json!({"op": "add", "groupId": group, "contacts": [tampered]}))
        .is_err());
}

#[test]
fn garbage_is_answered_with_a_code_and_nothing_else() {
    assert_eq!(call(json!({"op": "nope"}))["error"], "bad_request");
    assert_eq!(
        call(json!({"op": "members", "state": "!!", "groupId": ""}))["error"],
        "bad_encoding"
    );
}
