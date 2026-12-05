# Veto window outlives expiry — PoC

Foundry test against the verified Base v5 BullAgreement source (0x6d2497adD067d06490b6D9Ed2a1F80710b4Ec404, Sourcify exact match, solc 0.8.34) in src/BullAgreement.sol.

Deal: 1 ETH, Attest + Veto(24h), expiry +72h (confirmed_with_cooling defaults). Arbiter attests at +60h, so the veto window ends at +84h — after expiry. release() reverts before expiry (veto unmet), after expiry (barred), and even at +85h with both conditions met and no objection. refund() pays the payer the full 1 ETH; payee gets nothing.

## Run

```bash
forge test -vv
```

Expected: 1 passed. See REPORT.md for the full report.
