// Empty stand-ins for Apple frameworks, only for tools/linux-check/check.sh. Never part of the app.
import Foundation
struct CGVector { var dx: CGFloat; var dy: CGFloat; static let zero = CGVector(dx: 0, dy: 0) }
enum CGLineCap { case butt, round, square }; enum CGLineJoin { case miter, round, bevel }
struct CGAffineTransform { init() {}; init(translationX: CGFloat, y: CGFloat) {}; init(scaleX: CGFloat, y: CGFloat) {}; init(rotationAngle: CGFloat) {}; static let identity = Self(); func scaledBy(x: CGFloat, y: CGFloat) -> Self { self }; func translatedBy(x: CGFloat, y: CGFloat) -> Self { self }; func rotated(by: CGFloat) -> Self { self }; init(a: CGFloat, b: CGFloat, c: CGFloat, d: CGFloat, tx: CGFloat, ty: CGFloat) {} }
final class CGColor {}
final class CGColorSpace { enum Model { case rgb, monochrome }; var model: Model { .rgb }; static let sRGB = "" as NSString; init?(name: NSString) {} ; init(x: Int) {} }
func CGColorSpaceCreateDeviceRGB() -> CGColorSpace { CGColorSpace(x: 0) }
final class CGImage { var width = 0, height = 0; var colorSpace: CGColorSpace?; func cropping(to: CGRect) -> CGImage? { nil }; var bytesPerRow = 0 }
enum CGImageAlphaInfo: UInt32 { case premultipliedLast = 1, premultipliedFirst, noneSkipFirst, noneSkipLast }
enum CGInterpolationQuality { case none, low, medium, high }
struct CGGradientDrawingOptions: OptionSet { let rawValue: Int }
final class CFArray {}
extension Array { }
func as_CFArray(_ a: [Any]) -> CFArray { CFArray() }
final class CGGradient { init?(colorsSpace: CGColorSpace?, colors: CFArray, locations: [CGFloat]?) {} }
final class CGPath { init(roundedRect: CGRect, cornerWidth: CGFloat, cornerHeight: CGFloat, transform: UnsafePointer<CGAffineTransform>?) {} }
final class CGContext { init?(data: UnsafeMutableRawPointer?, width: Int, height: Int, bitsPerComponent: Int, bytesPerRow: Int, space: CGColorSpace, bitmapInfo: UInt32) {}
 var data: UnsafeMutableRawPointer? { nil }; var interpolationQuality: CGInterpolationQuality = .high; func draw(_ i: CGImage, in: CGRect) {}; func makeImage() -> CGImage? { nil }
 func translateBy(x: CGFloat, y: CGFloat) {}; func scaleBy(x: CGFloat, y: CGFloat) {}; func rotate(by: CGFloat) {}; func setLineCap(_ c: CGLineCap) {}; func setStrokeColor(_ c: CGColor) {}; func setLineWidth(_ w: CGFloat) {}; func move(to: CGPoint) {}; func addLine(to: CGPoint) {}; func strokePath() {}; func addPath(_ p: CGPath) {}; func fillPath() {}; func fill(_ r: CGRect) {}; func drawLinearGradient(_ g: CGGradient, start: CGPoint, end: CGPoint, options: CGGradientDrawingOptions) {}; func concatenate(_ t: CGAffineTransform) {} }
