import Defaults
import Foundation

// How long unpinned items of one content kind stay in history,
// counted from the last time they were copied.
enum Retention: String, CaseIterable, Identifiable, CustomStringConvertible, Defaults.Serializable {
  case day
  case week
  case month
  case threeMonths
  case sixMonths
  case forever

  var id: Self { self }

  var duration: TimeInterval? {
    let day: TimeInterval = 24 * 60 * 60
    switch self {
    case .day: return day
    case .week: return 7 * day
    case .month: return 30 * day
    case .threeMonths: return 91 * day
    case .sixMonths: return 182 * day
    case .forever: return nil
    }
  }

  var description: String {
    switch self {
    case .day: return NSLocalizedString("RetentionDay", tableName: "StorageSettings", comment: "")
    case .week: return NSLocalizedString("RetentionWeek", tableName: "StorageSettings", comment: "")
    case .month: return NSLocalizedString("RetentionMonth", tableName: "StorageSettings", comment: "")
    case .threeMonths: return NSLocalizedString("RetentionThreeMonths", tableName: "StorageSettings", comment: "")
    case .sixMonths: return NSLocalizedString("RetentionSixMonths", tableName: "StorageSettings", comment: "")
    case .forever: return NSLocalizedString("RetentionForever", tableName: "StorageSettings", comment: "")
    }
  }
}
