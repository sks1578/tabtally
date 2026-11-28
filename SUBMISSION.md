# DoraHacks submission copy — TabTally

Submitted on 28 November 2026 to the Gnome Tavern hackathon as
https://dorahacks.io/build/52275 (status on that date: Under Review).
The paste-ready form text below is the submitted copy and is kept here for reference.
The only edit in this file since submission is this status note: the previous
sentence saying nothing had been submitted yet was out of date.


## Project name

TabTally

(Do not prefix the name with "Gno".)

## Short description

Split the bill on-chain and settle up in GNOT. Friends open a tab, log who paid for what, and pay what they owe in one transaction. Every page is rendered by the realm itself in gnoweb — no front end to install.

## Longer description

TabTally is a shared-tab realm on Gno.land. A group opens a tab, members log the bills they have already paid, and the contract works out who should pay whom. Debtors settle in GNOT with a single call: the coins are forwarded to the person they owe in the same transaction, and nothing is left sitting in the contract.

The books are kept by a small, dependency-free pure package that any other realm can import:

- Expenses are split with the largest-remainder method, so shares always add up to the amount paid — no rounding dust.
- Member balances always sum to zero.
- A settlement plan for n people never needs more than n−1 payments, and it is deterministic, so every client shows the same suggestion.
- `Settle` only accepts a payment that moves balances towards zero (the payer must owe, the recipient must be owed, and the amount cannot exceed either). A rejected call reverts, so the coins come back.
- Payable calls are restricted to a direct user call with exactly one `ugnot` amount, and the ledger is updated before any coins are sent.
- User-supplied text is stripped of markdown and HTML before it is rendered.

The gnoweb UI is the product: a home page of recent tabs, a per-tab view with balances, the suggested payments (with Settle links), expenses and payment history, and a per-member summary. There is no separate website.

### Live on the Onyx testnet (`onyx-1`)

- Realm: `gno.land/r/g1xvwzrawyfk2t6d460efrtark9nzzqnshv6zdfe/tabtally`
- Library: `gno.land/p/g1xvwzrawyfk2t6d460efrtark9nzzqnshv6zdfe/tabtally`
- gnoweb: https://onyx.testnets.gno.land/r/g1xvwzrawyfk2t6d460efrtark9nzzqnshv6zdfe/tabtally
- Demo tab (settled): https://onyx.testnets.gno.land/r/g1xvwzrawyfk2t6d460efrtark9nzzqnshv6zdfe/tabtally:tab/1

The demo tab is a real three-person Lisbon trip: a 9 GNOT hotel split three ways, a 3 GNOT taxi split between two people, then 4.5 GNOT and 1.5 GNOT paid on-chain. Both payments are visible on the tab page, and every balance is zero.

### How to try it

1. Open the realm in gnoweb (link above) or call `CreateTab(name, members)` with a comma-separated list of `g1…` addresses.
2. Whoever pays a bill calls `AddExpense` (leave participants empty for an equal split, or pass weights such as `1,3`).
3. Open `…/tabtally:tab/<id>` to see balances and the shortest way to square up.
4. Debtors call `Settle(tabID, to)` with `-send <amount>ugnot`.

### Repo, demo and tests

- Public repository: https://github.com/solwhalelabs/tabtally
- Demo video: https://github.com/solwhalelabs/tabtally/blob/main/docs/demo.mp4
- `gno test ./...` covers the library (exact splits, the zero-sum invariant, the settlement plan, payment rules) and the realm (create, expenses, void, coin forwarding, markdown sanitising, render routes).

### Honest limits

ugnot only; at most 16 members, 200 expenses and 400 payments per tab; expenses are logged by the payer; an expense can be voided only before the first settlement.
