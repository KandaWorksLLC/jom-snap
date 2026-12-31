// Empty stand-ins for Apple frameworks, only for tools/linux-check/check.sh. Never part of the app.
import Foundation
extension ProcessInfo.ThermalState { var name: String { "" } }
enum PHAccessLevel { case addOnly, readWrite }; enum PHAuthorizationStatus { case authorized, limited, denied }
final class PHPhotoLibrary { static func requestAuthorization(for: PHAccessLevel, handler: @escaping (PHAuthorizationStatus) -> Void) {}; static func shared() -> PHPhotoLibrary { fatalError() }; func performChanges(_ f: @escaping () -> Void, completionHandler: ((Bool, Error?) -> Void)? = nil) {} }
final class PHAssetChangeRequest { @discardableResult static func creationRequestForAsset(from: UIImage) -> PHAssetChangeRequest { fatalError() } }
