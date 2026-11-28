# TabTally architecture

This note describes how the code in this repository actually works. It is for grant and hackathon reviewers. Claims here are about the current tree and the Onyx deployment checked on 28 November 2026.

## Modules

TabTally is two Gno modules, both declared at language version `gno = "0.9"` in their `gnomod.toml` files, under the same deployer address `g1xvwzrawyfk2t6d460efrtark9nzzqnshv6zdfe`:

| Module | Path | Role |
|---|---|---|
| Pure package | `gno.land/p/g1xvwzrawyfk2t6d460efrtark9nzzqnshv6zdfe/tabtally` | Stateless library: `Ledger`, `Split`, `Plan`. Imports only `errors`. |
| Realm | `gno.land/r/g1xvwzrawyfk2t6d460efrtark9nzzqnshv6zdfe/tabtally` | Stateful contract: tabs, payable `Settle`, gnoweb `Render`. Imports the package above, `gno.land/p/nt/avl/v0`, and chain bankers / runtime. |

The realm may import the package; a pure package may not import a realm. Other realms can import the published package at the path above. As of 28 November 2026 no other live import is known, and this repository does not contain a second realm that uses it.

```mermaid
flowchart LR
  subgraph Package["p/tabtally"]
    Split["Split(amount, weights)"]
    Ledger["Ledger: net balances"]
    Plan["Plan: suggested transfers"]
    Split --> Ledger
    Ledger --> Plan
  end
  subgraph Realm["r/tabtally"]
    API["CreateTab, AddExpense, VoidExpense, Settle"]
    Store["AVL: tabs, byMember"]
    Pages["Render: home, tab, member"]
  end
  API --> Ledger
  API --> Store
  Store --> Pages
  Plan --> Pages
```

## Ledger invariants

Amounts are integers in the smallest coin unit (`ugnot` in the realm). A positive `Net` means the member is owed money; a negative `Net` means they owe.

**Exact splits.** `Split` in `p/tabtally/split.gno` uses the largest-remainder method: each part gets `amount * weight / total`, then leftover units are given one at a time to the part with the largest remainder. Ties go to the earlier part, so the result is deterministic. The parts always add up to `amount`. Weights must be positive. A safety cap rejects weights or amounts above `1<<31` so that `amount * weight` stays inside `int64`.

**Books balance.** `AddExpense` credits the payer by the full amount and debits each participant by their share. `AddPayment` moves `amount` from a debtor to a creditor. `Ledger.Check` asserts that the sum of all nets is zero. `Revert` undoes an expense by reversing those same adjustments.

**Settlement plan.** `Plan` repeatedly matches the biggest remaining debtor with the biggest remaining creditor and transfers `min(-debt, credit)`. Each transfer zeros at least one balance, so a group of *n* people never needs more than *n−1* transfers. Ties are broken by member order, so the plan is deterministic. Because *k* nonzero balances that sum to zero cannot be cleared in fewer than *k−1* transfers, this also achieves the minimum number of transfers.

**Payment rules.** `AddPayment` rejects a non-positive amount, a self-payment, a non-member, a payer whose net is not negative, a recipient whose net is not positive, and an amount larger than either the debt or the credit. Those are the rules the realm relies on before it forwards coins.

`MaxMembers` is 16. `New` also rejects fewer than two members and duplicate addresses.

## Realm surface

Exported functions, all in `r/tabtally/tabtally.gno`:

- `CreateTab(name, members string) int` — parses a CSV of addresses, prepends the caller if missing, and stores a new tab. Panics on an empty name, an invalid address, a failed `New`, or a member already in `maxTabsPerUser` (50) tabs.
- `AddExpense(tabID, desc, amount, participants, weights) int` — members only. Empty `participants` means everyone on the tab; empty `weights` means an equal split. The expense id is `len(Expenses)+1`.
- `VoidExpense(tabID, expenseID)` — payer only, and only while `len(Payments) == 0`. Marks the expense voided and calls `Ledger.Revert`.
- `Settle(tabID, to)` — payable. See below.
- `Render(path string) string` — gnoweb routes `""`, `tab/<id>`, `member/<g1…>`.

Stored state: an AVL tree of tabs keyed by a zero-padded id, an AVL tree of tab ids by member, `lastID`, and `totalSettled` (lifetime ugnot successfully forwarded). Each `Tab` holds a `Ledger`, a slice of expenses and a slice of payments.

Caps, from the realm source: `maxNameLen = 60`, `maxDescLen = 120`, `maxExpenses = 200`, `maxPayments = 400`, `maxTabsPerUser = 50`.

`clean` trims user text to those lengths, collapses newlines to spaces, drops control characters, and replaces markdown, HTML and link punctuation (pipes, brackets, angle brackets, backticks, `*`, `_`, `#`, parentheses, `!`, backslashes, and the substring `://`) with spaces. It is applied to tab names, expense descriptions, and some error fragments before they are shown.

### Settle

```text
1. Require cur.Previous().IsUserCall().
2. Require unsafe.OriginSend() is exactly one coin, denom "ugnot", amount > 0.
3. Require the tab exists and is under the payment cap.
4. Ledger.AddPayment(from, to, amount)  // effects first
5. Append a Payment record; add amount to totalSettled.
6. banker.BankerTypeRealmSend: send the attached coins from the realm to `to`.
```

