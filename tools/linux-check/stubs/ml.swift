// Empty stand-ins for Apple frameworks, only for tools/linux-check/check.sh. Never part of the app.
import Foundation
final class MLModelConfiguration { enum CU { case all, cpuAndNeuralEngine, cpuOnly, cpuAndGPU }; var computeUnits: CU = .all }
final class MLMultiArray { var count = 0; subscript(i: Int) -> NSNumber { 0 } ; enum T { case float32, float16, double }; var dataType: T = .float32; var dataPointer: UnsafeMutableRawPointer { fatalError() } }
final class MLFeatureValue { var multiArrayValue: MLMultiArray? }
final class MLModel { init(contentsOf: URL, configuration: MLModelConfiguration = .init()) throws {} }
final class VNCoreMLModel { init(for: MLModel) throws {} }
final class VNCoreMLFeatureValueObservation: VNObservation { var featureValue = MLFeatureValue() }
enum VNCrop { case scaleFill, centerCrop, scaleFit }
final class VNCoreMLRequest: VNRequest { required init() {}; init(model: VNCoreMLModel) {}; var imageCropAndScaleOption: VNCrop = .scaleFill; var results: [VNObservation]? }
struct CIContextOption: Hashable { static let cacheIntermediates = Self() }
final class CIContext { init(options: [CIContextOption: Any]? = nil) {}; func createCGImage(_ i: CIImage, from: CGRect) -> CGImage? { nil } }
final class CIImage { init(cgImage: CGImage) {}; init(cvPixelBuffer: CVPixelBuffer) {}; var extent: CGRect = .zero; func composited(over: CIImage) -> CIImage { self }; func transformed(by: CGAffineTransform) -> CIImage { self }; func cropped(to: CGRect) -> CIImage { self }; func clampedToExtent() -> CIImage { self } }
final class CIF { var inputImage: CIImage?, outputImage: CIImage?; var noiseLevel: Float = 0, sharpness: Float = 0, saturation: Float = 0, contrast: Float = 0, brightness: Float = 0, levels: Float = 0, edgeIntensity: Float = 0, threshold: Float = 0, radius: Float = 0, intensity: Float = 0 }
enum CIFilter { static func noiseReduction() -> CIF { CIF() }; static func colorControls() -> CIF { CIF() }; static func colorPosterize() -> CIF { CIF() }; static func lineOverlay() -> CIF { CIF() } }
