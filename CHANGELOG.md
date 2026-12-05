## 2.0.0-dev.1

### ⚠️ Major Release / Complete API Redesign

Version `2.0.0` is a major architectural release featuring a complete, end-to-end redesign of the
`an_state` API for enhanced ergonomics, consistency, and alignment across Widgets and ViewModels.

### 🚀 Key Improvements & New Features

- **Streamlined State Initializers**: Introduced `.asStateOf`, `.asStateOfNullable`,
  `.asStateOfAsyncData`, and `ValueNotifier.asStateOfMutable` extensions on values,
  collections, and `ValueNotifier` to cleanly instantiate `RStateOf` factories.
- **Unified Factory Functions**: Added top-level factory builders `stateOfValue`,
  `stateOfComputation` (`stateOfComputed`), `stateOfMutableComputation`
  (`stateOfMutableComputed`), `stateOfRefreshable`, `stateOfRefreshablePager`, `stateOfList`,
  `stateOfMap`, `stateOfSet`, `stateOfNull` (`nullAsStateOf`), `stateOfAsyncDataLoading`,
  `stateOfAsync`, `stateOfAsyncData`, and `stateOfChangeNotifier` returning `RStateOf<S>`.
- **ViewModel Lifecycle Binding**: Unified `stateOf(stateOf)` and `useEffect(action)` extensions
  on `ViewModel` for seamless lifecycle-aware state scoping and side-effect management.
- **Widget State Persistence**: Enhanced `rememberState(stateOf, {onCreate, onDispose, listen, key})`
  and `listenReactiveStates(computer, {key})` on `BuildContext` for Compose-like local state
  persistence and observation.
- **Refreshable & Pager Stability**: Fixed `RefreshablePagerState` `first` page tracking in
  `pages`, non-mutating list updates in `loadNextPage()`, cancellation guards, `untracked`
  isolation for `autoRefreshEffect` / `autoReloadEffect`, unified `AsyncData` error handling in
  `loadNextPage()` (via `toDataError`), reference cleanup in `finally`, and `initialAllowNull`
  support for nullable `RefreshableState<T>`.
- **AsyncData & Error Handling Refinements**: Split read-only getters into
  `BaseAsyncDataStateExt` on `BaseState<AsyncData<T>>` (enabling `isLoading`, `dataOrNull`, etc. on
  `stateOfAsyncData`), added eager `onError` signature validation in `stateOfAsync` /
  `stateOfAsyncData`, added `initialAllowNull` support in `stateOfAsyncData`, and forwarded
  unhandled `stateOfAsync` errors to `Zone.current`.
- **Comprehensive Chinese KDoc & Documentation**: Added thorough documentation and updated all code
  examples across the codebase and README.

### 🔨 Breaking Changes

- Replaced legacy `asNullableStateOf` with `.asStateOfNullable` and `ValueNotifier.asStateOf` /
  `.asStateOfMutable`.
- Removed redundant `asStateComputation`, `asNullableStateComputation`, `nullAsStateComputation`,
  `expensiveComputation`, `valueNotifierComputation` (use `ValueNotifier.asStateOf` instead), and
  `stateOfAsyncData(value)` (use `.asStateOfAsyncData` instead); refactored `asyncComputation`,
  `asyncDataComputation`, and `changeNotifierComputation` into `stateOfAsync`, `stateOfAsyncData`,
  and `stateOfChangeNotifier` returning `RStateOf`.
- Removed `rememberRefreshableState`, `rememberRefreshablePagerState`, `stateRefreshableOf`, and
  `stateRefreshablePagerOf`; unified instantiation through `stateOfRefreshable` and
  `stateOfRefreshablePager` with `stateOf(...)` / `rememberState(...)`.
- Stricter type constraints and improved null-safety across all state initializers and reactive
  builders.

## 1.4.2

* Support `FutureOr` return type in `reloader` and `pageLoader` functions for `RefreshableState` and
  `RefreshablePagerState`

## 1.4.1

* Add `autoLoad` parameter (`true`: `reloadData()`, `false`: `refreshData()`, `null`: disable) to
  `RefreshableState` and `RefreshablePagerState`

## 1.4.0

* Add `RefreshableState<T>` for refreshable async data state management with `refreshData()` and
  `reloadData()`
* Add `RefreshablePagerState<T, K, Pager>` for paginated refreshable state management with
  `loadNextPage()`, `refreshData()`, `reloadData()`, and `pages` getter
* Add `rememberRefreshableState` and `rememberRefreshablePagerState` extensions on `BuildContext`
* Add `stateRefreshableOf` and `stateRefreshablePagerOf` extensions on `ViewModel`

## 1.3.1

* Add `asNullableStateOf` extension getter for `Map` and `ValueNotifier`
* Add `nullAsStateOf<T>()` helper function for initializing nullable state with `null`

## 1.3.0

* Add extension getters (`asStateOf`, `asNullableStateOf`) for `Object`, `List`, `Set`, `Map`, and
  `ValueNotifier`
* Refactor `stateOfValueNotifier` parameter from required named parameter to positional parameter
* Upgrade `an_reactive_state` to `^1.2.0`
* Make `cancellable` parameter optional across `BaseState`, `RState`, `ComputedState`, and
  `effect()`

## 1.2.0

* add AsyncDataStateExt
* and listenReactiveStates

## 1.1.0

* add stateOfAsyncData

## 1.0.0

* First version release
