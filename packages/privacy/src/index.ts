import type { IPaymentAdapter } from "./adapter.js"
import { DirectTransferAdapter } from "./adapters/direct-transfer.js"
import { KohakuPrivacyPoolAdapter } from "./adapters/kohaku-privacy-pool.js"

export type { IPaymentAdapter, WithdrawalRequest, WithdrawalResult } from "./adapter.js"
export { DirectTransferAdapter } from "./adapters/direct-transfer.js"
export { KohakuPrivacyPoolAdapter } from "./adapters/kohaku-privacy-pool.js"

/**
 * Creates the payment adapter used by a VeilAid deployment.
 *
 * Defaults to the direct transfer (MVP) flow. Pass `useKohaku: true` with a
 * deployed Privacy Pool address to route withdrawals through the Kohaku
 * privacy layer.
 */
export function createPaymentAdapter(options: {
  token: string
  runner: import("ethers").ContractRunner
  useKohaku?: boolean
  privacyPool?: string
}): IPaymentAdapter {
  if (options.useKohaku && options.privacyPool) {
    return new KohakuPrivacyPoolAdapter(options.privacyPool, options.token, options.runner)
  }
  return new DirectTransferAdapter(options.token, options.runner)
}
