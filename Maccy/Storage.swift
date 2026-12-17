import AppKit.NSPasteboard
import Foundation
import SwiftData

@MainActor
class Storage {
  static let shared = Storage()

  var container: ModelContainer
  var context: ModelContext { container.mainContext }
  var size: String {
    guard let storeSize = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize, storeSize > 1 else {
      return ""
    }

    // Large values live in the external data folder next to the store.
    let externalFiles = FileManager.default.enumerator(at: externalDataURL, includingPropertiesForKeys: [.fileSizeKey])
    let externalSize = (externalFiles?.allObjects as? [URL] ?? [])
      .compactMap { try? $0.resourceValues(forKeys: [.fileSizeKey]).fileSize }
      .reduce(0, +)

    return ByteCountFormatter().string(fromByteCount: Int64(storeSize + externalSize))
  }

  private let url = URL.applicationSupportDirectory.appending(path: "Maccy/Storage.sqlite")
  private let externalDataURL = URL.applicationSupportDirectory.appending(path: "Maccy/.Storage_SUPPORT/_EXTERNAL_DATA")

  init() {
    var config = ModelConfiguration(url: url)

    #if DEBUG
    if AppDelegate.isTesting {
      config = ModelConfiguration(isStoredInMemoryOnly: true)
    }
    #endif

    do {
      container = try ModelContainer(for: HistoryItem.self, configurations: config)
    } catch let error {
      fatalError("Cannot load database: \(error.localizedDescription).")
    }
  }

  func cleanupOrphanedContents() throws -> Int {
    let descriptor = FetchDescriptor<HistoryItemContent>(
      predicate: #Predicate { $0.item == nil }
    )
    let count = try context.fetchCount(descriptor)
    guard count > 0 else {
      return 0
    }

    try context.delete(
      model: HistoryItemContent.self,
      where: #Predicate { $0.item == nil }
    )
    context.processPendingChanges()
    try context.save()

    return count
  }

  // Images saved before `HistoryItemContent.value` used external storage stay
  // inside the store and still load with their row. Replacing each one with a
  // copy writes it to an external file. Runs in batches on short-lived
  // contexts so the bytes don't stay in memory.
  func moveImagesToExternalStorage() throws -> Int {
    let imageTypes = StorageType.images.types.map(\.rawValue)
    let descriptor = FetchDescriptor<HistoryItemContent>(predicate: #Predicate { imageTypes.contains($0.type) })
    let ids = try ModelContext(container).fetchIdentifiers(descriptor)

    for start in stride(from: 0, to: ids.count, by: 50) {
      let batch = Array(ids[start..<min(start + 50, ids.count)])
      try autoreleasepool {
        let context = ModelContext(container)
        let contents = try context.fetch(
          FetchDescriptor<HistoryItemContent>(predicate: #Predicate { batch.contains($0.persistentModelID) })
        )
        for content in contents {
          guard let item = content.item else { continue }
          let copy = HistoryItemContent(type: content.type, value: content.value)
          context.insert(copy)
          copy.item = item
          context.delete(content)
        }
        try context.save()
      }
    }

    return ids.count
  }

  func removeUnpersistableContents() throws -> Int {
    let contents = try context.fetch(FetchDescriptor<HistoryItemContent>())
    let unwanted = contents.filter {
      !Clipboard.shared.isPersistable(NSPasteboard.PasteboardType($0.type))
    }

    guard !unwanted.isEmpty else {
      return 0
    }

    unwanted.forEach(context.delete)
    context.processPendingChanges()
    try context.save()

    return unwanted.count
  }

  // Titles stored before the sanitization in `HistoryItem.generateTitle()` may
  // contain scalars that hang CoreText on macOS 26. Such an item makes Maccy
  // spin at 100% CPU on every launch without ever drawing its window, so the
  // store has to be healed before the history is first rendered.
  // See https://github.com/p0deje/Maccy/issues/1520.
  func sanitizeTitles() throws -> Int {
    let items = try context.fetch(FetchDescriptor<HistoryItem>())
    var count = 0

    for item in items where item.title.containsScalarsUnsafeForTitleLayout {
      item.title = item.title.removingScalarsUnsafeForTitleLayout()
      count += 1
    }

    guard count > 0 else {
      return 0
    }

    context.processPendingChanges()
    try context.save()

    return count
  }
}
