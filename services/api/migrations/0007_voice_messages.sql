-- Up Migration

-- A two minute voice note travels inside the encrypted message.
ALTER TABLE message_envelopes
  DROP CONSTRAINT message_envelopes_ciphertext_check,
  ADD CONSTRAINT message_envelopes_ciphertext_check
    CHECK (octet_length(ciphertext) BETWEEN 1 AND 524288);

-- Down Migration

DELETE FROM message_envelopes WHERE octet_length(ciphertext) > 65536;

ALTER TABLE message_envelopes
  DROP CONSTRAINT message_envelopes_ciphertext_check,
  ADD CONSTRAINT message_envelopes_ciphertext_check
    CHECK (octet_length(ciphertext) BETWEEN 1 AND 65536);
