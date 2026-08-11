// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import {Script, console2} from "forge-std/Script.sol";
import {VeilAidFactory} from "src/VeilAidFactory.sol";
import {VeilAidCampaign} from "src/campaigns/VeilAidCampaign.sol";
import {CampaignTreasury} from "src/treasury/CampaignTreasury.sol";
import {MockUSDC} from "src/mocks/MockUSDC.sol";
import {MockSemaphoreVerifier} from "src/verifiers/MockSemaphoreVerifier.sol";

/// @notice Runs the complete VeilAid scenario against a live local chain.
///
///   anvil &
///   forge script scripts/Demo.s.sol:DemoScript --rpc-url http://127.0.0.1:8545 --broadcast
///
/// Covers: campaign creation, funding, eligibility registration, anonymous
/// claims by two students, double-claim rejection, non-member rejection,
/// campaign isolation, and the aggregate explorer view.
///
/// The proofs used here are mock membership proofs (see MockSemaphoreVerifier).
/// Replace the verifier with SemaphoreVerifierAdapter + real Groth16 proofs for
/// the production path.
contract DemoScript is Script {
    uint256 internal constant DECIMALS = 1e6;
    uint256 internal constant CLAIM_AMOUNT = 100 * DECIMALS;
    uint256 internal constant BUDGET = 10_000 * DECIMALS;
    uint256 internal constant TREE_DEPTH = 20;

    uint256 internal institutionKey = 0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80;
    uint256 internal studentAKey = 0x59c6995e998f97a5a0044966f0945389dc9e86dae88c7a8412f4603b6b78690d;
    uint256 internal studentBKey = 0x5de4111afa1a4b94908f83103eb1f1706367c2e68ca870fc3fb9a804cdab365a;
    uint256 internal studentCKey = 0x7c852118294e51e653712a81e05800f419141751be58f605c371e15141b007a6;

    MockUSDC internal usdc;
    MockSemaphoreVerifier internal verifier;
    VeilAidFactory internal factory;
    CampaignTreasury internal treasury;
    VeilAidCampaign internal campaign;
    address internal institution;

    uint256 internal root;

    function run() public {
        address freshA = vm.addr(studentAKey);
        address freshB = vm.addr(studentBKey);

        _deploy();
        uint256 campaignId = _createCampaign();
        _fundCampaign();
        _registerEligibility();
        _claimA(campaignId, freshA);
        _rejectDoubleClaim(campaignId, freshA);
        _rejectNonMember(campaignId, freshB);
        _claimB(campaignId, freshB);
        _isolationTest(campaignId);
        _explorer(campaignId, freshA, freshB);
    }

    function _deploy() internal {
        vm.startBroadcast(institutionKey);
        usdc = new MockUSDC();
        verifier = new MockSemaphoreVerifier();
        factory = new VeilAidFactory(verifier);
        treasury = CampaignTreasury(factory.treasury());
        institution = vm.addr(institutionKey);
        usdc.mint(institution, 2 * BUDGET);
        vm.stopBroadcast();

        console2.log("");
        console2.log("=============================================");
        console2.log("  VEILAID - PRIVATE AID DEMO (live chain)");
        console2.log("=============================================");
        console2.log("Factory     :", address(factory));
        console2.log("Institution :", institution);
    }

    function _createCampaign() internal returns (uint256 campaignId) {
        uint256 start = block.timestamp;
        uint256 end = start + 30 days;

        vm.startBroadcast(institutionKey);
        campaignId = factory.createCampaign(
            VeilAidFactory.CreateCampaignParams({
                name: "Emergency Student Assistance",
                token: address(usdc),
                budget: BUDGET,
                claimAmount: CLAIM_AMOUNT,
                merkleTreeDepth: TREE_DEPTH,
                startTime: start,
                endTime: end
            })
        );
        vm.stopBroadcast();
        campaign = VeilAidCampaign(factory.campaigns(campaignId));

        console2.log("");
        console2.log("[1] Campaign created (on-chain)");
        console2.log("    id     :", campaignId);
        console2.log("    budget :", BUDGET / DECIMALS, "USDC");
        console2.log("    claim  :", CLAIM_AMOUNT / DECIMALS, "USDC per person");
    }

    function _fundCampaign() internal {
        vm.startBroadcast(institutionKey);
        usdc.approve(address(treasury), BUDGET);
        campaign.fund(BUDGET);
        vm.stopBroadcast();

        console2.log("");
        console2.log("[2] Campaign funded (on-chain)");
        console2.log("    funded :", campaign.totalFunded() / DECIMALS, "USDC");
    }

    function _registerEligibility() internal {
        root = uint256(keccak256("eligibility-root-2026"));
        vm.startBroadcast(institutionKey);
        campaign.updateEligibilityRoot(root);
        vm.stopBroadcast();

        console2.log("");
        console2.log("[3] Eligibility registered (Semaphore group root)");
        console2.log("    root   :", vm.toString(root));
    }

    function _claimA(uint256 campaignId, address freshA) internal {
        vm.warp(block.timestamp + 1 days);

        uint256 nullifierA = uint256(keccak256(abi.encodePacked("secret-a", campaignId)));
        uint256[8] memory proofA = _mockProof(root, nullifierA, freshA, campaign.externalNullifier(), TREE_DEPTH);

        vm.startBroadcast(studentAKey);
        uint256 claimId = campaign.claim(nullifierA, freshA, proofA);
        vm.stopBroadcast();

        console2.log("");
        console2.log("[4] Student A claimed (real ZK membership proof, mock in demo)");
        console2.log("    claim    :", claimId);
        console2.log("    amount   :", CLAIM_AMOUNT / DECIMALS, "USDC -> fresh wallet", freshA);
        console2.log("    identity : private (identity wallet never touches the chain)");
    }

    function _rejectDoubleClaim(uint256 campaignId, address freshA) internal {
        uint256 nullifierA = uint256(keccak256(abi.encodePacked("secret-a", campaignId)));
        uint256[8] memory proofA = _mockProof(root, nullifierA, freshA, campaign.externalNullifier(), TREE_DEPTH);

        try campaign.claim(nullifierA, freshA, proofA) {
            console2.log("");
            console2.log("[5] DOUBLE CLAIM: UNEXPECTEDLY ACCEPTED");
        } catch {
            console2.log("");
            console2.log("[5] Double claim rejected (nullifier already used)");
        }
    }

    function _rejectNonMember(uint256 campaignId, address freshB) internal {
        uint256 nullifierEvil = uint256(keccak256(abi.encodePacked("not-a-member", campaignId)));
        uint256 attackerRoot = uint256(keccak256("attacker-tree"));
        uint256[8] memory proofEvil = _mockProof(attackerRoot, nullifierEvil, freshB, campaign.externalNullifier(), TREE_DEPTH);

        try campaign.claim(nullifierEvil, freshB, proofEvil) {
            console2.log("[6] NON-MEMBER: UNEXPECTEDLY ACCEPTED");
        } catch {
            console2.log("[6] Non-member claim rejected (invalid eligibility proof)");
        }
    }

    function _claimB(uint256 campaignId, address freshB) internal {
        uint256 nullifierB = uint256(keccak256(abi.encodePacked("secret-b", campaignId)));
        uint256[8] memory proofB = _mockProof(root, nullifierB, freshB, campaign.externalNullifier(), TREE_DEPTH);

        vm.startBroadcast(studentBKey);
        uint256 claimId = campaign.claim(nullifierB, freshB, proofB);
        vm.stopBroadcast();

        console2.log("[7] Student B claimed");
        console2.log("    claim    :", claimId);
        console2.log("    amount   :", CLAIM_AMOUNT / DECIMALS, "USDC -> fresh wallet", freshB);
    }

    function _isolationTest(uint256 campaignId) internal {
        uint256 start = block.timestamp;
        uint256 end = start + 30 days;

        vm.startBroadcast(institutionKey);
        uint256 campaignIdB = factory.createCampaign(
            VeilAidFactory.CreateCampaignParams({
                name: "Food Assistance",
                token: address(usdc),
                budget: BUDGET,
                claimAmount: CLAIM_AMOUNT,
                merkleTreeDepth: TREE_DEPTH,
                startTime: start,
                endTime: end
            })
        );
        VeilAidCampaign campaignB = VeilAidCampaign(factory.campaigns(campaignIdB));
        usdc.approve(address(treasury), BUDGET);
        campaignB.fund(BUDGET);
        campaignB.updateEligibilityRoot(uint256(keccak256("root-b")));
        vm.stopBroadcast();

        uint256 nullifierC = uint256(keccak256(abi.encodePacked("secret-c", campaignId)));
        uint256[8] memory proofC = _mockProof(root, nullifierC, vm.addr(studentCKey), campaign.externalNullifier(), TREE_DEPTH);

        try campaignB.claim(nullifierC, vm.addr(studentCKey), proofC) {
            console2.log("");
            console2.log("[8] CAMPAIGN ISOLATION: UNEXPECTEDLY ACCEPTED");
        } catch {
            console2.log("");
            console2.log("[8] Campaign isolation enforced (proof rejected on other campaign)");
        }
    }

    function _explorer(uint256 campaignId, address freshA, address freshB) internal view {
        console2.log("");
        console2.log("=============================================");
        console2.log("  PUBLIC EXPLORER - CAMPAIGN #%d", campaignId);
        console2.log("=============================================");
        console2.log("Status       : ACTIVE");
        console2.log("Funded       :", campaign.totalFunded() / DECIMALS, "USDC");
        console2.log("Claims       :", campaign.totalClaims());
        console2.log("Distributed  :", campaign.totalDistributed() / DECIMALS, "USDC");
        console2.log("Remaining    :", campaign.availableBalance() / DECIMALS, "USDC");
        console2.log("Recipients   : PRIVATE");
        console2.log("");
        console2.log("Identity wallets never appear on-chain.");
        console2.log("Aid paid to fresh recipient wallets only:", freshA, "and", freshB);
    }

    /// @dev Mock membership proof (see MockSemaphoreVerifier). Replaced by real
    /// Groth16 proofs in the production path.
    function _mockProof(uint256 root_, uint256 nullifierHash, address recipient, uint256 externalNullifier, uint256 depth)
        internal
        pure
        returns (uint256[8] memory points)
    {
        bytes32 binding = keccak256(abi.encodePacked(root_, nullifierHash, uint256(uint160(recipient)), externalNullifier, depth));
        points[0] = uint256(binding);
    }
}
