// Empty stand-ins for Apple frameworks, only for tools/linux-check/check.sh. Never part of the app.
import Foundation
protocol View { associatedtype Body: View; @ViewBuilder @MainActor var body: Body { get } }
extension Never: View { var body: Never { fatalError() } }
protocol PV: View where Body == Never {}
extension PV { var body: Never { fatalError() } }
@resultBuilder enum ViewBuilder {
 static func buildBlock() -> EmptyView { EmptyView() }
 static func buildBlock<C: View>(_ c: C) -> C { c }
 static func buildBlock<each C: View>(_ c: repeat each C) -> TupleView<(repeat each C)> { TupleView((repeat each c)) }
 static func buildExpression<C: View>(_ c: C) -> C { c }
 static func buildIf<C: View>(_ c: C?) -> C? { c }
 static func buildEither<T: View, F: View>(first: T) -> _Cond<T, F> { fatalError() }
 static func buildEither<T: View, F: View>(second: F) -> _Cond<T, F> { fatalError() }
 static func buildLimitedAvailability<C: View>(_ c: C) -> AnyView { AnyView(c) }
}
extension Optional: View where Wrapped: View { var body: Never { fatalError() } }
struct _Cond<T: View, F: View>: PV {}
struct TupleView<T>: PV { init(_ t: T) {} }
struct EmptyView: PV {}
struct AnyView: PV { init<V: View>(_ v: V) {} }
struct Mod<C>: PV {}
struct Group<C: View>: PV { init(@ViewBuilder content: () -> C) {} }
struct ForEach<D: RandomAccessCollection, ID: Hashable, C: View>: PV {
 init(_ d: D, id: KeyPath<D.Element, ID>, @ViewBuilder content: @escaping (D.Element) -> C) {} }
extension ForEach where D.Element: Identifiable, ID == D.Element.ID { init(_ d: D, @ViewBuilder content: @escaping (D.Element) -> C) {} }
extension ForEach where D == Range<Int>, ID == Int { init(_ d: Range<Int>, @ViewBuilder content: @escaping (Int) -> C) {} }
struct HorizontalAlignment { static let center = Self(), leading = Self(), trailing = Self() }
struct VerticalAlignment { static let center = Self(), top = Self(), bottom = Self(), firstTextBaseline = Self(), lastTextBaseline = Self() }
struct Alignment { static let center = Self(), leading = Self(), trailing = Self(), top = Self(), bottom = Self(), topLeading = Self(), topTrailing = Self(), bottomLeading = Self(), bottomTrailing = Self() }
struct ZStack<C: View>: PV { init(alignment: Alignment = .center, @ViewBuilder content: () -> C) {} }
struct HStack<C: View>: PV { init(alignment: VerticalAlignment = .center, spacing: CGFloat? = nil, @ViewBuilder content: () -> C) {} }
struct VStack<C: View>: PV { init(alignment: HorizontalAlignment = .center, spacing: CGFloat? = nil, @ViewBuilder content: () -> C) {} }
struct GridItem { enum Size { case fixed(CGFloat), flexible(minimum: CGFloat = 10, maximum: CGFloat = .infinity), adaptive(minimum: CGFloat, maximum: CGFloat = .infinity) }; init(_ s: Size = .flexible(), spacing: CGFloat? = nil, alignment: Alignment? = nil) {} }
struct LazyVGrid<C: View>: PV { init(columns: [GridItem], alignment: HorizontalAlignment = .center, spacing: CGFloat? = nil, @ViewBuilder content: () -> C) {} }
struct Axis { struct Set: OptionSet { let rawValue: Int; static let horizontal = Set(rawValue: 1), vertical = Set(rawValue: 2) } }
struct ScrollView<C: View>: PV { init(_ a: Axis.Set = .vertical, showsIndicators: Bool = true, @ViewBuilder content: () -> C) {} }
struct GeometryProxy { var size: CGSize; var safeAreaInsets: EdgeInsets }
struct EdgeInsets { var top: CGFloat = 0, leading: CGFloat = 0, bottom: CGFloat = 0, trailing: CGFloat = 0 }
struct GeometryReader<C: View>: PV { init(@ViewBuilder content: @escaping (GeometryProxy) -> C) {} }
struct Spacer: PV { init(minLength: CGFloat? = nil) {} }
struct Text: PV { init(_ s: String) {}; init(_ d: Date, style: DateStyle) {}; struct DateStyle { static let date = Self(), time = Self() }
 init(_ d: Date, format: Date.FormatStyle) {}
 func font(_ f: Font?) -> Text { self }; func foregroundColor(_ c: Color?) -> Text { self }
 static func + (a: Text, b: Text) -> Text { a } }
