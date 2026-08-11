import { TypedDataEncoder, recoverAddress } from "ethers"
import type { BigNumberish, SignatureLike, Signer } from "ethers"
import { keccak256, toBeHex, toUtf8Bytes } from "ethers"

/**
 * A privacy-preserving eligibility credential. It proves a student belongs to
 * an eligibility category WITHOUT containing name, student id, department,
 * phone or financial data.
 *
 * The only identity-derived value is `subjectCommitment`: the student's
 * Semaphore commitment. The same commitment is added to the institution's
 * eligibility group, so the credential and the anonymous claim are consistent
 * while never exposing the underlying identity.
 */
export type EligibilityCredential = {
  /** EIP-712 verifying contract / issuer address. */
  issuer: string
  /** Institution name, e.g. "IIT Guwahati". */
  institution: string
  /** Semaphore commitment of the student. */
  subjectCommitment: string
  /** Eligibility category, e.g. "EMERGENCY-AID-2026". */
  program: string
  /** Human-readable rule, e.g. "Emergency Student Assistance". */
  description: string
  /** Maximum grant in token units. */
  maxClaim: BigNumberish
  /** Academic year the credential is valid for. */
  academicYear: string
  /** Unix timestamp the credential expires. */
  validUntil: BigNumberish
  /** Issuer-side unique credential id (for audit, not on-chain). */
  credentialId: string
}

export const CREDENTIAL_DOMAIN = {
  name: "VeilAid Credential",
  version: "1",
} as const

const TYPES = {
  Credential: [
    { name: "issuer", type: "address" },
    { name: "institution", type: "string" },
    { name: "subjectCommitment", type: "uint256" },
    { name: "program", type: "string" },
    { name: "description", type: "string" },
    { name: "maxClaim", type: "uint256" },
    { name: "academicYear", type: "string" },
    { name: "validUntil", type: "uint256" },
    { name: "credentialId", type: "string" },
  ],
}

function toEip712Value(c: EligibilityCredential): Record<string, string> {
  return {
    issuer: c.issuer,
    institution: c.institution,
    subjectCommitment: BigInt(c.subjectCommitment).toString(),
    program: c.program,
    description: c.description,
    maxClaim: BigInt(c.maxClaim).toString(),
    academicYear: c.academicYear,
    validUntil: BigInt(c.validUntil).toString(),
    credentialId: c.credentialId,
  }
}

function buildDomain(issuer: string) {
  return { ...CREDENTIAL_DOMAIN, chainId: 1, verifyingContract: issuer }
}

export type SignedCredential = {
  credential: EligibilityCredential
  /** EIP-712 signature from the institution wallet. */
  signature: string
}

/**
 * The EIP-712 digest the issuer signs. The signed payload contains no PII;
 * anyone can verify the institution vouches for the given (commitment, program)
 * pair without learning who the commitment belongs to.
 */
export function credentialDigest(c: EligibilityCredential): string {
  return TypedDataEncoder.hash(buildDomain(c.issuer), TYPES, toEip712Value(c))
}

/** Issues a credential by EIP-712-signing it with the institution wallet. */
export async function issueCredential(issuerWallet: Signer, c: EligibilityCredential): Promise<SignedCredential> {
  const signature = await issuerWallet.signTypedData(buildDomain(c.issuer), TYPES, toEip712Value(c))
  return { credential: c, signature }
}

/** Recovers and compares the issuer of a signed credential. */
export function verifyCredential(signed: SignedCredential): { valid: boolean; issuer: string } {
  const recovered = recoverSigner(credentialDigest(signed.credential), signed.signature)
  return { valid: recovered.toLowerCase() === signed.credential.issuer.toLowerCase(), issuer: recovered }
}

/** Whether the credential is still within its validity window. */
export function isCredentialValid(signed: SignedCredential, now = Date.now() / 1000): boolean {
  return BigInt(signed.credential.validUntil) >= BigInt(Math.floor(now))
}

/**
 * Non-PII hash used for storage lookups (Postgres `credentials.subject_hash`).
 * It is a lookup key, not a secret.
 */
export function credentialLookupHash(signed: SignedCredential): string {
  return keccak256(toUtf8Bytes(`${signed.credential.program}|${signed.credential.subjectCommitment}`))
}

function recoverSigner(digest: string, signature: SignatureLike): string {
  return recoverAddress(digest, signature)
}

export type { BigNumberish }
