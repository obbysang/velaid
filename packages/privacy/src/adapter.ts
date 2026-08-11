import type { BigNumberish, TransactionResponse } from "ethers"

export type WithdrawalRequest = {
  /** The VeilAid campaign being paid out from. */
  campaignId: bigint
  /** The token (USDC) to withdraw. */
  token: string
  /** The fresh wallet the student wants to ultimately control the funds. */
  recipient: string
  /** The amount to withdraw, in the token's smallest unit. */
  amount: bigint
  /** Optional hint that lets an adapter send to a privacy pool first. */
  private?: boolean
}

export type WithdrawalResult = {
  /** On-chain receipt of the withdrawal (campaign -> payer/chain). */
  tx: TransactionResponse
  /**
   * Whether the `recipient` is directly visible on-chain from the payout
   * transaction, or only reachable through a privacy layer.
   */
  recipientRevealed: boolean
}

/**
 * The private payment layer. VeilAid core only depends on this interface, so
 * the Kohaku/Privacy-Pools integration can evolve independently of the
 * eligibility and claim logic.
 */
export interface IPaymentAdapter {
  readonly name: string

  /** Executes a withdrawal for an already-approved claim. */
  withdraw(request: WithdrawalRequest): Promise<WithdrawalResult>

  /** Best-effort check that the recipient can receive the funds. */
  canReceive(recipient: string): Promise<boolean>
}