struct Image: PV { init(_ n: String) {}; init(systemName: String) {}; init(uiImage: UIImage) {}; init(decorative: CGImage, scale: CGFloat, orientation: Orientation = .up) {}
 enum Orientation { case up }; enum Interpolation { case none, low, medium, high }; enum TemplateRenderingMode { case template, original }
 func resizable() -> Image { self }; func interpolation(_ i: Interpolation) -> Image { self }; func renderingMode(_ m: TemplateRenderingMode?) -> Image { self } }
struct Angle { var degrees = 0.0, radians = 0.0; static func degrees(_ d: Double) -> Angle { Angle() }; static func radians(_ d: Double) -> Angle { Angle() }; static let zero = Angle() }
struct UnitPoint { var x: CGFloat = 0, y: CGFloat = 0; static let center = Self(), top = Self(), bottom = Self(), leading = Self(), trailing = Self(), topLeading = Self(), topTrailing = Self(), bottomLeading = Self(), bottomTrailing = Self() }
protocol ShapeStyle {}
struct Color: PV, ShapeStyle, Hashable { init(red: Double, green: Double, blue: Double, opacity: Double = 1) {}; init(white: Double, opacity: Double = 1) {}; init(uiColor: UIColor) {}; init(hue: Double, saturation: Double, brightness: Double, opacity: Double = 1) {}
 func opacity(_ d: Double) -> Color { self }
 static let white = Color(white: 1), black = white, clear = white, red = white, green = white, blue = white, yellow = white, orange = white, pink = white, purple = white, gray = white, mint = white, cyan = white, brown = white, primary = white, secondary = white, teal = white, indigo = white }
