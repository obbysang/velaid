// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import {Script, console2} from "forge-std/Script.sol";
import {VeilAidFactory} from "src/VeilAidFactory.sol";
import {MockUSDC} from "src/mocks/MockUSDC.sol";
import {MockSemaphoreVerifier} from "src/verifiers/MockSemaphoreVerifier.sol";

/// @notice Deploys the full VeilAid stack on a local chain or testnet.
///
/// Usage (Anvil):
///   anvil &
///   forge script scripts/Deploy.s.sol:DeployScript --rpc-url http://127.0.0.1:8545 --broadcast
///
/// The script signs with anvil's default account 0 unless PRIVATE_KEY is set.
contract DeployScript is Script {
    function run() public {
        uint256 pk = vm.envOr("PRIVATE_KEY", uint256(0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80));
        vm.startBroadcast(pk);

        MockUSDC usdc = new MockUSDC();
        MockSemaphoreVerifier verifier = new MockSemaphoreVerifier();
        VeilAidFactory factory = new VeilAidFactory(verifier);

        vm.stopBroadcast();

        console2.log("== VeilAid deployment ==");
        console2.log("MockUSDC:         ", address(usdc));
        console2.log("SemaphoreVerifier:", address(verifier));
        console2.log("VeilAidFactory:   ", address(factory));
        console2.log("EligibilityRegistry:", factory.eligibilityRegistry());
        console2.log("NullifierRegistry:", factory.nullifierRegistry());
        console2.log("CampaignTreasury:", factory.treasury());
        console2.log("Deployer:         ", msg.sender);
    }
}
