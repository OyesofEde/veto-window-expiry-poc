Title: [Contract] Veto window outlives expiry: confirmed deal still refunds payer
Severity: Minor (a real security bug with limited impact)
Where: Contracts
What is the bug?
BullAgreement attest() allowed up to expiry; Veto met only at attestedAt+window; release() barred after expiry. confirmed_with_cooling defaults expiry 72h/window 24h: arbiter confirms at +60h, veto ends +84h, release impossible at every instant, payer refunded despite confirmation and no objection. Contract neither extends expiry on attest nor bars attest after expiry-window. Contradicts template text promising payee paid after confirmation + veto window.
How do we reproduce it?
Local Foundry test on verified Base v5 source (Agreement 0x6d2497adD067d06490b6D9Ed2a1F80710b4Ec404): create 1 ETH Attest+Veto(24h) expiry +72h, attest at +60h, warp +73h -> release reverts, refund pays payer 1 ETH. PASS.
What is the impact?
The payee does the work, the arbiter confirms it, nobody objects — and the payee still never gets paid. Because the veto window ends after expiry, release() is impossible at every instant, so the full escrow refunds to the payer automatically. The payer gets the delivered work and their money back without even filing an objection; the payee loses the entire payment through no fault of their own. Any confirmed_with_cooling deal confirmed in the last 24h before expiry hits this. Distinct from paid #80643b8c7c (opposite direction: veto window starting too early).
Fix: extend expiry on attest to attestedAt+window, or bar attest after expiry-window.

PoC: https://github.com/OyesofEde/veto-window-expiry-poc