extension ShapeStyle where Self == Color { static var white: Color { .init(white: 1) }; static var black: Color { .init(white: 1) }; static var clear: Color { .init(white: 1) }; static var red: Color { .init(white: 1) }; static var green: Color { .init(white: 1) }; static var yellow: Color { .init(white: 1) }; static var orange: Color { .init(white: 1) }; static var secondary: Color { .init(white: 1) }; static var gray: Color { .init(white: 1) }; static var blue: Color { .init(white: 1) }; static var cyan: Color { .init(white: 1) } ; static var mint: Color { .init(white: 1) } }
struct Material: ShapeStyle {}; extension ShapeStyle where Self == Material { static var ultraThinMaterial: Material { Material() } }
struct Gradient { struct Stop { init(color: Color, location: CGFloat) {} }; init(colors: [Color]) {}; init(stops: [Stop]) {} }
struct LinearGradient: PV, ShapeStyle { init(colors: [Color], startPoint: UnitPoint, endPoint: UnitPoint) {}; init(stops: [Gradient.Stop], startPoint: UnitPoint, endPoint: UnitPoint) {}; init(gradient: Gradient, startPoint: UnitPoint, endPoint: UnitPoint) {} }
struct RadialGradient: PV, ShapeStyle { init(colors: [Color], center: UnitPoint, startRadius: CGFloat, endRadius: CGFloat) {}; init(stops: [Gradient.Stop], center: UnitPoint, startRadius: CGFloat, endRadius: CGFloat) {}; init(gradient: Gradient, center: UnitPoint, startRadius: CGFloat, endRadius: CGFloat) {} }
struct AngularGradient: PV, ShapeStyle { init(colors: [Color], center: UnitPoint, angle: Angle = .zero) {}; init(colors: [Color], center: UnitPoint, startAngle: Angle, endAngle: Angle) {} }
struct Font { enum Weight { case black, heavy, bold, semibold, medium, regular, light }; enum Design { case rounded, monospaced, `default` }; static func system(size: CGFloat, weight: Weight? = nil, design: Design? = nil) -> Font { Font() }; static let headline = Font(), body = Font(), caption = Font(), title = Font(); func monospacedDigit() -> Font { self }; func weight(_ w: Weight) -> Font { self }; static func custom(_ s: String, size: CGFloat) -> Font { Font() }; static func custom(_ s: String, fixedSize: CGFloat) -> Font { Font() } }
struct StrokeStyle { var lineWidth: CGFloat = 1, lineCap = CGLineCap.butt, lineJoin = CGLineJoin.miter, dash: [CGFloat] = [], dashPhase: CGFloat = 0; init(lineWidth: CGFloat = 1, lineCap: CGLineCap = .butt, lineJoin: CGLineJoin = .miter, miterLimit: CGFloat = 10, dash: [CGFloat] = [], dashPhase: CGFloat = 0) {} }
protocol Shape: View { func path(in r: CGRect) -> Path }
extension Shape { var body: Mod<Self> { Mod() }
 func fill<S: ShapeStyle>(_ s: S, style: FillStyle = FillStyle()) -> Mod<S> { Mod() }; func stroke<S: ShapeStyle>(_ s: S, lineWidth: CGFloat = 1) -> Mod<S> { Mod() }; func stroke<S: ShapeStyle>(_ s: S, style: StrokeStyle) -> Mod<S> { Mod() }; func trim(from: CGFloat = 0, to: CGFloat = 1) -> TS { TS() }; func rotation(_ a: Angle) -> TS { TS() } }
struct FillStyle { init(eoFill: Bool = false, antialiased: Bool = true) {} }
protocol InsettableShape: Shape {}
extension InsettableShape { func strokeBorder<S: ShapeStyle>(_ s: S, lineWidth: CGFloat = 1) -> Mod<S> { Mod() }; func strokeBorder<S: ShapeStyle>(_ s: S, style: StrokeStyle) -> Mod<S> { Mod() } }
struct TS: Shape { func path(in r: CGRect) -> Path { Path() } }
struct Circle: InsettableShape { func path(in r: CGRect) -> Path { Path() } }
struct Ellipse: InsettableShape { func path(in r: CGRect) -> Path { Path() } }
struct Rectangle: InsettableShape { func path(in r: CGRect) -> Path { Path() } }
enum RoundedCornerStyle { case circular, continuous }
struct Capsule: InsettableShape { init(style: RoundedCornerStyle = .continuous) {}; func path(in r: CGRect) -> Path { Path() } }
struct RoundedRectangle: InsettableShape { init(cornerRadius: CGFloat, style: RoundedCornerStyle = .continuous) {}; func path(in r: CGRect) -> Path { Path() } }
struct Path: Shape { init() {}; init(_ f: (inout Path) -> Void) {}; init(_ r: CGRect) {}; init(ellipseIn: CGRect) {}; init(roundedRect: CGRect, cornerRadius: CGFloat, style: RoundedCornerStyle = .continuous) {}; func path(in r: CGRect) -> Path { self }
 mutating func move(to: CGPoint) {}; mutating func addLine(to: CGPoint) {}; mutating func addLines(_ l: [CGPoint]) {}; mutating func addQuadCurve(to: CGPoint, control: CGPoint) {}; mutating func addCurve(to: CGPoint, control1: CGPoint, control2: CGPoint) {}; mutating func closeSubpath() {}; mutating func addEllipse(in: CGRect) {}; mutating func addRect(_ r: CGRect) {}; mutating func addRoundedRect(in: CGRect, cornerSize: CGSize) {}; mutating func addPath(_ p: Path) {}
 mutating func addArc(center: CGPoint, radius: CGFloat, startAngle: Angle, endAngle: Angle, clockwise: Bool) {}
 func applying(_ t: CGAffineTransform) -> Path { self }; func strokedPath(_ s: StrokeStyle) -> Path { self }; var boundingRect: CGRect { .zero }; func trimmedPath(from: CGFloat, to: CGFloat) -> Path { self } }
