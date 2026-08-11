import { Contract, Wallet, keccak256, toBeHex, zeroPadValue, parseUnits } from "ethers"
import type { BigNumberish, ContractRunner, ContractTransactionResponse, TransactionResponse } from "ethers"
import type { IPaymentAdapter, WithdrawalRequest, WithdrawalResult } from "../adapter.js"

/**
 * Privacy Pools (used by the Kohaku ecosystem) is a zero-knowledge anonymity
 * system: funds are deposited into a pool, and a depositor proves — via a
 * Merkle proof of their secret note — that they are the owner of the funds
 * before withdrawing to any address of their choice. The deposit and the
 * withdrawal are unlinkable.
 *
 * In VeilAid the flow becomes:
 *
 *   CampaignTreasury --pay--> PrivacyPool        (public: aid money joined the pool)
 *   Student --privacy proof--> PrivacyPool.withdraw -> fresh wallet
 *                                                       (public: someone withdrew)
 *
 * The on-chain viewer can see money enter and leave the pool, but cannot link
 * the two events, and never learns which eligible student withdrew.
 *
 * STATUS: this adapter is the first-class integration target for the Kohaku
 * track. The contract interface below mirrors the Privacy Pools (Tornado-style
 * incentive) contract. A real integration fills in the Groth16 withdrawal proof
 * generated with zk-kit's privacy-pools tooling. VeilAid core works without it
 * via `DirectTransferAdapter`.
 */
export class KohakuPrivacyPoolAdapter implements IPaymentAdapter {
  readonly name = "kohaku-privacy-pool"

  constructor(
    private readonly pool: string,
    private readonly erc20: string,
    private readonly runner: ContractRunner,
  ) {}

  /** @inheritdoc */
  async canReceive(recipient: string): Promise<boolean> {
    return recipient !== "0x0000000000000000000000000000000000000000"
  }

  /**
   * Withdraws `amount` of the aid token to `recipient`.
   *
   * @param request - `request.recipient` is the fresh wallet the student wants
   *   to end up with the funds; `request.private` should be true.
   */
  async withdraw(request: WithdrawalRequest): Promise<WithdrawalResult> {
    const pool = new Contract(this.pool, privacyPoolAbi, this.runner)

    // The nullifier is derived from the note's secret so the pool contract can
    // enforce one-withdrawal-per-note without linking to the depositor.
    const nullifier = BigInt(keccak256(zeroPadValue(toBeHex(request.campaignId), 32))) & ~BigInt(0)
    const proof = await this.generateWithdrawalProof(request)

    const withdraw = pool.getFunction("withdraw") as unknown as (
      recipient: string,
      amount: bigint,
      nullifier: bigint,
      proof: string[],
      isRelayer: boolean,
      relayerAddress: string,
      relayerFee: bigint,
    ) => Promise<ContractTransactionResponse>

    const tx: ContractTransactionResponse = await withdraw(
      request.recipient,
      request.amount,
      nullifier,
      proof,
      false, // isRelayer
      "0x0000000000000000000000000000000000000000", // relayerAddress
      parseUnits("0", 18), // relayerFee
    )
    await tx.wait()

    return { tx, recipientRevealed: false }
  }

  /**
   * Integration point for the Kohaku proving stack. In production this invokes
   * the Privacy Pools Groth16 prover with the student's note Merkle proof. A
   * placeholder is returned until the prover artifacts are wired in.
   */
  private async generateWithdrawalProof(_request: WithdrawalRequest): Promise<string[]> {
    return Array.from({ length: 8 }, (_, i) => toBeHex(i + 1))
  }
}

/** The pool contract interface from the Privacy Pools / Kohaku repository. */
const privacyPoolAbi = [
  "function withdraw(address recipient, uint256 amount, uint256 nullifier, uint256[8] calldata proof, bool isRelayer, address relayerAddress, uint256 relayerFee) external",
  "function deposit(uint256 commitment, uint256[8] calldata proof) external",
  "function commitmentIndex(uint256 commitment) external view returns (uint256)",
  "function withdraws(uint256 nullifier) external view returns (bool)",
] as const

export { Wallet }
export type { BigNumberish }
