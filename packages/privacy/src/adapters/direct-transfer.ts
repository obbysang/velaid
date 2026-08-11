import { Contract } from "ethers"
import type { BigNumberish, ContractRunner, ContractTransactionResponse, TransactionResponse } from "ethers"
import type { IPaymentAdapter, WithdrawalRequest, WithdrawalResult } from "../adapter.js"

/**
 * MVP adapter: the payout is made directly to the fresh recipient wallet that
 * the student chose at claim time. The recipient is a freshly generated wallet,
 * so it is not publicly linkable to the student's identity wallet.
 */
export class DirectTransferAdapter implements IPaymentAdapter {
  readonly name = "direct-transfer"
  private readonly token: string
  private readonly runner: ContractRunner

  constructor(token: string, runner: ContractRunner) {
    this.token = token
    this.runner = runner
  }

  async withdraw(request: WithdrawalRequest): Promise<WithdrawalResult> {
    const erc20 = new Contract(this.token, erc20Abi, this.runner)
    const transfer = erc20.getFunction("transfer") as unknown as (
      to: string,
      amount: bigint,
    ) => Promise<ContractTransactionResponse>
    const tx: ContractTransactionResponse = await transfer(request.recipient, request.amount)
    await tx.wait()

    return { tx, recipientRevealed: true }
  }

  async canReceive(recipient: string): Promise<boolean> {
    return recipient !== "0x0000000000000000000000000000000000000000"
  }
}

const erc20Abi = [
  "function transfer(address to, uint256 amount) external returns (bool)",
  "function balanceOf(address owner) external view returns (uint256)",
] as const

export type { BigNumberish }