struct GraphicsContext { struct Shading { static func color(_ c: Color) -> Shading { Shading() }; static func linearGradient(_ g: Gradient, startPoint: CGPoint, endPoint: CGPoint) -> Shading { Shading() }; static func radialGradient(_ g: Gradient, center: CGPoint, startRadius: CGFloat, endRadius: CGFloat) -> Shading { Shading() } }
 struct Filter { static func shadow(color: Color = .black, radius: CGFloat, x: CGFloat = 0, y: CGFloat = 0) -> Filter { Filter() }; static func blur(radius: CGFloat) -> Filter { Filter() } }
 struct BlendMode { static let normal = Self(), destinationOut = Self(), plusLighter = Self(), clear = Self(), screen = Self() }
 struct ClipOptions: OptionSet { let rawValue: Int; static let inverse = ClipOptions(rawValue: 1) }
 struct ResolvedImage { var size: CGSize = .zero }; struct ResolvedText { func measure(in: CGSize) -> CGSize { .zero } }
 var opacity: Double; var blendMode: BlendMode
 func fill(_ p: Path, with s: Shading, style: FillStyle = FillStyle()) {}; func stroke(_ p: Path, with s: Shading, lineWidth: CGFloat = 1) {}; func stroke(_ p: Path, with s: Shading, style: StrokeStyle) {}
 func drawLayer(content: (inout GraphicsContext) throws -> Void) rethrows {}
 mutating func addFilter(_ f: Filter) {}; mutating func translateBy(x: CGFloat, y: CGFloat) {}; mutating func scaleBy(x: CGFloat, y: CGFloat) {}; mutating func rotate(by: Angle) {}; mutating func clip(to: Path, style: FillStyle = FillStyle(), options: ClipOptions = ClipOptions()) {}
 func resolve(_ i: Image) -> ResolvedImage { ResolvedImage() }; func resolve(_ t: Text) -> ResolvedText { ResolvedText() }; func draw(_ i: ResolvedImage, in r: CGRect) {}; func draw(_ i: Image, in r: CGRect) {}; func draw(_ t: ResolvedText, at: CGPoint, anchor: UnitPoint = .center) {}; func draw(_ t: ResolvedText, in: CGRect) {}; func draw(_ t: Text, at: CGPoint, anchor: UnitPoint = .center) {} }
