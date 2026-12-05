// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {BullAgreement} from "../src/BullAgreement.sol";

interface Vm {
    function warp(uint256) external;
    function prank(address) external;
    function deal(address, uint256) external;
    function sign(uint256, bytes32) external returns (uint8, bytes32, bytes32);
    function addr(uint256) external returns (address);
    function expectRevert() external;
}

/// @notice Veto window outlives expiry: arbiter confirms at +60h on a deal
///         expiring at +72h with a 24h veto window (template defaults).
///         Release is impossible at every instant; payer is refunded despite
///         confirmation and no objection.
contract VetoWindowExpiryTest {
    Vm constant vm = Vm(0x7109709ECfa91a80626fF3989D68f67F5b1DD12D);

    address payer = address(0x1001);
    address payee = address(0x1002);
    address arbiter = address(0x1003);
    uint256 feeSignerPk = 0xA11CE;

    function testVetoWindowOutlivesExpiry() public {
        uint256 t0 = 1_700_000_000;
        vm.warp(t0);
        BullAgreement ag = new BullAgreement(address(0x1004), vm.addr(feeSignerPk), address(0x1005));

        BullAgreement.Condition[] memory conds = new BullAgreement.Condition[](2);
        conds[0] = BullAgreement.Condition(BullAgreement.Kind.Attest, arbiter, "", 0);
        conds[1] = BullAgreement.Condition(BullAgreement.Kind.Veto, payer, abi.encode(uint256(0)), 24 hours);

        BullAgreement.Params memory p = BullAgreement.Params({
            payee: payee,
            asset: address(0),
            amount: 1 ether,
            expiry: uint64(t0 + 72 hours),
            termsHash: keccak256("confirmed_with_cooling"),
            conditions: conds
        });
        BullAgreement.Quote memory q =
            BullAgreement.Quote({feeWei: 0, expiry: uint64(t0 + 72 hours), sig: ""});
        bytes32 qh = keccak256(
            bytes.concat(
                abi.encode(block.chainid, address(ag), payer, p.payee, p.asset, p.amount),
                abi.encode(p.expiry, p.termsHash, keccak256(abi.encode(p.conditions)), q.feeWei, q.expiry)
            )
        );
        (uint8 v, bytes32 r, bytes32 s) =
            vm.sign(feeSignerPk, keccak256(abi.encodePacked("\x19Ethereum Signed Message:\n32", qh)));
        q.sig = abi.encodePacked(r, s, v);

        vm.deal(payer, 10 ether);
        vm.prank(payer);
        uint256 id = ag.createAgreement{value: 1 ether}(p, q);
        require(payer.balance == 9 ether, "escrow not funded");

        // Arbiter confirms at +60h; veto window now ends at +84h, past expiry.
        vm.warp(t0 + 60 hours);
        vm.prank(arbiter);
        ag.attest(id, 0);
        bool[] memory met = ag.metOf(id);
        require(met[0] && !met[1], "expected attest met, veto pending");

        // Before expiry: veto unmet. After expiry: release barred.
        vm.expectRevert();
        ag.release(id);
        vm.warp(t0 + 73 hours);
        vm.expectRevert();
        ag.release(id);

        // Even after the veto window ends (+84h) with no objection, release
        // still reverts: expiry already passed.
        vm.warp(t0 + 85 hours);
        met = ag.metOf(id);
        require(met[0] && met[1], "both conditions should be met");
        vm.expectRevert();
        ag.release(id);

        // Payer gets the full escrow back; payee gets nothing.
        uint256 payeeBefore = payee.balance;
        ag.refund(id);
        require(payer.balance == 10 ether, "payer not refunded in full");
        require(payee.balance == payeeBefore, "payee should receive nothing");
    }
}
