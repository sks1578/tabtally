# 🍻 TabTally

**Split the bill on-chain, settle up in GNOT.** Built for the Gnome Tavern hackathon on Gno.land.

Open a tab with your friends, log who paid for what, and pay what you owe with one transaction. No front end to install: every page is rendered by the realm itself in gnoweb.

## Demo

An 82-second walkthrough of a live tab on the Onyx testnet: three friends open **Lisbon trip**, log a hotel and a taxi, and settle up in GNOT. The video is title cards, the real `gnokey` transactions, and headless captures of the live gnoweb pages.

- [Watch the demo](docs/demo.mp4) (`docs/demo.mp4`, 1280×720)
- [The same tab, live](https://onyx.testnets.gno.land/r/g1xvwzrawyfk2t6d460efrtark9nzzqnshv6zdfe/tabtally:tab/1)

## Live on Onyx testnet (`onyx-1`)

| | |
|---|---|
| Realm | `gno.land/r/g1xvwzrawyfk2t6d460efrtark9nzzqnshv6zdfe/tabtally` |
| Library (pure package) | `gno.land/p/g1xvwzrawyfk2t6d460efrtark9nzzqnshv6zdfe/tabtally` |
| gnoweb | https://onyx.testnets.gno.land/r/g1xvwzrawyfk2t6d460efrtark9nzzqnshv6zdfe/tabtally |
| Demo tab (settled) | https://onyx.testnets.gno.land/r/g1xvwzrawyfk2t6d460efrtark9nzzqnshv6zdfe/tabtally:tab/1 |
| Deploy txs | package `pqvgIj6vWJtsN1+o1Mv0JRVw9gh5VhxpTSOYdPeUgFc=`, realm `/be+Uim/NxPy7izLS6K0uPPhv4S9Ismk3QejJ9FqZog=` |

## How it works

1. `CreateTab(name, members)`: members is a comma-separated list of `g1…` addresses (you are added automatically).
2. `AddExpense(tabID, desc, amount, participants, weights)`: you paid `amount` ugnot. Leave `participants` empty for everyone; `weights` like `1,3` for unequal splits.
3. Open `…/tabtally:tab/<id>`: balances, the shortest way to square up, expenses and payments.
4. `Settle(tabID, to)` with `-send <amount>ugnot`: the coins are forwarded to `to` in the same transaction and the ledger is updated.
5. `VoidExpense(tabID, expenseID)`: the payer can cancel an expense until settlement starts.

Routes: `` (home), `tab/<id>`, `member/<g1…>`.

## Guarantees (all covered by tests)

- **Exact money**: splits use the largest-remainder method, so shares always add up to the expense, with no dust.
- **Books balance**: the sum of all member balances is always zero (`Ledger.Check`).
- **Fewest payments**: `Plan()` settles n people in at most n−1 transfers, deterministically.
- **No overpaying**: `Settle` only accepts payments that move balances towards zero (payer must owe, recipient must be owed, amount ≤ both). A rejected call reverts, so the coins come back.
- **Safe payable call**: `Settle` only accepts direct user calls and exactly one `ugnot` coin; state is updated before coins are sent.
- **Safe rendering**: user text is stripped of markdown/HTML/link characters before it is shown.

## Use the library from your own realm

```go
import tt "gno.land/p/g1xvwzrawyfk2t6d460efrtark9nzzqnshv6zdfe/tabtally"

l, _ := tt.New([]address{alice, bob, carol})
l.AddExpense(alice, 90_000_000, []address{alice, bob, carol}, nil)
for _, t := range l.Plan() { /* t.From pays t.To t.Amount */ }
```

## Develop

```sh
curl -fsSL https://raw.githubusercontent.com/gnolang/gno/master/misc/install.sh | sh
export PATH=$PATH:$HOME/.gno/bin
gno test ./...      # unit tests for the library and the realm
gno lint ./...
```

The module paths in `gnomod.toml` use the deployer's address namespace; change them to your own `g1…` address to deploy a copy (`scripts/deploy.sh`). `scripts/demo.sh` replays the three-friend demo on Onyx. Testnet only; keep keys out of the repo.

## Layout

```
p/tabtally/   pure package: ledger, split, plan (+ tests)
r/tabtally/   realm: tabs, expenses, settle, Render (+ tests)
scripts/      deploy.sh, demo.sh
```

## Limits

ugnot only; 16 members, 200 expenses and 400 payments per tab; expenses are logged by the payer (no multi-party edits); expenses can be voided only before the first settlement.

MIT licensed.