final class UIColor { init(red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat) {}; var cgColor: CGColor { CGColor() }; func setFill() {}; static let black = UIColor(red: 0, green: 0, blue: 0, alpha: 1), white = black }
final class UIImage { enum Orientation { case up }; init?(named: String) {}; init?(data: Data) {}; init(cgImage: CGImage) {}; init(cgImage: CGImage, scale: CGFloat, orientation: Orientation) {}; var cgImage: CGImage? { nil }; func jpegData(compressionQuality: CGFloat) -> Data? { nil }; func heicData() -> Data? { nil }; func preparingForDisplay() -> UIImage? { nil }; var size: CGSize { .zero } }
final class UIGraphicsImageRendererFormat { var scale: CGFloat = 1; var opaque = false }
struct UIGraphicsImageRendererContext { var cgContext: CGContext }
final class UIGraphicsImageRenderer { init(size: CGSize, format: UIGraphicsImageRendererFormat) {}; func image(_ f: (UIGraphicsImageRendererContext) -> Void) -> UIImage { fatalError() } }
final class UIApplication { static let openSettingsURLString = ""; var connectedScenes: Set<UIScene> = []; func open(_ u: URL) {}; static let shared = UIApplication(); var isIdleTimerDisabled = false }
final class CVPixelBuffer {}; typealias CVImageBuffer = CVPixelBuffer
struct CVPixelBufferLockFlags: OptionSet { let rawValue: Int; static let readOnly = Self(rawValue: 1) }
@discardableResult func CVPixelBufferLockBaseAddress(_ b: CVPixelBuffer, _ f: CVPixelBufferLockFlags) -> Int32 { 0 }
@discardableResult func CVPixelBufferUnlockBaseAddress(_ b: CVPixelBuffer, _ f: CVPixelBufferLockFlags) -> Int32 { 0 }
func CVPixelBufferGetBaseAddress(_ b: CVPixelBuffer) -> UnsafeMutableRawPointer? { nil }
func CVPixelBufferGetWidth(_ b: CVPixelBuffer) -> Int { 0 }; func CVPixelBufferGetHeight(_ b: CVPixelBuffer) -> Int { 0 }; func CVPixelBufferGetBytesPerRow(_ b: CVPixelBuffer) -> Int { 0 }
let kCVPixelFormatType_OneComponent8: UInt32 = 0, kCVPixelFormatType_32BGRA: UInt32 = 1
let kCVPixelBufferPixelFormatTypeKey = NSString(string: "")
func CACurrentMediaTime() -> Double { 0 }
final class DGHolder {}
class VNRequest { required init() {}; }
class VNObservation {}
struct VNConfidenceStub {}
final class VNRecognizedPoint { var location: CGPoint = .zero; var confidence: Float = 0 }
final class VNHumanBodyPoseObservation: VNObservation { enum JointName: Hashable { case nose, leftEye, rightEye, leftEar, rightEar, neck, leftShoulder, rightShoulder, leftElbow, rightElbow, leftWrist, rightWrist, root, leftHip, rightHip, leftKnee, rightKnee, leftAnkle, rightAnkle }; enum G { case all }; func recognizedPoints(_ g: G) throws -> [JointName: VNRecognizedPoint] { [:] } }
final class VNFaceLandmarkRegion2D { var normalizedPoints: [CGPoint] = []; var pointCount = 0; func pointsInImage(imageSize: CGSize) -> [CGPoint] { [] } }
final class VNFaceLandmarks2D { var innerLips: VNFaceLandmarkRegion2D?, leftEye: VNFaceLandmarkRegion2D?, rightEye: VNFaceLandmarkRegion2D?, leftPupil: VNFaceLandmarkRegion2D?, rightPupil: VNFaceLandmarkRegion2D?, outerLips: VNFaceLandmarkRegion2D? }
final class VNFaceObservation: VNObservation { var boundingBox: CGRect = .zero; var landmarks: VNFaceLandmarks2D?; var roll: NSNumber?, yaw: NSNumber?; var faceCaptureQuality: Float? }
final class VNInstanceMaskObservation: VNObservation { var instanceMask = CVPixelBuffer() }
final class VNPixelBufferObservation: VNObservation { var pixelBuffer = CVPixelBuffer() }
final class VNDetectHumanBodyPoseRequest: VNRequest { var results: [VNHumanBodyPoseObservation]? }
final class VNDetectFaceLandmarksRequest: VNRequest { var results: [VNFaceObservation]?; var inputFaceObservations: [VNFaceObservation]? }
final class VNDetectFaceRectanglesRequest: VNRequest { var results: [VNFaceObservation]? }
final class VNDetectFaceCaptureQualityRequest: VNRequest { var results: [VNFaceObservation]?; var inputFaceObservations: [VNFaceObservation]? }
final class VNGeneratePersonInstanceMaskRequest: VNRequest { var results: [VNInstanceMaskObservation]? }
final class VNGeneratePersonSegmentationRequest: VNRequest { enum QualityLevel: UInt { case accurate, balanced, fast }; var qualityLevel: QualityLevel = .fast; var outputPixelFormat: UInt32 = 0; var results: [VNPixelBufferObservation]? }
enum CGImagePropertyOrientation { case up, right, left, down }
struct VNImageOption: Hashable {}
final class VNImageRequestHandler { init(cgImage: CGImage, orientation: CGImagePropertyOrientation, options: [VNImageOption: Any]) {}; init(cvPixelBuffer: CVPixelBuffer, orientation: CGImagePropertyOrientation, options: [VNImageOption: Any]) {}; func perform(_ r: [VNRequest]) throws {} }
// The parts of the app that aren't checked here.
enum Diagnostics { static func log(_ s: String) {}; static var lastCrash: Date?; static func start() {}; static var lastCrashText: String { "" }; static var files: [URL] { [] }; static var logFile: URL { fatalError() }; static var logFiles: [URL] { [] } }
final class SoundFX { static let shared = SoundFX(); func riser(duration: Double) {}; func tick() {}; func shutter() {}; func thunder() {}; func zap() {}; func jom(_ s: Int) {}; func charge(_ s: Int) {}; func dance() {}; func freeze() {}; func turning() {}; func plus(_ p: Int) {}; func minus() {}; func hit() {}; func good() {}; func chime() {}; func beat(accent: Bool) {}; func say(_ t: String, malay: Bool = false) {} }
final class Music: ObservableObject { @Published var track: Track?; @Published var enabled = true; enum Track { case title, lobby, results, fanfare, factory, house, awake, boss }; static let shared = Music(); func cue(_ t: Track?, intro: Track? = nil, level: Float = 1, held: Bool = false) {} }
enum OrientationLock { static func refresh() {} }
final class AVCaptureDevice { enum S { case authorized, notDetermined, denied, restricted }; enum M { case video }; static func authorizationStatus(for: M) -> S { .authorized }; static func requestAccess(for: M, completionHandler: @escaping (Bool) -> Void) {}; final class SystemPressureState { enum Level { case nominal, fair, serious, critical, shutdown } } }
final class CameraManager { var onFrame: ((CGImage, [Pose], Double?) -> Void)?; var onPressure: ((AVCaptureDevice.SystemPressureState.Level) -> Void)?; func start(_ c: CameraChoice, mirror: Bool, rotation: Int) {}; func stop() {}; func setFastShutter(_ b: Bool) {}; func capturePhoto(largest: Bool = false, _ d: @escaping (CGImage?) -> Void) {}; func setCoolDown(_ b: Bool) {} }
extension ProcessInfo { enum ThermalState: Int { case nominal, fair, serious, critical }; var thermalState: ThermalState { .nominal }; static let thermalStateDidChangeNotification = Notification.Name("t") }
extension RunLoop.Mode { }
extension Array { var cf: CFArray { CFArray() } }
