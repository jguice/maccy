import AppKit.NSPasteboard
import Foundation
import SwiftData

@Model
class HistoryItemContent {
  var type: String = ""
  // Large values are kept in files next to the store and only load when read,
  // so loading the history doesn't pull every image into memory.
  @Attribute(.externalStorage)
  var value: Data?

  @Relationship
  var item: HistoryItem?

  init(type: String, value: Data? = nil) {
    self.type = type
    self.value = value
  }

  // Reads image values through a short-lived context, so their bytes are
  // freed once the caller is done instead of staying on this model for good.
  // Unsaved or edited contents only have their value in this context.
  func readValue() -> Data? {
    guard StorageType.images.types.contains(NSPasteboard.PasteboardType(type)),
          !hasChanges,
          let container = modelContext?.container else {
      return value
    }

    let id = persistentModelID
    return autoreleasepool {
      let context = ModelContext(container)
      let descriptor = FetchDescriptor<HistoryItemContent>(predicate: #Predicate { $0.persistentModelID == id })
      return (try? context.fetch(descriptor).first)?.value
    }
  }
}