If step 4 (or any earlier check) panics, later steps do not run and the transaction does not commit. The “coins come back” wording in the product copy is this revert behaviour, not a second refund path. The `IsUserCall` guard is in source; there is no unit test that drives a non-user caller.

`TestSettleForwardsCoins` issues coins to the realm, sets `OriginSend`, calls `Settle`, and asserts the recipient’s balance equals the amount and the realm’s `ugnot` balance is zero. It also asserts that a second payment by a settled debtor, an overpay, a payment to someone not owed, a wrong denom, and a missing send all abort, and that `VoidExpense` is rejected once a payment exists.

## Rendered UI

`Render` is the product UI. There is no other front end in this repository.

- Home: short explanation, Create-tab help link, up to ten most recent tabs (id descending) with member and expense counts and an “open” / “settled” label, plus `lastID` and `totalSettled`.
- Tab: name, id, created date, owner, a balances table, the `Plan()` transfers with pre-filled Settle help links (`$help&func=Settle&tabID=…&to=…&.send=…ugnot`), expenses (newest first, voided rows struck through), payment history, and an Add-expense help link.
- Member: every tab that address belongs to, with that member’s net on each, and a sum labelled “Overall”.

Unknown routes and bad ids return a short “Not found” page.

## Tests

Run from the repository root with the Gno toolchain (checked with gno v1.8.0 on 28 November 2026):

```sh
gno test ./...
gno lint ./...
```

| Test | File | What it shows |
|---|---|---|
| `TestNewValidation` | `p/tabtally/ledger_test.gno` | min/max members, duplicates |
| `TestSplitExact` | same | 100 split three ways is 34, 33, 33; 10 split 3:1 is 8 and 2; bad inputs |
| `TestSplitNeverLeavesDust` | same | for amounts 1–200 and 1–7 parts, shares sum to the amount |
| `TestExpenseAndPlan` | same | Alice 90 / Bob 30 case; plan is 45 then 15; books check; following the plan settles |
| `TestWeightedExpense` | same | weights 1,3 on 100 → 25 and 75 |
| `TestExpenseValidation` | same | amount, membership, empty/duplicate participants, weight mismatch; books unchanged |
| `TestPaymentRules` | same | self-pay, not creditor, not debtor, overpay, zero; a valid 30-unit payment |
| `TestRevert` | same | revert returns the ledger to settled |
| `TestPlanAlwaysSettles` | same | 40 deterministic pseudo-random rounds: `Check` holds, `len(Plan) <= n-1`, following the plan settles |
| `TestCreateTab` | `r/tabtally/tabtally_test.gno` | three-member tab, empty name, bad address, single-member rejected |
| `TestExpensesAndRender` | same | 90 + 30 GNOT demo numbers, plan text, markdown sanitising, stranger cannot add, only payer can void |
| `TestWeights` | same | realm CSV weights `1,3`, invalid and mismatched weights abort |
| `TestSettleForwardsCoins` | same | coins arrive at the recipient, realm balance 0, void-after-pay and payment-rule aborts, “All settled” |
| `TestRenderRoutes` | same | home, missing tab, bad id, unknown path, member page, invalid address |
| `TestFormatting` | same | `gnot` / `signed` formatting and `clean` |

Not covered by a dedicated test: the `IsUserCall` guard, the 16-member, 50-tab, 200-expense and 400-payment caps in the realm (the library tests the 16-member cap), and an explicit post-abort balance assertion for attached coins.

## Deployment and demo

Both modules were added on Onyx (`onyx-1`) on 28 November 2026:

- Package: block 1472406 at 09:37:14 UTC, tx `pqvgIj6vWJtsN1+o1Mv0JRVw9gh5VhxpTSOYdPeUgFc=`, `success:true`. [RPC](https://rpc.onyx.testnets.gno.land/tx?hash=0xA6ABE0223EAF589B6C375FA8D4CBF4251570F60879561C694D239874F7948057)
- Realm: block 1472411 at 09:37:31 UTC, tx `/be+Uim/NxPy7izLS6K0uPPhv4S9Ismk3QejJ9FqZog=`, `success:true`. [RPC](https://rpc.onyx.testnets.gno.land/tx?hash=0xFDB7BE5229BF3713F2EE2CCB4BA2B4B8F3E1BF84BD22C9A4DD07A327D16A6688)

The live demo tab `#1` (“Lisbon trip”) was then created by the deployer, with two further members. Expenses and payments match `scripts/demo.sh` (9 GNOT hotel, 3 GNOT taxi, settlements of 4.5 and 1.5 GNOT). The hotel description in the script is `Hotel (2 nights)`; parentheses are stripped by `clean`, so gnoweb shows `Hotel 2 nights`. On 28 November 2026 the home page reported one tab and 6 GNOT settled through the realm.

`scripts/deploy.sh` and `scripts/demo.sh` talk to `https://rpc.onyx.testnets.gno.land:443` with `gnokey`. They read a password from `GNOKEY_PW_FILE` and keys from `GNOKEY_HOME`. Those paths are gitignored (`keys/`, `*.mnemonic`, `pw.txt`, `.env`). Do not commit them. The scripts are testnet-only.

To publish your own copy, change both `module =` lines in `p/tabtally/gnomod.toml` and `r/tabtally/gnomod.toml` (and the matching import in the realm) to your own `g1…` namespace, then run `scripts/deploy.sh` with `NS` set to that address.
