import { Identity } from "@semaphore-protocol/identity"

/**
 * A private student identity. Created locally, never sent to any server or
 * chain. The public commitment can be added to an eligibility group.
 */
export function createIdentity(): Identity {
  return new Identity()
}

/** Restore an identity from its serialized private key (base64/hex string). */
export function importIdentity(privateKey: string): Identity {
  return new Identity(privateKey)
}

/**
 * The public commitment of an identity. This is the only piece of a student's
 * identity that is ever shared: it is added to the institution's eligibility
 * group and, from that moment, is mixed with every other member's commitment.
 */
export function commitmentOf(identity: Identity): bigint {
  return identity.commitment
}