struct Canvas: PV { init(opaque: Bool = false, rendersAsynchronously: Bool = false, renderer: @escaping (inout GraphicsContext, CGSize) -> Void) {} }
struct TLContext { var date: Date }
struct TLSchedule { static let animation = TLSchedule(); static func animation(minimumInterval: Double? = nil, paused: Bool = false) -> TLSchedule { TLSchedule() }; static func periodic(from: Date, by: Double) -> TLSchedule { TLSchedule() } }
struct TimelineView<C: View>: PV { init(_ s: TLSchedule, @ViewBuilder content: @escaping (TLContext) -> C) {} }
struct Animation: Hashable { static let `default` = Self(), linear = Self(), easeOut = Self(), easeIn = Self(), easeInOut = Self(); static func spring(response: Double = 0.5, dampingFraction: Double = 0.8, blendDuration: Double = 0) -> Animation { .default }; static func easeInOut(duration: Double) -> Animation { .default }; static func easeOut(duration: Double) -> Animation { .default }; static func easeIn(duration: Double) -> Animation { .default }; static func linear(duration: Double) -> Animation { .default }; func repeatForever(autoreverses: Bool = true) -> Animation { self }; func delay(_ d: Double) -> Animation { self } }
@discardableResult func withAnimation<R>(_ a: Animation? = .default, _ f: () throws -> R) rethrows -> R { try f() }
struct AnyTransition { static let opacity = Self(), scale = Self(), slide = Self(), identity = Self(); static func scale(scale: CGFloat, anchor: UnitPoint = .center) -> Self { Self() }; static func move(edge: Edge) -> Self { Self() }; func combined(with: AnyTransition) -> Self { self }; static func asymmetric(insertion: Self, removal: Self) -> Self { insertion }; func animation(_ a: Animation?) -> Self { self } }
enum Edge { case top, bottom, leading, trailing; struct Set: OptionSet { let rawValue: Int; static let all = Set(rawValue: 15), horizontal = Set(rawValue: 1), vertical = Set(rawValue: 2), top = Set(rawValue: 4), bottom = Set(rawValue: 8), leading = Set(rawValue: 16), trailing = Set(rawValue: 32) } }
struct ContentTransition { static func numericText(countsDown: Bool = false) -> Self { Self() }; static func numericText(value: Double) -> Self { Self() } }
enum Visibility { case automatic, visible, hidden }
enum TextAlignment { case leading, center, trailing }
enum ContentMode { case fit, fill }
struct SafeAreaRegions: OptionSet { let rawValue: Int; static let all = Self(rawValue: 1), keyboard = Self(rawValue: 2) }
extension View {
 func font(_ f: Font?) -> some View { self }; func frame(width: CGFloat? = nil, height: CGFloat? = nil, alignment: Alignment = .center) -> some View { self }
 func frame(minWidth: CGFloat? = nil, idealWidth: CGFloat? = nil, maxWidth: CGFloat? = nil, minHeight: CGFloat? = nil, idealHeight: CGFloat? = nil, maxHeight: CGFloat? = nil, alignment: Alignment = .center) -> some View { self }
 func opacity(_ d: Double) -> some View { self }; func padding(_ e: Edge.Set = .all, _ l: CGFloat? = nil) -> some View { self }; func padding(_ l: CGFloat) -> some View { self }; func padding(_ e: EdgeInsets) -> some View { self }
 func foregroundStyle<S: ShapeStyle>(_ s: S) -> some View { self }; func foregroundStyle<S: ShapeStyle, T: ShapeStyle>(_ s: S, _ t: T) -> some View { self }; func foregroundColor(_ c: Color?) -> some View { self }; func tint(_ c: Color?) -> some View { self }
 func overlay<V: View>(_ v: V, alignment: Alignment = .center) -> some View { self }; func overlay<V: View>(alignment: Alignment = .center, @ViewBuilder content: () -> V) -> some View { self }
 func background<V: View>(_ v: V, alignment: Alignment = .center) -> some View { self }; func background<V: View>(alignment: Alignment = .center, @ViewBuilder content: () -> V) -> some View { self }; func background<S: ShapeStyle, T: Shape>(_ s: S, in t: T) -> some View { self }
 func position(_ p: CGPoint) -> some View { self }; func position(x: CGFloat = 0, y: CGFloat = 0) -> some View { self }; func offset(_ s: CGSize) -> some View { self }; func offset(x: CGFloat = 0, y: CGFloat = 0) -> some View { self }
 func shadow(color: Color = .black, radius: CGFloat, x: CGFloat = 0, y: CGFloat = 0) -> some View { self }; func scaleEffect(_ s: CGFloat, anchor: UnitPoint = .center) -> some View { self }; func scaleEffect(x: CGFloat = 1, y: CGFloat = 1, anchor: UnitPoint = .center) -> some View { self }
 func rotationEffect(_ a: Angle, anchor: UnitPoint = .center) -> some View { self }; func rotation3DEffect(_ a: Angle, axis: (x: CGFloat, y: CGFloat, z: CGFloat), anchor: UnitPoint = .center, perspective: CGFloat = 1) -> some View { self }
 func lineLimit(_ n: Int?) -> some View { self }; func allowsHitTesting(_ b: Bool) -> some View { self }; func scaledToFit() -> some View { self }; func scaledToFill() -> some View { self }; func aspectRatio(_ r: CGFloat? = nil, contentMode: ContentMode) -> some View { self }
 func fixedSize() -> some View { self }; func fixedSize(horizontal: Bool, vertical: Bool) -> some View { self }; func animation<V: Equatable>(_ a: Animation?, value: V) -> some View { self }; func minimumScaleFactor(_ f: CGFloat) -> some View { self }
 func clipped() -> some View { self }; func contentShape<S: Shape>(_ s: S) -> some View { self }; func multilineTextAlignment(_ t: TextAlignment) -> some View { self }; func buttonStyle<S: ButtonStyle>(_ s: S) -> some View { self }
 func onChange<V: Equatable>(of: V, initial: Bool = false, _ f: @escaping (V, V) -> Void) -> some View { self }; func onChange<V: Equatable>(of: V, initial: Bool = false, _ f: @escaping () -> Void) -> some View { self }
 func ignoresSafeArea(_ r: SafeAreaRegions = .all, edges: Edge.Set = .all) -> some View { self }; func clipShape<S: Shape>(_ s: S) -> some View { self }; func mask<V: View>(@ViewBuilder _ v: () -> V) -> some View { self }; func mask<V: View>(_ v: V) -> some View { self }
 func transition(_ t: AnyTransition) -> some View { self }; func environment<V>(_ k: WritableKeyPath<EnvironmentValues, V>, _ v: V) -> some View { self }; func disabled(_ b: Bool) -> some View { self }; func contentTransition(_ t: ContentTransition) -> some View { self }
 func colorMultiply(_ c: Color) -> some View { self }; func onAppear(perform: (() -> Void)? = nil) -> some View { self }; func onDisappear(perform: (() -> Void)? = nil) -> some View { self }; func onTapGesture(count: Int = 1, perform: @escaping () -> Void) -> some View { self }
 func zIndex(_ d: Double) -> some View { self }; func id<I: Hashable>(_ i: I) -> some View { self }; func blur(radius: CGFloat, opaque: Bool = false) -> some View { self }; func brightness(_ d: Double) -> some View { self }; func saturation(_ d: Double) -> some View { self }; func grayscale(_ d: Double) -> some View { self }; func compositingGroup() -> some View { self }; func drawingGroup() -> some View { self }; func blendMode(_ m: GraphicsContext.BlendMode) -> some View { self }; func hidden() -> some View { self }; func layoutPriority(_ d: Double) -> some View { self }; func tracking(_ c: CGFloat) -> some View { self }; func kerning(_ c: CGFloat) -> some View { self }; func monospacedDigit() -> some View { self }; func lineSpacing(_ c: CGFloat) -> some View { self }
 func statusBarHidden(_ b: Bool = true) -> some View { self }; func persistentSystemOverlays(_ v: Visibility) -> some View { self }; func accessibilityLabel(_ s: String) -> some View { self }; func accessibilityHidden(_ b: Bool) -> some View { self }; func modifier<M: ViewModifier>(_ m: M) -> some View { self }
}
struct Never2 {}
protocol ViewModifier { associatedtype B: View; typealias Content = AnyView; @ViewBuilder func body(content: Content) -> B }
protocol ButtonStyle { associatedtype B: View; typealias Configuration = BSC; @ViewBuilder func makeBody(configuration: BSC) -> B }
struct BSC { var label: AnyView; var isPressed: Bool }
struct PlainButtonStyle: ButtonStyle { func makeBody(configuration: BSC) -> some View { configuration.label } }
extension ButtonStyle where Self == PlainButtonStyle { static var plain: PlainButtonStyle { PlainButtonStyle() } }
struct Button<L: View>: PV { init(action: @escaping () -> Void, @ViewBuilder label: () -> L) {} }
extension Button where L == Text { init(_ s: String, action: @escaping () -> Void) {} }
struct ProposedViewSize { var width: CGFloat?, height: CGFloat?; static let unspecified = Self(); func replacingUnspecifiedDimensions(by: CGSize = .zero) -> CGSize { .zero }; init(width: CGFloat? = nil, height: CGFloat? = nil) {}; init(_ s: CGSize) {} }
struct LayoutSubview { func sizeThatFits(_ p: ProposedViewSize) -> CGSize { .zero }; func place(at: CGPoint, anchor: UnitPoint = .topLeading, proposal: ProposedViewSize) {} }
protocol Layout { typealias Subviews = [LayoutSubview]; associatedtype Cache = (); func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGSize; func placeSubviews(in: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) }
extension Layout { func callAsFunction<V: View>(@ViewBuilder _ c: () -> V) -> some View { c() } }
struct EnvironmentValues { subscript<K: EnvironmentKey>(k: K.Type) -> K.Value { get { K.defaultValue } set {} } }
protocol EnvironmentKey { associatedtype Value; static var defaultValue: Value { get } }
@propertyWrapper struct Environment<V> { init(_ k: KeyPath<EnvironmentValues, V>) {}; var wrappedValue: V { fatalError() } }
@propertyWrapper struct State<V> { init(wrappedValue: V) {}; init(initialValue: V) {}; var wrappedValue: V { get { fatalError() } nonmutating set {} }; var projectedValue: Binding<V> { fatalError() } }
extension State where V: ExpressibleByNilLiteral { init() {} }
@propertyWrapper @dynamicMemberLookup struct Binding<V> { init(get: @escaping () -> V, set: @escaping (V) -> Void) {}; var wrappedValue: V { get { fatalError() } nonmutating set {} }; var projectedValue: Binding<V> { self }; static func constant(_ v: V) -> Binding<V> { fatalError() }; subscript<T>(dynamicMember k: WritableKeyPath<V, T>) -> Binding<T> { fatalError() } }
protocol ObservableObject: AnyObject {}
@dynamicMemberLookup struct OOW<O: ObservableObject> { subscript<T>(dynamicMember k: ReferenceWritableKeyPath<O, T>) -> Binding<T> { fatalError() } }
@propertyWrapper struct ObservedObject<O: ObservableObject> { var wrappedValue: O; init(wrappedValue: O) { self.wrappedValue = wrappedValue }; var projectedValue: OOW<O> { fatalError() } }
@propertyWrapper struct StateObject<O: ObservableObject> { var wrappedValue: O; init(wrappedValue: @autoclosure () -> O) { self.wrappedValue = wrappedValue() }; var projectedValue: OOW<O> { fatalError() } }
@propertyWrapper struct Published<V> { var wrappedValue: V; init(wrappedValue: V) { self.wrappedValue = wrappedValue }; init(initialValue: V) { wrappedValue = initialValue } }
@MainActor final class ImageRenderer<C: View> { init(content: C) {}; var scale: CGFloat = 1; var uiImage: UIImage?; var isOpaque = false }
struct AnyLayout: Layout { init<L: Layout>(_ l: L) {}; func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { .zero }; func placeSubviews(in: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {} }
struct HStackLayout: Layout { init(alignment: VerticalAlignment = .center, spacing: CGFloat? = nil) {}; func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { .zero }; func placeSubviews(in: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {} }
struct VStackLayout: Layout { init(alignment: HorizontalAlignment = .center, spacing: CGFloat? = nil) {}; func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { .zero }; func placeSubviews(in: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {} }
struct UnevenRoundedRectangle: InsettableShape { init(topLeadingRadius: CGFloat = 0, bottomLeadingRadius: CGFloat = 0, bottomTrailingRadius: CGFloat = 0, topTrailingRadius: CGFloat = 0, style: RoundedCornerStyle = .continuous) {}; func path(in r: CGRect) -> Path { Path() } }
struct Label: PV { init(_ s: String, systemImage: String) {} }
struct ScenePhase: Equatable { static let active = Self(), background = Self(), inactive = Self() }
struct TextField<L: View>: PV { init(@ViewBuilder label: () -> L) {} }
extension TextField where L == Text { init(_ s: String, text: Binding<String>, prompt: Text? = nil) {} }
struct Slider: PV { init(value: Binding<Double>, in: ClosedRange<Double>, step: Double = 1) {} }
struct ProgressView: PV { init() {} }
@propertyWrapper struct FocusState<V: Hashable> { init() where V == Bool {}; var wrappedValue: V { get { fatalError() } nonmutating set {} }; struct Binding {}; var projectedValue: Binding { fatalError() } }
struct SubmitLabel { static let done = Self() }
struct KBType { static let decimalPad = Self(), numberPad = Self(), `default` = Self() }
struct Autocap { static let words = Self(), never = Self() }
extension View { func keyboardType(_ k: KBType) -> some View { self }; func textInputAutocapitalization(_ a: Autocap?) -> some View { self }; func focused(_ f: FocusState<Bool>.Binding) -> some View { self }; func onSubmit(_ f: @escaping () -> Void) -> some View { self }; func submitLabel(_ s: SubmitLabel) -> some View { self }; func autocorrectionDisabled(_ b: Bool = true) -> some View { self }; func draggable(_ s: @autoclosure @escaping () -> String) -> some View { self }; func draggable<V: View>(_ s: @autoclosure @escaping () -> String, @ViewBuilder preview: () -> V) -> some View { self }; func dropDestination(for: String.Type, action: @escaping ([String], CGPoint) -> Bool, isTargeted: @escaping (Bool) -> Void = { _ in }) -> some View { self }; func defaultScrollAnchor(_ u: UnitPoint?) -> some View { self }; func scrollIndicators(_ v: Visibility) -> some View { self }; func textFieldStyle(_ p: PlainTF) -> some View { self }; func task(_ f: @escaping () async -> Void) -> some View { self }; func onReceive<P>(_ p: P, perform: @escaping (P) -> Void) -> some View { self } }
struct PlainTF { static let plain = Self() }
final class UIScreen { static let main = UIScreen(); var brightness: CGFloat = 1 }
struct SharePreview { init(_ s: String) {}; init(_ s: String, image: Image) {} }
struct ShareLink<L: View>: PV { init(item: URL, @ViewBuilder label: () -> L) {}; init(item: Image, preview: SharePreview, @ViewBuilder label: () -> L) {} }
class UIScene: Hashable { static func == (a: UIScene, b: UIScene) -> Bool { a === b }; func hash(into h: inout Hasher) {}; var session = UISceneSession() }
final class UISceneSession { struct Role: Equatable { static let windowApplication = Self() }; var role = Role() }
final class UIWindowScene: UIScene { var screen = UIScreen() }
extension ShareLink { init(items: [URL], @ViewBuilder label: () -> L) { fatalError() } }
extension Array { mutating func move(fromOffsets: IndexSet, toOffset: Int) {} }
struct Section<H: View, C: View>: PV { init(@ViewBuilder content: () -> C, @ViewBuilder header: () -> H) {} }
struct AccessibilityTraits: OptionSet { let rawValue: Int; static let isButton = Self(rawValue: 1), isSelected = Self(rawValue: 2) }
extension View { func accessibilityAddTraits(_ t: AccessibilityTraits) -> some View { self }; func task<T: Equatable>(id: T, _ f: @escaping () async -> Void) -> some View { self } }

struct TapGesture { init(count: Int = 1) {}; func onEnded(_ f: @escaping () -> Void) -> TapGesture { self } }
extension View { func simultaneousGesture(_ g: TapGesture) -> some View { self } }
