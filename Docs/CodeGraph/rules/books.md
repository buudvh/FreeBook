# Quy chuẩn: Bộ sưu tập truyện

> Tách nguyên văn từ `rules.md` (1.3.1416), thẩm quyền ngang `rules.md`. File dài: `grep -n "^## "` rồi chỉ đọc mục khớp việc đang làm.

## Book collections: invariants (1.3.328)

These are **binding** for any change touching `BookCollection`, `Book.isPinned`, the Shelf tabs, or the long-press sheet:

1. **A book in a collection is always on the shelf.** Every path that adds membership must set `isOnShelf` (`BookCollectionCoordinator.promoteToShelf`), and every path that clears `isOnShelf` must empty `Book.collections` and clear `isPinned` (`BookTransactionCoordinator.removeFromShelf`, `setOnShelf(false)`, `addBookToShelf(isOnShelf: false)`). The invariant is enforced in the coordinators so no call site has to remember it.
2. **Removing from a collection never removes from the shelf, and deleting a collection never deletes books.** `deleteRule: .nullify` on both ends of the N-N relationship is load-bearing — `.cascade` here means deleting real books. `deleteCollection` also clears `books` by hand before `context.delete` because this is the easiest thing in the feature to get wrong.
3. **The type is `BookCollection`, never `Collection`.** A module-level `Collection` shadows `Swift.Collection` and silently changes what every later generic constraint means.
4. **New SwiftData properties stay additive with defaults.** There is no `VersionedSchema`/`SchemaMigrationPlan`, and `ModelContainer` init failure is `fatalError`, so a non-additive schema change ships an app that cannot launch.
5. **Collection membership and pin state are written only through coordinators.** Views read with `@Query` and handle the returned `Result`; `check_architecture.py` already watches `.isPinned =` for `SCOPED_VIEWS`, and it matches those views **by path substring**, so any new file with `ShelfView` in its path inherits the ban.
6. **Shelf tab indices are a cross-screen contract.** `ShelfView` tabs are Downloads 0, Kệ Sách 1, Bộ Sưu Tập 2, Lịch Sử 3, and `SearchView` posts that integer as `userInfo["shelfTab"]` on `sourceChangedNavigateToShelf`. Both the notification name and the value are bare literals: change one end and navigation silently lands on the wrong tab.
7. **Do not wrap a shelf row in a `Button` and add a long-press on top.** Releasing after the long press still fires the button, which opens the Reader behind the sheet. Use `onTapGesture` + `onLongPressGesture`.
8. **Pin-first ordering is two `filter` passes, not one `sorted`.** `sorted(by:)` is not stable in Swift, so comparing two keys in one pass reshuffles books inside each group; `pinned + unpinned` preserves the `lastReadDate` order the `@Query` already established.
9. **Backup gains entries, never a `BackupScope` case.** Collections and `isPinned` ride along with the mandatory `.books` scope via `library/collections.json`. New non-optional keys in `BackupPayload` records must be `Optional` (or get a hand-written `init(from:)`): Swift's synthesized decoder ignores property defaults, so a plain new key breaks every older archive. Restore is a **merge** — collections matched by case-insensitive name, members attached only when the book exists locally.
