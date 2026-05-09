---
name: boy-scout-migrate-to-nested-substructs
description: Migrate `@ViewBuilder` computed properties and parameter-taking `@ViewBuilder` funcs into nested SwiftUI struct subviews so that SwiftUI can compare inputs and skip unchanged subtrees during parent re-evaluations. Use boy-scout style — whenever editing a SwiftUI file that contains an `@ViewBuilder` member, migrate it as part of the change. Trigger when the user asks to migrate `@ViewBuilder`, refactor a SwiftUI view, optimize re-renders, reduce body executions, or when they reference @ViewBuilder, extract subviews, nested structs, or this skill by name.
---

# Boy-Scout Migrate to Nested Substructs

Migrate `@ViewBuilder` properties and parameter-taking `@ViewBuilder` funcs to nested SwiftUI structs. The grounding measurements for this skill live alongside it in `NestedSubviewsBenchmark/PROPOSAL.md`; do not re-derive them.

## Rule of thumb

**When editing a SwiftUI view file, migrate every `@ViewBuilder` member you see.** Treat any `@ViewBuilder var foo: some View` or `@ViewBuilder func foo(...) -> some View` as a refactor candidate the same way you would treat a deprecated API.

This is a boy-scout rule: do not open a separate PR. Migrate the members you encounter while editing nearby code.

## Why

A `@ViewBuilder` member is inlined into the parent view's body. When the parent body re-runs — for any reason, including state that the member does not read — the member's expression tree is rebuilt from scratch.

A struct subview, by contrast, is a value SwiftUI can compare. If its inputs match the previous instance, SwiftUI skips its `body`. The benchmark in this repo shows this empirically: the synthetic 8-subview surface re-runs **all eight subviews on every parent tick** with `@ViewBuilder`, versus **zero** with nested structs.

## Carve-outs (do NOT migrate)

Migrate everything except these three cases:

1. **Trivial inline conditional that returns multiple view types.** When the only purpose of `@ViewBuilder` is to enable an `if`/`switch` that returns different concrete types, leave it. There is no struct equivalent that is simpler.
   ```swift
   @ViewBuilder
   private var statusIcon: some View {
       if isLoading { ProgressView() } else { Image(systemName: "checkmark") }
   }
   ```
2. **`@ViewBuilder` content parameter on a container view.**
   ```swift
   struct Card<Content: View>: View {
       @ViewBuilder let content: Content
       var body: some View { content.padding() }
   }
   ```
   This is the recommended container pattern, not a smell.
3. **Single-line wrapper around a single concrete view type.** A property that returns one `Text(...)` with one modifier is not worth a struct.

Everything else — section composers, headers with state, list rows built inline, parameter-taking helpers — gets migrated.

## Migration recipe

For each `@ViewBuilder` member, perform these steps in order:

1. **Identify the inputs.** Every value the body reads from the enclosing view: stored properties, `@State` projections, environment values, model fields. The struct version takes these as `let` properties.
2. **Identify the parameters.** For a `@ViewBuilder func foo(a: A, b: B) -> some View`, the struct takes `let a: A; let b: B`.
3. **Pick a name.** Use a descriptive type name: `BalanceHeader`, `TransactionRow`, not `Subview1`.
4. **Pick a placement.** Default to a `private struct` at file scope. If the screen is large enough that namespacing matters, group siblings under `extension <ParentView>` — this is purely organisational and has no runtime effect.
5. **Move the body verbatim.** Do not change behaviour as part of the migration.
6. **Replace the call site.** `subview1` → `BalanceHeader(...)`. The argument list mirrors the new struct's stored properties.
7. **Re-run any tests** that exercise the screen.

## Worked example

### Before

```swift
struct AccountDashboard: View {
    @State private var model = AccountModel()

    var body: some View {
        VStack {
            balanceHeader
            transactionsList(model.transactions)
        }
    }

    @ViewBuilder
    private var balanceHeader: some View {
        VStack {
            Text("Balance").font(.caption)
            Text(model.balance.formatted(.currency(code: "EUR")))
        }
    }

    @ViewBuilder
    private func transactionsList(_ transactions: [Transaction]) -> some View {
        LazyVStack {
            ForEach(transactions) { TransactionRow(transaction: $0) }
        }
    }
}
```

### After

```swift
struct AccountDashboard: View {
    @State private var model = AccountModel()

    var body: some View {
        VStack {
            BalanceHeader(balance: model.balance)
            TransactionsList(transactions: model.transactions)
        }
    }
}

private struct BalanceHeader: View {
    let balance: Decimal

    var body: some View {
        VStack {
            Text("Balance").font(.caption)
            Text(balance.formatted(.currency(code: "EUR")))
        }
    }
}

private struct TransactionsList: View {
    let transactions: [Transaction]

    var body: some View {
        LazyVStack {
            ForEach(transactions) { TransactionRow(transaction: $0) }
        }
    }
}
```

Now any change to `model.parentTick` (or any other unrelated state) re-runs `AccountDashboard.body` but **not** `BalanceHeader.body` or `TransactionsList.body`, because their inputs did not change.

## Detection checklist

Apply this checklist while reading SwiftUI files:

- [ ] Any `@ViewBuilder` `var` or `func` that is **not** one of the three carve-outs above? → migrate
- [ ] Any computed `var foo: some View` that returns more than a single line and is not a carve-out? → consider migrating (the same diff-skipping argument applies; the `@ViewBuilder` attribute is incidental)
- [ ] Any `@ViewBuilder func` that takes parameters? → always migrate (highest-impact case — SwiftUI cannot diff function-call closures, only structs)

## Common mistakes

- **Capturing the parent view via `self`.** The new struct must not implicitly close over the parent. If you used `self.model` inside the body, pass `model` (or just the slice you need) as a stored property.
- **Accidentally widening inputs.** Only pass the slice the body actually reads. Passing the full `@Bindable model` defeats the purpose because *any* model field change will invalidate the struct.
- **Dropping `@Bindable` for two-way bindings.** If the original `@ViewBuilder` member created bindings via `$model.foo`, the new struct needs `@Bindable var model: AccountModel` (or the specific `@Binding<T>` slice).
- **Migrating a carve-out.** A single-`Text` wrapper or a `@ViewBuilder content` container parameter does not benefit. Skip.

## Verification

After a migration, run the body-count benchmark on the affected screen (see `tools/run_benchmarks.sh` in this repo) for a "before vs after" view-by-view counter delta. A successful migration shows zero counts on the migrated structs during scenarios that change unrelated state.

## Reference

- `PROPOSAL.md` — empirical body-execution numbers grounding this rule
- `references/state-management.md` and `references/view-structure.md` in `~/.cursor/skills/swiftui-expert-skill/` — surrounding SwiftUI guidance
