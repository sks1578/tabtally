# TabTally

**Split the bill on-chain, settle up in GNOT.**

A shared-tab realm on [Gno.land](https://gno.land), built for the Gnome Tavern hackathon. A group opens a tab, members log the bills they have already paid, and the contract works out who should pay whom. Debtors settle in GNOT with a single call: the coins are forwarded to the person they owe in the same transaction, and nothing is left sitting in the contract.

There is no separate website to install. Every page is markdown rendered by the realm itself in gnoweb.

> **Testnet only.** TabTally is deployed on the Onyx testnet (`onyx-1`). Amounts are testnet GNOT and have no mainnet value. There is no mainnet deployment.

- **Live on Onyx:** [gnoweb home](https://onyx.testnets.gno.land/r/g1xvwzrawyfk2t6d460efrtark9nzzqnshv6zdfe/tabtally) · [demo tab (settled)](https://onyx.testnets.gno.land/r/g1xvwzrawyfk2t6d460efrtark9nzzqnshv6zdfe/tabtally:tab/1)
- **Demo video** (82 seconds, 1280×720): [docs/demo.mp4](docs/demo.mp4)
- **Hackathon submission:** [DoraHacks buidl 52275](https://dorahacks.io/build/52275)
- **Architecture:** [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)
- **Repository:** [github.com/solwhalelabs/tabtally](https://github.com/solwhalelabs/tabtally)

## Summary

TabTally is two Gno modules that share one deployer namespace:

- A **pure package** (`gno.land/p/g1xvwzrawyfk2t6d460efrtark9nzzqnshv6zdfe/tabtally`) that keeps an integer ledger, splits expenses with the largest-remainder method, and proposes a settlement plan of at most *n−1* transfers for *n* people. Any other realm can import this package. None is known to do so yet.
- A **realm** (`gno.land/r/g1xvwzrawyfk2t6d460efrtark9nzzqnshv6zdfe/tabtally`) that stores tabs, accepts payable `Settle` calls, forwards `ugnot`, and renders the gnoweb UI.

As of 28 November 2026 the live realm has one tab (the Lisbon trip demo) and has forwarded 6 testnet GNOT in two settlement payments. That is a scripted demo, not organic usage.

## Problem and audience

Splitting a trip or a dinner usually means a spreadsheet or an app that sits off to the side of the money. TabTally keeps the ledger and the settlement in one place: the same contract that shows who owes whom also forwards the coins, and a rejected payment does not commit.

It is aimed at small groups who already use Gno.land, and at reviewers who want a short, testable example of exact integer accounting plus a payable call. It is not a general-purpose payments app, and it is not on mainnet.

## How it works

```mermaid
flowchart TD
  User["User — gnoweb or gnokey"] --> CreateTab["CreateTab(name, members)"]
  User --> AddExpense["AddExpense(...)"]
  User --> VoidExpense["VoidExpense(tabID, expenseID)"]
  User --> Settle["Settle(tabID, to) with -send ugnot"]

  CreateTab --> Ledger["Pure package ledger"]
  AddExpense --> Split["Split: largest remainder, no dust"]
  Split --> Ledger
  VoidExpense --> Revert["Revert expense if no payments yet"]
  Revert --> Ledger

  Settle --> Guard{"Direct user call and exactly one ugnot amount?"}
  Guard -->|no| Abort["Call panics; the transaction does not commit"]
  Guard -->|yes| Pay["Ledger.AddPayment: towards zero only"]
  Pay -->|rejected| Abort
  Pay -->|ok| Forward["Update ledger, then forward coins to the recipient"]

  Ledger --> Plan["Plan: at most n−1 transfers, deterministic"]
  Ledger --> Render["Render: home, tab/id, member/address"]
  Plan --> Render
```

1. `CreateTab(name, members)` — `members` is a comma-separated list of `g1…` addresses. The caller is added automatically. A tab needs at least two distinct members.
2. `AddExpense(tabID, desc, amount, participants, weights)` — the caller paid `amount` ugnot. Leave `participants` empty to split among everyone; pass `weights` such as `1,3` for an unequal split.
3. Open `…/tabtally:tab/<id>` — balances, the suggested payments (with gnoweb Settle links), expenses and payment history.
4. `Settle(tabID, to)` with `-send <amount>ugnot` — the coins are forwarded to `to` in the same transaction and the ledger is updated. `Settle` only accepts a payment that moves balances towards zero (the payer must owe, the recipient must be owed, and the amount cannot exceed either). The ledger is updated before any coins are sent. The call must be a direct user call with exactly one `ugnot` amount.
5. `VoidExpense(tabID, expenseID)` — only the payer can cancel an expense, and only before the first settlement on that tab.

Routes: home (`""`), `tab/<id>`, `member/<g1…>`. User-supplied names and descriptions are stripped of markdown, HTML and link characters before they are rendered.

A longer walkthrough of the invariants, payment rules and tests is in [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).

### Use the library from your own realm

```go
import tt "gno.land/p/g1xvwzrawyfk2t6d460efrtark9nzzqnshv6zdfe/tabtally"

l, _ := tt.New([]address{alice, bob, carol})
l.AddExpense(alice, 90_000_000, []address{alice, bob, carol}, nil)
for _, t := range l.Plan() { /* t.From pays t.To t.Amount */ }
```

This snippet matches the unit-test scenario in `p/tabtally/ledger_test.gno`. It is an example, not a second live tab.

## Quick start

### 1. Look at the live demo (no install, no funds)

Open the [gnoweb home](https://onyx.testnets.gno.land/r/g1xvwzrawyfk2t6d460efrtark9nzzqnshv6zdfe/tabtally) and the [Lisbon trip tab](https://onyx.testnets.gno.land/r/g1xvwzrawyfk2t6d460efrtark9nzzqnshv6zdfe/tabtally:tab/1). Or watch [docs/demo.mp4](docs/demo.mp4) (82 seconds).

On 28 November 2026 the live tab showed:

- a 9 GNOT hotel split three ways and a 3 GNOT taxi split between two people
- two on-chain payments, 4.5 GNOT and 1.5 GNOT, both to the member who paid for the hotel
- every balance at 0 GNOT, marked settled
- the home page listing that one tab and “Settled through the realm: 6 GNOT”

### 2. Run the tests (no funds, no keys)

Install the Gno toolchain ([Installation](https://docs.gno.land/builders/install); Linux and macOS, or WSL on Windows):

```sh
curl -fsSL https://raw.githubusercontent.com/gnolang/gno/master/misc/install.sh | sh
export PATH="$PATH:$HOME/.gno/bin"
gno version
```

From a clone of this repository:

```sh
gno test ./...
gno lint ./...
```

These commands were run on 28 November 2026 against this tree with **gno v1.8.0**. All 15 tests passed (9 in `p/tabtally`, 6 in `r/tabtally`) and `gno lint ./...` reported no issues.

If `gno test` fails looking for stdlibs under `/__w/gno/gno`, the binary’s compiled `GNOROOT` is a CI path. Point it at a Gno source checkout (the installer places one at `$HOME/.gno/src` when you use `--from-source`) and retry:

```sh
export GNOROOT="$HOME/.gno/src"
gno test ./...
```

### 3. Call the live realm, or deploy your own copy (testnet funds and a key)

This step spends testnet GNOT and needs a funded key. It is optional if you only want to review the code or the live demo. **Testnet only. Never commit keys, mnemonics or password files.**

- Call the already-deployed realm with `gnokey maketx call` against package path `gno.land/r/g1xvwzrawyfk2t6d460efrtark9nzzqnshv6zdfe/tabtally`, remote `https://rpc.onyx.testnets.gno.land:443`, chain id `onyx-1`.
- `scripts/demo.sh` replays the three-friend Lisbon trip on Onyx. It expects `NS`, `GNOKEY_HOME`, `GNOKEY_PW_FILE`, and the Alice/Bob/Carol key names and addresses.
- `scripts/deploy.sh` publishes the package and the realm under your own `g1…` namespace (`NS`). Change the module paths in both `gnomod.toml` files to that address before deploying a copy.

## Live on Onyx testnet (`onyx-1`)

| | |
|---|---|
| Realm | `gno.land/r/g1xvwzrawyfk2t6d460efrtark9nzzqnshv6zdfe/tabtally` |
| Library (pure package) | `gno.land/p/g1xvwzrawyfk2t6d460efrtark9nzzqnshv6zdfe/tabtally` |
| gnoweb | https://onyx.testnets.gno.land/r/g1xvwzrawyfk2t6d460efrtark9nzzqnshv6zdfe/tabtally |
| Demo tab (settled) | https://onyx.testnets.gno.land/r/g1xvwzrawyfk2t6d460efrtark9nzzqnshv6zdfe/tabtally:tab/1 |
| Package deploy | height 1472406, 28 Nov 2026 09:37:14 UTC, success. Hash `pqvgIj6vWJtsN1+o1Mv0JRVw9gh5VhxpTSOYdPeUgFc=`. [RPC](https://rpc.onyx.testnets.gno.land/tx?hash=0xA6ABE0223EAF589B6C375FA8D4CBF4251570F60879561C694D239874F7948057) |
| Realm deploy | height 1472411, 28 Nov 2026 09:37:31 UTC, success. Hash `/be+Uim/NxPy7izLS6K0uPPhv4S9Ismk3QejJ9FqZog=`. [RPC](https://rpc.onyx.testnets.gno.land/tx?hash=0xFDB7BE5229BF3713F2EE2CCB4BA2B4B8F3E1BF84BD22C9A4DD07A327D16A6688) |

## Status and limitations

**Status.** The modules above are deployed on Onyx and were submitted to the Gnome Tavern hackathon on DoraHacks ([buidl 52275](https://dorahacks.io/build/52275)) on 28 November 2026. The public repository is MIT licensed. The only tab on the live realm as of that date is the scripted Lisbon trip demo. This is not a mainnet product and it has no claimed user base, partners or revenue.

**Limits (enforced in code):**

- `ugnot` only; a `Settle` call must attach exactly one `ugnot` amount.
- 2 to 16 members per tab; at most 200 expenses and 400 payments per tab; at most 50 tabs per member.
- Tab names are capped at 60 characters, expense descriptions at 120.
- Expenses are logged only by the payer (no multi-party edits or confirmations).
- An expense can be voided only by its payer, and only before the first settlement on that tab.
- The UI is the realm’s `Render` output in gnoweb. There is no separate front end.

**What the tests cover, and what they do not.** Unit tests in `p/tabtally` and `r/tabtally` cover exact splits (including a no-dust loop), the zero-sum invariant, the settlement plan (including a 40-round deterministic torture test that the plan never exceeds *n−1* transfers and always settles the group), payment rules (no self-pay, no overpay, payer must owe, recipient must be owed), create/expense/void, coin forwarding to the recipient with a zero realm balance afterwards, markdown sanitising, and render routes. The “direct user call” guard on `Settle` (`prev.IsUserCall()`) is in the realm source but does not have its own unit test. Tests show that a rejected `Settle` panics; they do not themselves assert that attached coins are returned, which follows from the transaction not committing.

## Roadmap

None of the following is built:

- Mainnet deployment, if and when that is appropriate.
- Settlement in denoms other than `ugnot`.
- Optional confirmation or multi-party editing of expenses.
- Import of the pure package by other live realms.

## Layout

```
p/tabtally/   pure package: ledger, split, plan (+ tests)
r/tabtally/   realm: tabs, expenses, settle, Render (+ tests)
scripts/      deploy.sh, demo.sh
docs/         demo.mp4, ARCHITECTURE.md
```

## License

[MIT](LICENSE). Copyright (c) 2026 SolWhale Labs.

## Contact

The public repository is [github.com/solwhalelabs/tabtally](https://github.com/solwhalelabs/tabtally), under [SolWhale Labs](https://github.com/solwhalelabs). Open an issue there.
