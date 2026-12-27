import SwiftUI
import UIKit
import CoreLocation
import MapKit
import CryptoKit
import AVFoundation

private extension View {
    @ViewBuilder
    func prontoUnblurredScrollTop() -> some View {
        if #available(iOS 26.0, *) {
            self.scrollEdgeEffectHidden(true, for: .top)
        } else {
            self
        }
    }
}

private enum ProntoStyle {
    static let brandBlue = Color(red: 0.00, green: 0.34, blue: 0.88)
    static let homeBlue = Color(red: 10.0 / 255, green: 90.0 / 255, blue: 224.0 / 255)
    static let onboardingBlue = brandBlue
    static let brandNavy = Color(red: 0.02, green: 0.17, blue: 0.46)
    static let brandWash = Color(red: 0.89, green: 0.94, blue: 1)
    static let canvas = Color(red: 0.96, green: 0.97, blue: 0.99)
    static let ink = Color(red: 0.11, green: 0.13, blue: 0.15)
    static let muted = Color(red: 0.47, green: 0.49, blue: 0.52)
    static let serviceInk = Color(red: 31.0 / 255, green: 31.0 / 255, blue: 31.0 / 255)
    static let serviceHeading = Color(red: 50.0 / 255, green: 53.0 / 255, blue: 56.0 / 255)
    static let serviceBody = Color(red: 103.0 / 255, green: 103.0 / 255, blue: 103.0 / 255)
    static let serviceLabel = Color(red: 117.0 / 255, green: 117.0 / 255, blue: 117.0 / 255)
}

private enum ProntoType {
    static func font(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        let face: String
        switch weight {
        case .bold, .heavy, .black: face = "Bold"
        case .semibold: face = "SemiBold"
        case .medium: face = "Medium"
        default: face = "Regular"
        }
        return .custom("Lexend-\(face)", fixedSize: size)
    }
}

private struct VerifiedBookingButtonBackground: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var startedAt = Date()

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 17)
        shape.fill(ProntoStyle.brandBlue)
            .overlay {
                if !reduceMotion && scenePhase == .active {
                    TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
                        let cycle = max(0, timeline.date.timeIntervalSince(startedAt))
                            .truncatingRemainder(dividingBy: 3.2)
                        if cycle < 0.8 {
                            GeometryReader { geometry in
                                let bandWidth: CGFloat = 15
                                let travel = geometry.size.width + 4 * bandWidth
                                Rectangle()
                                    .fill(.white.opacity(0.28))
                                    .frame(width: bandWidth, height: geometry.size.height * 2)
                                    .rotationEffect(.degrees(43))
                                    .position(x: travel * (cycle / 0.8) - 2 * bandWidth, y: geometry.size.height / 2)
                            }
                        }
                    }
                }
            }
            .clipShape(shape)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

private struct VerifiedHeroMotion<Portrait: View>: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var startedAt = Date()
    let portrait: Portrait

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 12.0, paused: reduceMotion || scenePhase != .active)) { timeline in
            let elapsed = max(0, timeline.date.timeIntervalSince(startedAt))
            let phase = elapsed.truncatingRemainder(dividingBy: 6.8)
            if showIroningPreview || (!reduceMotion && phase >= 5.6) {
                Image("SevamVerifiedIroningHero")
                    .resizable()
                    .aspectRatio(620.0 / 414, contentMode: .fit)
            } else if showLaundryPreview || (!reduceMotion && phase >= 1.4 && phase < 2.6) {
                let frame = showLaundryPreview ? 4 : min(4, Int((phase - 1.4) / 1.2 * 5))
                Image("SevamVerifiedLaundryFrame\(frame)")
                    .resizable()
                    .aspectRatio(620.0 / 414, contentMode: .fit)
            } else if reduceMotion || (phase >= 2.6 && phase < 4.4) {
                portrait
            } else if phase >= 4.4 {
                Image("SevamVerifiedFoldingHero")
                    .resizable()
                    .aspectRatio(620.0 / 414, contentMode: .fit)
            } else if let url = Bundle.main.url(forResource: "sevam-sink", withExtension: "mp4", subdirectory: "VerifiedMotion") {
                VerifiedMotionClip(url: url, progress: phase / 1.4, isPlaying: scenePhase == .active)
                    .aspectRatio(620.0 / 414.0, contentMode: .fit)
                    .background { Image("SevamVerifiedSinkFrame00").resizable().scaledToFill() }
                    .clipped()
            } else {
                let step = min(16, Int(phase / 1.4 * 17))
                let frame = step <= 8 ? step : 16 - step
                Image(String(format: "SevamVerifiedSinkFrame%02d", frame))
                    .resizable()
                    .aspectRatio(620.0 / 414, contentMode: .fit)
            }
        }
    }

    private var showIroningPreview: Bool {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains("--preview-verified-ironing")
        #else
        false
        #endif
    }

    private var showLaundryPreview: Bool {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains("--preview-verified-laundry")
        #else
        false
        #endif
    }
}

private final class VerifiedClipView: UIView {
    override class var layerClass: AnyClass { AVPlayerLayer.self }
    var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
    var player: AVPlayer?

    func configure(url: URL) {
        let player = AVPlayer(url: url)
        player.isMuted = true
        playerLayer.videoGravity = .resizeAspectFill
        playerLayer.player = player
        self.player = player
    }

    func updatePlayback(progress: Double, isPlaying: Bool) {
        guard let player else { return }
        let target = min(max(progress, 0), 1) * 1.4
        let current = player.currentTime().seconds
        if !current.isFinite || abs(current - target) > 0.25 {
            player.seek(to: CMTime(seconds: target, preferredTimescale: 600),
                        toleranceBefore: .zero, toleranceAfter: .zero)
        }
        if isPlaying { player.play() } else { player.pause() }
    }
}

private struct VerifiedMotionClip: UIViewRepresentable {
    let url: URL
    let progress: Double
    let isPlaying: Bool

    func makeUIView(context: Context) -> VerifiedClipView {
        let view = VerifiedClipView()
        view.configure(url: url)
        view.updatePlayback(progress: progress, isPlaying: isPlaying)
        return view
    }

    func updateUIView(_ view: VerifiedClipView, context: Context) {
        view.updatePlayback(progress: progress, isPlaying: isPlaying)
    }

    static func dismantleUIView(_ view: VerifiedClipView, coordinator: ()) {
        view.player?.pause()
        view.playerLayer.player = nil
        view.player = nil
    }
}

private struct Service: Identifiable, Hashable {
    let id: Int
    let name: String
    let price: Int
    let oldPrice: Int?
    let icon: String
    let tint: Color
    var isNew = false
    var rating: String? = nil
    var quantity = 0
}

private struct SupportChatMessage: Identifiable {
    let id = UUID()
    let text: String
    let isUser: Bool
    let time: String
}

private struct ProntoLocation: Codable, Identifiable, Equatable {
    var title: String
    var subtitle: String
    var latitude: Double
    var longitude: Double
    var id: String { "\(title)|\(subtitle)" }
    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
    var fullAddress: String {
        subtitle.isEmpty ? title : subtitle.hasPrefix(title + ",") ? subtitle : "\(title), \(subtitle)"
    }
    static let cities: [Self] = [
        .init(title: "Goa", subtitle: "India", latitude: 15.2993, longitude: 74.1240),
        .init(title: "Gujarat", subtitle: "India", latitude: 22.2587, longitude: 71.1924),
        .init(title: "Gorakhpur", subtitle: "Uttar Pradesh, India", latitude: 26.7606, longitude: 83.3732),
        .init(title: "Gurugram", subtitle: "Haryana, India", latitude: 28.4595, longitude: 77.0266),
        .init(title: "Guwahati", subtitle: "Assam, India", latitude: 26.1445, longitude: 91.7362),
        .init(title: "Delhi", subtitle: "India", latitude: 28.6139, longitude: 77.2090),
        .init(title: "Mumbai", subtitle: "Maharashtra, India", latitude: 19.0760, longitude: 72.8777),
        .init(title: "Bengaluru", subtitle: "Karnataka, India", latitude: 12.9716, longitude: 77.5946),
        .init(title: "Hyderabad", subtitle: "Telangana, India", latitude: 17.3850, longitude: 78.4867),
        .init(title: "Pune", subtitle: "Maharashtra, India", latitude: 18.5204, longitude: 73.8567),
        .init(title: "Noida", subtitle: "Uttar Pradesh, India", latitude: 28.5355, longitude: 77.3910)
    ]
}

private struct ProntoAddressDetails: Codable, Identifiable {
    var id = UUID()
    var location: ProntoLocation
    var flat: String
    var complete: String
    var street: String
    var label: String
    var receiverName: String
    var phone: String
    var fullAddress: String {
        [flat, complete, street, location.fullAddress]
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }.joined(separator: ", ")
    }
}

private struct LocationPinGlyph: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        var path = Path()
        path.move(to: CGPoint(x: w * 0.5, y: h))
        path.addQuadCurve(to: CGPoint(x: 0, y: h * 0.42), control: CGPoint(x: 0, y: h * 0.66))
        path.addQuadCurve(to: CGPoint(x: w * 0.5, y: 0), control: CGPoint(x: 0, y: 0))
        path.addQuadCurve(to: CGPoint(x: w, y: h * 0.42), control: CGPoint(x: w, y: 0))
        path.addQuadCurve(to: CGPoint(x: w * 0.5, y: h), control: CGPoint(x: w, y: h * 0.66))
        path.closeSubpath()
        path.addEllipse(in: CGRect(x: w * 0.32, y: h * 0.23, width: w * 0.36, height: h * 0.31))
        return path
    }
}

@main
@MainActor final class ProntoCloneAppDelegate: UIResponder, UIApplicationDelegate {
    func application(_ application: UIApplication, configurationForConnecting connectingSceneSession: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let config = UISceneConfiguration(name: "Sevam", sessionRole: connectingSceneSession.role)
        config.delegateClass = ProntoSceneDelegate.self
        return config
    }
}

@MainActor final class ProntoSceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    private let lifecycle = ProntoSceneLifecycle()

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: windowScene)
        window.rootViewController = ProntoHostingController(rootView: ProntoSceneContent(lifecycle: lifecycle))
        self.window = window
        window.makeKeyAndVisible()
    }

    func sceneDidBecomeActive(_ scene: UIScene) { lifecycle.phase = .active }
    func sceneWillResignActive(_ scene: UIScene) { lifecycle.phase = .inactive }
    func sceneDidEnterBackground(_ scene: UIScene) { lifecycle.phase = .background }
}

@MainActor private final class ProntoSceneLifecycle: ObservableObject {
    @Published var phase: ScenePhase = .inactive
}

private struct ProntoSceneContent: View {
    @ObservedObject var lifecycle: ProntoSceneLifecycle

    var body: some View {
        ProntoRootView().environment(\.scenePhase, lifecycle.phase)
    }
}

@MainActor private final class ProntoHostingController: UIHostingController<ProntoSceneContent> {
    static weak var active: ProntoHostingController?
    var statusStyle: UIStatusBarStyle = .lightContent
    override var preferredStatusBarStyle: UIStatusBarStyle { statusStyle }
    override var childForStatusBarStyle: UIViewController? { nil }
    override func viewDidLoad() {
        super.viewDidLoad()
        Self.active = self
    }
    static func updateStatusStyle(_ style: UIStatusBarStyle) {
        active?.statusStyle = style
        active?.setNeedsStatusBarAppearanceUpdate()
    }
}

private struct ProntoRootView: View {
    @AppStorage("pronto.location.completed") private var locationCompleted = false
    @AppStorage("pronto.location.address") private var selectedAddress = ""
    @StateObject private var locationManager = OnboardingLocationManager()
    @State private var onboardingManual = false
    @FocusState private var locationSearchFocused: Bool
    @State private var tab = 0
    @State private var services = [
        Service(id: 1, name: "Hourly Service", price: 59, oldPrice: 125, icon: "person.fill", tint: Color(red: 0.14, green: 0.41, blue: 0.83), rating: "4.9 (239.2k)"),
        Service(id: 20, name: "Sevam Verified", price: 59, oldPrice: 125, icon: "checkmark.shield", tint: ProntoStyle.brandBlue, rating: "5.0 (22.3k)"),
        Service(id: 0, name: "Shaadi Shine Bundle", price: 239, oldPrice: nil, icon: "house.fill", tint: Color(red: 0.88, green: 0.73, blue: 0.45), isNew: true, quantity: 0),
        Service(id: 2, name: "Deep Clean Bathroom", price: 350, oldPrice: 450, icon: "shower.fill", tint: Color(red: 0.70, green: 0.83, blue: 0.91), isNew: true),
        Service(id: 21, name: "Car Surface Cleaning", price: 125, oldPrice: nil, icon: "car.fill", tint: ProntoStyle.brandBlue, isNew: true),
        Service(id: 22, name: "Plant Care", price: 125, oldPrice: nil, icon: "leaf.fill", tint: ProntoStyle.brandBlue, isNew: true),
        Service(id: 3, name: "Bathroom Cleaning", price: 59, oldPrice: 125, icon: "shower.fill", tint: Color(red: 0.70, green: 0.83, blue: 0.91), rating: "4.9 (69.1k)"),
        Service(id: 4, name: "Dusting & Wiping", price: 59, oldPrice: 125, icon: "bubbles.and.sparkles.fill", tint: Color(red: 0.57, green: 0.70, blue: 0.75), rating: "4.9 (37.9k)"),
        Service(id: 5, name: "Sweeping & Mopping", price: 59, oldPrice: 125, icon: "sparkles", tint: Color(red: 0.68, green: 0.46, blue: 0.28), rating: "4.9 (74.6k)"),
        Service(id: 6, name: "Utensils", price: 59, oldPrice: 125, icon: "fork.knife", tint: Color(red: 0.76, green: 0.62, blue: 0.43), rating: "4.9 (60k)"),
        Service(id: 7, name: "Fridge Cleaning", price: 99, oldPrice: 250, icon: "refrigerator.fill", tint: Color(red: 0.64, green: 0.74, blue: 0.79), rating: "4.9 (25.6k)"),
        Service(id: 8, name: "Kitchen Cleaning", price: 59, oldPrice: 125, icon: "cabinet.fill", tint: Color(red: 0.85, green: 0.69, blue: 0.54), rating: "4.9 (32.4k)"),
        Service(id: 9, name: "Kitchen Prep", price: 59, oldPrice: 125, icon: "carrot.fill", tint: Color(red: 0.82, green: 0.56, blue: 0.32), rating: "4.9 (25.4k)"),
        Service(id: 10, name: "Balcony", price: 59, oldPrice: 125, icon: "building.2.crop.circle", tint: Color(red: 0.65, green: 0.76, blue: 0.69), rating: "4.9 (31.2k)"),
        Service(id: 11, name: "Fan cleaning", price: 59, oldPrice: 125, icon: "fanblades.fill", tint: Color(red: 0.47, green: 0.51, blue: 0.58), rating: "4.9 (29.6k)"),
        Service(id: 12, name: "Ironing & Folding", price: 59, oldPrice: 125, icon: "iron.fill", tint: Color(red: 0.65, green: 0.53, blue: 0.40), rating: "4.8 (27.7k)"),
        Service(id: 13, name: "Kitchen Cabinets", price: 297, oldPrice: 750, icon: "cabinet.fill", tint: Color(red: 0.79, green: 0.67, blue: 0.54), rating: "4.9 (22.8k)"),
        Service(id: 14, name: "Complete Wardrobe", price: 297, oldPrice: 750, icon: "door.left.hand.closed", tint: Color(red: 0.69, green: 0.57, blue: 0.45), rating: "4.9 (22.7k)"),
        Service(id: 15, name: "Window", price: 59, oldPrice: 125, icon: "window.vertical.closed", tint: Color(red: 0.61, green: 0.78, blue: 0.87), rating: "4.9 (26.8k)"),
        Service(id: 16, name: "Laundry", price: 59, oldPrice: 125, icon: "washer.fill", tint: Color(red: 0.61, green: 0.73, blue: 0.90), rating: "4.9 (24k)"),
        Service(id: 19, name: "Packing or Unpacking", price: 59, oldPrice: 125, icon: "shippingbox.fill", tint: Color(red: 0.68, green: 0.57, blue: 0.43), rating: "4.9 (23.5k)")
    ]
    @State private var route: Route?
    @State private var chosenService = 1
    @State private var scheduleMinutes = 30
    @State private var bundleMinutes = 90
    @State private var detailDuration = 30
    @State private var serviceNavigationOverPhoto = true
    @State private var serviceHeroScrollOffset: CGFloat = 0
    @State private var otherServiceDurations: [Int: Int] = [:]
    @State private var verifiedMinutes: Int?
    @State private var expandedVerifiedFAQs: Set<String> = []
    @State private var expandedServiceFAQs: [Int: String] = [
        1: "Do I need to provide cleaning supplies?",
        2: "What should I keep ready?"
    ]
    @State private var routeAfterService: Route?
    @State private var profilePath: [Route] = []
    @State private var expandedPassFAQ: String?
    @State private var showPassBill = false
    @State private var showPassOffer = false
    @State private var cartPrices: [Int: Int] = [:]
    @State private var localCatalog: [Int: ProntoLocalAPI.Service] = [:]
    @State private var availabilityKey: String?
    @State private var availabilityFailedKey: String?
    @State private var availabilityRetry = 0
    @State private var localScheduleSlots: [String: [String]] = [:]
    @State private var chosenDay = "Today"
    @State private var chosenPeriod = "Afternoon"
    @State private var chosenSlot: String?
    @State private var homeInstantAvailable = false
    @State private var recurringBooking = false
    @State private var recurrenceFrequency = "Daily"
    @State private var recurrenceDays: Set<String> = ["Monday", "Wednesday", "Friday"]
    @State private var bookingFilter = "Upcoming"
    @State private var refreshingBookings = false
    @AppStorage("pronto.demoBookings") private var demoBookingsData = "[]"
    @State private var selectedDemoBooking: ProntoDemoBooking?
    @State private var selectedVerifiedDemoBooking: ProntoDemoBooking?
    @State private var liveBookings: [SevamGateway.Booking] = []
    @State private var selectedLiveBooking: SevamGateway.Booking?
    @State private var liveBookingError: String?
    @State private var confirmLiveCancellation = false
    @State private var showGatewaySignIn = false
    @State private var gatewayCatalogReady = false
    @State private var gatewayCatalogError: String?
    @AppStorage("sevam.pendingGatewayCheckout") private var pendingGatewayCheckout = ""
    @State private var showDemoCheckout = false
    @State private var checkoutSubmitting = false
    @State private var checkoutError: String?
    @State private var cancellingBooking = false
    @AppStorage("pronto.pendingLocalCheckoutKey") private var pendingLocalCheckoutKey = ""
    @AppStorage("pronto.pendingLocalCheckoutFingerprint") private var pendingLocalCheckoutFingerprint = ""
    @State private var openBookingsAfterCheckout = false
    @State private var bookingsReturnToProfile = false
    @State private var homeScrolled = false
    @State private var walletAmount = 250
    @State private var showWalletBalance = false
    @State private var showGiftClaim = false
    @State private var walletFromShortcut = false
    @State private var giftCardCode = ""
    @State private var cartSheet: CartSheet?
    @State private var showCartSchedule = false
    @State private var cartScheduleDay = "Today"
    @State private var cartScheduleSlot: String?
    @State private var cartScheduleSurcharge = 0
    @State private var cartPassAdded = false
    @State private var cartVerifiedAdded = false
    @State private var showPassRemoval = false
    @State private var homeCartExpanded = false
    @State private var cartMode = "Instant"
    @State private var recurrenceDurationDays = 30
    @State private var recurrenceStartDate = ProntoScheduleCalendar.nextRecurringStart()
    @State private var showRecurrenceEditor = false
    @State private var locationSearch = ""
    @State private var locationResults: [ProntoLocation] = []
    @State private var pendingLocation: ProntoLocation?
    @State private var locationCamera: MapCameraPosition = .automatic
    @State private var searchingMapLocation = false
    @State private var requestingSavedLocation = false
    @AppStorage("pronto.savedLocations") private var savedLocationsData = "[]"
    @AppStorage("pronto.addressDetails") private var addressDetailsData = "[]"
    @State private var addressDetailsLocation: ProntoLocation?
    @State private var showAddressDetails = false
    @State private var showLocalBookingTest = false
    @State private var openAddressAfterSheet = false
    @State private var openLocationAfterAddress = false
    @State private var showLocationPermission = false
    @State private var selectedTip: Int?
    @State private var customTipAmount: Int?
    @State private var customTipDraft = ""
    @State private var showCustomTip = false
    @AppStorage("pronto.preferredTip") private var preferredTip = 0
    @AppStorage("pronto.preferredTipIsCustom") private var preferredTipIsCustom = false
    @State private var couponCode = ""
    @State private var helpCategory = "Booking"
    @State private var expandedHelpQuestions: Set<String> = []
    @State private var showHelpChat = false
    @State private var supportConversationOpen = false
    @State private var supportMessages: [SupportChatMessage] = []
    @State private var supportDraft = ""
    @FocusState private var supportComposerFocused: Bool
    @AppStorage("pronto.profile.details") private var profileData = Data()
    @State private var profileDraft = ProfileDetails()

    private struct ProfileDetails: Codable {
        var firstName = ""
        var lastName = ""
        var mobile = ""
        var email = ""

        var displayName: String {
            let name = [firstName, lastName].map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }.joined(separator: " ")
            return name.isEmpty ? "Profile Name" : name
        }
    }

    private var savedProfile: ProfileDetails {
        (try? JSONDecoder().decode(ProfileDetails.self, from: profileData)) ?? ProfileDetails()
    }

    @State private var showProfileUpdated = false
    @State private var webPageTitle = "About us"
    @State private var showDeleteAccountNotice = false
    @State private var localNotice: LocalNotice?
    @State private var showNoCouponNotice = false
    @State private var contactNumber = ""
    @State private var savedContactNumber = ""
    @State private var showVerifiedConsent = false
    @State private var showVerifiedTerms = false
    @State private var verifiedConsentAccepted = false
    @State private var verifiedConsentFromCart = false

    init() {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        let preview = UserDefaults.standard.string(forKey: "PRONTO_PREVIEW") ?? ProcessInfo.processInfo.environment["PRONTO_PREVIEW"] ?? ""
        if arguments.contains("--preview-location-search") {
            _onboardingManual = State(initialValue: true)
            _locationSearch = State(initialValue: "g")
        }
        if arguments.contains("--preview-location-map") {
            let city = ProntoLocation.cities[3]
            _onboardingManual = State(initialValue: true)
            _pendingLocation = State(initialValue: city)
            _locationCamera = State(initialValue: .region(MKCoordinateRegion(center: city.coordinate,
                span: MKCoordinateSpan(latitudeDelta: 0.008, longitudeDelta: 0.008))))
        }
        if arguments.contains("--preview-home-selected") {
            var samples = services
            for index in samples.indices where [0, 1, 2, 20].contains(samples[index].id) {
                samples[index].quantity = 1
            }
            _services = State(initialValue: samples)
        }
        if arguments.contains("--preview-home-shaadi-selected") || arguments.contains("--preview-home-cart-review") {
            var samples = services
            if let index = samples.firstIndex(where: { $0.id == 0 }) {
                samples[index].quantity = 1
            }
            _services = State(initialValue: samples)
            if arguments.contains("--preview-home-cart-review") {
                _homeCartExpanded = State(initialValue: true)
            }
        }
        if arguments.contains("--preview-verified-consent") {
            _showVerifiedConsent = State(initialValue: true)
            _chosenService = State(initialValue: 20)
            _verifiedConsentFromCart = State(initialValue: true)
            _cartMode = State(initialValue: "Scheduled")
            var samples = services
            if let verifiedIndex = samples.firstIndex(where: { $0.id == 20 }) {
                samples[verifiedIndex].quantity = 1
            }
            _services = State(initialValue: samples)
        }
        if arguments.contains("--preview-verified-carousel") {
            _chosenService = State(initialValue: 20)
        }
        if arguments.contains("--preview-verified-faq") {
            _chosenService = State(initialValue: 20)
            _expandedVerifiedFAQs = State(initialValue: ["Can I book Sevam Verified as a recurring booking?"])
        }
        if let previewService = ProcessInfo.processInfo.environment["PRONTO_PREVIEW_SERVICE"].flatMap(Int.init) {
            _chosenService = State(initialValue: previewService)
        }
        if let destination = ProcessInfo.processInfo.environment["PRONTO_PREVIEW_PROFILE_DESTINATION"].flatMap(Route.init(rawValue:)) {
            _profilePath = State(initialValue: [destination])
        }
        if arguments.contains("--preview-bookings") { _tab = State(initialValue: 1) }
        if arguments.contains("--preview-profile"), let suite = ProcessInfo.processInfo.environment["PRONTO_PROFILE_TEST_SUITE"],
           suite.hasPrefix("pronto.test.profile."), let store = UserDefaults(suiteName: suite) {
            _profileData = AppStorage(wrappedValue: Data(), "pronto.profile.details", store: store)
        }
        if let suite = ProcessInfo.processInfo.environment["PRONTO_DEMO_TEST_SUITE"],
           suite.hasPrefix("pronto.test.bookings."), let store = UserDefaults(suiteName: suite) {
            _demoBookingsData = AppStorage(wrappedValue: "[]", "pronto.demoBookings", store: store)
        }
        if arguments.contains("--preview-money") || arguments.contains("--preview-money-balance") {
            _tab = State(initialValue: 2)
        }
        if arguments.contains("--preview-money-help") { _walletFromShortcut = State(initialValue: true) }
        if arguments.contains("--preview-money-balance") { _showWalletBalance = State(initialValue: true) }
        if arguments.contains("--preview-pass-bill") { _showPassBill = State(initialValue: true) }
        if arguments.contains("--preview-home-available") { _homeInstantAvailable = State(initialValue: true) }
        if arguments.contains("--preview-schedule") {
            _chosenDay = State(initialValue: ProntoScheduleCalendar.dayLabels().dropFirst(3).first ?? "Today")
        }
        let previewRoute: Route? = arguments.contains("--preview-service") || arguments.contains("--preview-verified-carousel") || arguments.contains("--preview-verified-faq") || preview == "service" ? .service
            : arguments.contains("--preview-schedule") || preview == "schedule" ? .schedule
            : arguments.contains("--preview-cart") || arguments.contains("--preview-cart-recurring") || arguments.contains("--preview-empty-cart") || arguments.contains("--preview-verified-consent") || preview == "cart" ? .cart
            : arguments.contains("--preview-profile") || preview == "profile" ? .profile
            : nil
        _route = State(initialValue: previewRoute)
        if arguments.contains("--preview-cart-recurring") { _cartMode = State(initialValue: "Recurring") }
        if arguments.contains("--preview-cart") || arguments.contains("--preview-cart-schedule") || arguments.contains("--preview-cart-recurring") || preview == "cart" {
            var samples = services
            let previewID = ProcessInfo.processInfo.environment["PRONTO_PREVIEW_SERVICE"].flatMap(Int.init) ?? 1
            samples[samples.firstIndex(where: { $0.id == previewID }) ?? 0].quantity = 1
            _services = State(initialValue: samples)
        }
        #else
        _route = State(initialValue: nil)
        #endif
    }

    private var cartCount: Int { services.reduce(0) { $0 + $1.quantity } }
    private var gatewayConfiguration: SevamGatewayConfiguration { .current() }

    private var gatewayEnabled: Bool {
        if case .demo = gatewayConfiguration { return false }
        return true
    }

    private var liveGateway: SevamGateway? {
        if case let .live(gateway) = gatewayConfiguration { return gateway }
        return nil
    }

    private func gatewayAvailability(date: String, minutes: Int) async throws -> ProntoLocalAPI.Availability {
        if let gateway = liveGateway {
            return try await gateway.availability(date: date, durationMinutes: minutes)
        }
        #if DEBUG
        if !gatewayEnabled, let api = ProntoLocalAPI() {
            return try await api.availability(date: date, durationMinutes: minutes)
        }
        #endif
        throw URLError(.badURL)
    }

    private var localBookingTestEnabled: Bool {
        #if DEBUG
        !gatewayEnabled && ProcessInfo.processInfo.environment["PRONTO_LOCAL_BOOKING_TEST"] == "1" &&
            ProntoLocalAPI()?.supportsLocalBookingTests == true
        #else
        false
        #endif
    }

    private var localCheckoutRequested: Bool {
        #if DEBUG
        !gatewayEnabled && ProcessInfo.processInfo.environment["PRONTO_CART_BACKEND"] == "1"
        #else
        false
        #endif
    }

    private var localCheckoutIssue: String? {
        guard localCheckoutRequested else { return nil }
        guard ProntoLocalAPI()?.supportsLocalBookingTests == true else {
            return "Local checkout requires a loopback Rust API endpoint."
        }
        guard cartMode != "Instant" else { return "Choose a scheduled time for local checkout." }
        guard !cartPassAdded, !cartVerifiedAdded, selectedTip == nil, cartScheduleSurcharge == 0 else {
            return "Local checkout does not support passes, upgrades, tips or slot surcharges."
        }
        guard cartMode != "Recurring" || (1...7).contains(recurringDates.count) else {
            return "Local checkout supports up to seven visits per series."
        }
        return nil
    }

    private var localBookingItems: [ProntoLocalAPI.BookingItem] {
        services.filter { $0.quantity > 0 }.compactMap { service in
            cartMinutes(service).map { .init(serviceID: service.id, minutes: $0, quantity: service.quantity) }
        }
    }
    private var cartTotal: Int { services.reduce(0) { $0 + cartLinePrice($1) } }
    private var passEligibleService: Service? { services.first { ($0.id == 1 || $0.id == 20) && $0.quantity > 0 } }
    private var hasHourlyService: Bool { services.contains { $0.id == 1 && $0.quantity > 0 } }
    private var passPrice: Decimal { cartMode != "Recurring" && cartPassAdded && passEligibleService != nil ? Decimal(24886) / 100 : 0 }

    private func cartLinePrice(_ service: Service) -> Int {
        let price = cartPrices[service.id] ?? catalogPrice(service)
        let credit = cartMode != "Recurring" && cartPassAdded && passEligibleService?.id == service.id ? min(price, hourlyPrice(passMinutesUsed)) : 0
        return service.quantity * price - credit
    }

    private func catalogPrice(_ service: Service) -> Int {
        localCatalog[service.id]?.durations.first?.price ?? service.price
    }

    private func localPrice(_ id: Int, minutes: Int, fallback: Int) -> Int {
        localCatalog[id]?.durations.first(where: { $0.minutes == minutes })?.price ?? fallback
    }

    @MainActor private func loadLocalCatalog() async {
        if let gateway = liveGateway {
            do {
                let catalog = try await gateway.catalog()
                guard !catalog.isEmpty, Set(catalog.map(\.id)).count == catalog.count,
                      catalog.allSatisfy({ !$0.durations.isEmpty && $0.durations.allSatisfy {
                          $0.minutes > 0 && $0.price > 0
                      } }) else { throw URLError(.cannotParseResponse) }
                localCatalog = Dictionary(uniqueKeysWithValues: catalog.map { ($0.id, $0) })
                gatewayCatalogReady = true
                gatewayCatalogError = nil
            } catch {
                gatewayCatalogReady = false
                gatewayCatalogError = "The service catalog is unavailable. Try again before continuing."
            }
            return
        }
        guard !gatewayEnabled else { return }
        #if DEBUG
        if let api = ProntoLocalAPI(), let catalog = try? await api.catalog(),
           Set(catalog.map(\.id)).count == catalog.count {
            localCatalog = Dictionary(uniqueKeysWithValues: catalog.map { ($0.id, $0) })
        }
        #endif
    }
    private var passMinutesUsed: Int {
        min(60, passEligibleService?.id == 20 ? otherServiceDurations[20] ?? 30 : detailDuration)
    }
    private var cartService: Service? { services.first(where: { $0.quantity > 0 }) }
    private var recurringDates: [Date] {
        ProntoScheduleCalendar.recurringDates(start: recurrenceStartDate, durationDays: recurrenceDurationDays,
            frequency: recurrenceFrequency, weekdays: recurrenceDays)
    }
    private var recurrenceVisits: Int { recurringDates.count }
    private var validRecurrence: Bool {
        recurrenceStartDate > .now && !recurringDates.isEmpty
    }
    private var nonCartRoute: Binding<Route?> {
        Binding(
            get: { route == .cart || route == .profile || route == .schedule || route == .service || route == .pass ? nil : route },
            set: { newRoute in
                if newRoute != nil || (route != .cart && route != .profile && route != .schedule && route != .service && route != .pass) {
                    route = newRoute
                }
            }
        )
    }
    private var cartRoute: Binding<Route?> {
        Binding(get: { route == .cart ? .cart : nil }, set: { if $0 == nil, route == .cart { route = nil } })
    }
    private var profileRoute: Binding<Route?> {
        Binding(get: { route == .profile ? .profile : nil }, set: { if $0 == nil, route == .profile { route = nil } })
    }
    private var passRoute: Binding<Route?> {
        Binding(get: { route == .pass ? .pass : nil }, set: { if $0 == nil, route == .pass { route = nil } })
    }
    private var scheduleRoute: Binding<Route?> {
        Binding(get: { route == .schedule ? .schedule : nil }, set: { if $0 == nil, route == .schedule { route = nil } })
    }
    private var serviceRoute: Binding<Route?> {
        Binding(get: { route == .service ? .service : nil }, set: { if $0 == nil, route == .service { route = nil } })
    }
    private var usesLocalAvailability: Bool {
        if gatewayEnabled { return true }
        #if DEBUG
        return ProntoLocalAPI() != nil
        #else
        return false
        #endif
    }

    private var scheduleRequestKey: String {
        "\(ProntoScheduleCalendar.dateString(for: chosenDay) ?? "")|\(scheduleMinutes)"
    }

    @MainActor private func loadLocalAvailability() async {
        guard usesLocalAvailability, let date = ProntoScheduleCalendar.dateString(for: chosenDay) else { return }
        let key = scheduleRequestKey
        let minutes = scheduleMinutes
        availabilityKey = nil
        availabilityFailedKey = nil
        chosenSlot = nil
        do {
            let result = try await gatewayAvailability(date: date, minutes: minutes)
            guard !Task.isCancelled, key == scheduleRequestKey else { return }
            var slots: [String: [String]] = [:]
            for start in result.starts {
                if let slot = ProntoScheduleCalendar.slotLabel(start) {
                    slots[slot.period, default: []].append(slot.label)
                }
            }
            localScheduleSlots = slots
            availabilityKey = key
        } catch {
            guard !Task.isCancelled, key == scheduleRequestKey else { return }
            availabilityFailedKey = key
        }
    }

    private var scheduleSlots: [String] {
        if usesLocalAvailability {
            return availabilityKey == scheduleRequestKey ? localScheduleSlots[chosenPeriod] ?? [] : []
        }
        guard chosenPeriod == "Afternoon" else { return [] }
        let now = Date.now
        return ["12:00 pm", "12:30 pm", "1:00 pm", "1:30 pm", "2:00 pm", "2:30 pm", "3:00 pm", "3:30 pm", "4:00 pm"]
            .filter { ProntoDemoBooking.scheduledDate(day: chosenDay, time: $0, now: now) != nil }
    }

    var body: some View {
        rootContent
            .preferredColorScheme(.light)
            .task { await loadLocalCatalog() }
            .onAppear { updateStatusBar() }
            .onChange(of: tab) { _, _ in updateStatusBar() }
            .onChange(of: route) { _, _ in updateStatusBar() }
            .onChange(of: profilePath) { _, _ in updateStatusBar() }
            .onChange(of: selectedVerifiedDemoBooking) { _, _ in updateStatusBar() }
    }

    @MainActor private func updateStatusBar() {
        let args = ProcessInfo.processInfo.arguments
        let whitePreview = args.contains("--preview-bookings") || args.contains("--preview-catalog") || args.contains("--preview-support-chat") || args.contains("--preview-cart-schedule")
        let profileBlueHeader = profilePath.last == nil || profilePath.last == .legal || profilePath.last == .pass
        let bluePreview = (args.contains("--preview-profile") && profileBlueHeader) || args.contains("--preview-money") || args.contains("--preview-pass") || args.contains("--preview-pass-bill")
        let verifiedHeader = route == .service && chosenService == 20
        let blueHeader = selectedVerifiedDemoBooking != nil || bluePreview || verifiedHeader || (!whitePreview && (route == .pass || (route == .profile && profileBlueHeader) || (route == nil && tab != 1)))
        let locationPreview = args.contains("--preview-location-search") || args.contains("--preview-location-map")
        ProntoHostingController.updateStatusStyle((!locationCompleted && !isPreviewing) || args.contains("--preview-onboarding") || locationPreview || route == .location ? .darkContent : blueHeader ? .lightContent : .darkContent)
    }

    private var isPreviewing: Bool {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains { $0.hasPrefix("--preview-") } || ProcessInfo.processInfo.environment["PRONTO_PREVIEW"] != nil || UserDefaults.standard.string(forKey: "PRONTO_PREVIEW") != nil
        #else
        false
        #endif
    }

    @ViewBuilder
    private var rootContent: some View {
        if (!locationCompleted && !isPreviewing) || ProcessInfo.processInfo.arguments.contains("--preview-onboarding") ||
            ProcessInfo.processInfo.arguments.contains("--preview-location-search") || ProcessInfo.processInfo.arguments.contains("--preview-location-map") {
            locationOnboarding
        } else {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--preview-local-booking-test"),
           localBookingTestEnabled, let api = ProntoLocalAPI() {
            LocalBookingTestView(api: api, items: [.init(serviceID: 1, minutes: 30, quantity: 1)]) {}
        }
        else if ProcessInfo.processInfo.arguments.contains("--preview-address-details") { addressDetailsPage }
        else if ProcessInfo.processInfo.arguments.contains("--preview-profile") { profilePage }
        else if ProcessInfo.processInfo.arguments.contains("--preview-bookings") { appInterface }
        else if ProcessInfo.processInfo.arguments.contains("--preview-support-chat") { supportChatPage() }
        else if ProcessInfo.processInfo.arguments.contains("--preview-money") { appInterface }
        else if ProcessInfo.processInfo.arguments.contains("--preview-money-balance") { appInterface }
        else if ProcessInfo.processInfo.arguments.contains("--preview-gift-claim") { giftClaimPage }
        else if ProcessInfo.processInfo.arguments.contains("--preview-pass") || ProcessInfo.processInfo.arguments.contains("--preview-pass-bill") { passPage }
        else if ProcessInfo.processInfo.arguments.contains("--preview-money-help") { moneyPage }
        else if ProcessInfo.processInfo.arguments.contains("--preview-cart-schedule") { cartSchedulePreview }
        else if ProcessInfo.processInfo.arguments.contains("--preview-service-scope") { aboutPage }
        else if ProcessInfo.processInfo.arguments.contains("--preview-catalog") {
            let start = min(max(Int(ProcessInfo.processInfo.environment["PRONTO_PREVIEW_CATALOG_START"] ?? "3") ?? 3, 0), services.count)
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 13) {
                    ForEach(Array(services.dropFirst(start))) { service in serviceCard(service) }
                }.padding(.horizontal, 13).padding(.top, 24)
            }.background(.white)
        }
        else {
        switch UserDefaults.standard.string(forKey: "PRONTO_PREVIEW") ?? ProcessInfo.processInfo.environment["PRONTO_PREVIEW"] ?? "" {
        case "service": serviceDetailPage
        case "schedule": schedulePage
        case "cart": cartPage
        case "bookings": bookingsPage
        case "profile" where ProcessInfo.processInfo.arguments.contains("--preview-profile"): profilePage
        case "profile": profilePage
        default: appInterface
        }
        }
        #else
        appInterface
        #endif
        }
    }

    private var appInterface: some View {
        ZStack(alignment: .bottom) {
            Group {
                switch tab {
                case 1: bookingsPage
                case 2: moneyPage
                default: homePage
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            if !(tab == 2 && walletFromShortcut) && !(tab == 1 && bookingsReturnToProfile) {
                bottomBar
            }
        }
        .background(.white)
        .ignoresSafeArea(edges: .bottom)
        .onChange(of: tab) { _, newTab in if newTab != 0 { homeCartExpanded = false } }
        .overlay { if showWalletBalance { walletBalanceOverlay } }
        .overlay { if showPassOffer { passOfferOverlay } }
        .onAppear {
            #if DEBUG
            let arguments = ProcessInfo.processInfo.arguments
            let preview = UserDefaults.standard.string(forKey: "PRONTO_PREVIEW") ?? ProcessInfo.processInfo.environment["PRONTO_PREVIEW"] ?? ""
            if arguments.contains("--preview-service") || preview == "service" { route = .service }
            else if arguments.contains("--preview-schedule") || preview == "schedule" { route = .schedule }
            else if arguments.contains("--preview-cart") || arguments.contains("--preview-cart-recurring") || arguments.contains("--preview-verified-consent") || preview == "cart" { route = .cart }
            else if arguments.contains("--preview-profile") || preview == "profile" { route = .profile }
            else if arguments.contains("--preview-pass-offer") { showPassOffer = true }
            #endif
        }
        .sheet(item: nonCartRoute) { page in
            switch page {
            case .schedule: schedulePage
                .presentationDetents([.large])
                .presentationDragIndicator(.hidden)
            case .cart: cartPage
                .presentationDetents([.large])
                .presentationDragIndicator(.hidden)
            case .profile: profilePage
            case .profileDetails: profileDetailsPage
                .presentationDetents([.large])
                .presentationDragIndicator(.hidden)
            case .legal: legalPage
                .presentationDetents([.large])
                .presentationDragIndicator(.hidden)
            case .webPage: webPage
                .presentationDetents([.large])
                .presentationDragIndicator(.hidden)
            case .support: helpPage
                .presentationDetents([.large])
                .presentationDragIndicator(.hidden)
            case .supportChat: supportChatPage()
                .presentationDetents([.large])
                .presentationDragIndicator(.hidden)
                .presentationDetents([.large])
                .presentationDragIndicator(.hidden)
            case .helpTopic: helpTopicPage
                .presentationDetents([.large])
                .presentationDragIndicator(.hidden)
            case .location: locationPage
                .presentationDetents([.large])
                .presentationDragIndicator(.hidden)
            case .pass: passPage
                .presentationDetents([.large])
            case .service: serviceDetailPage
                .presentationDetents([.large])
            }
        }
        .fullScreenCover(item: cartRoute) { _ in cartPage }
        .fullScreenCover(item: profileRoute) { _ in profilePage }
        .fullScreenCover(item: passRoute) { _ in passPage }
        .fullScreenCover(item: scheduleRoute) { _ in schedulePage }
        .fullScreenCover(item: serviceRoute, onDismiss: {
            if let nextRoute = routeAfterService {
                routeAfterService = nil
                route = nextRoute
            }
        }) { _ in serviceDetailPage }
        .alert(item: $localNotice) { notice in Alert(title: Text(notice.title), message: Text(notice.message), dismissButton: .default(Text("OK"))) }
    }

    private var homePage: some View {
        ScrollViewReader { scrollProxy in
            ScrollView(showsIndicators: false) {
                VStack(spacing: 0) {
                    hero.background {
                        GeometryReader { proxy in
                            Color.clear.preference(key: HomeScrollOffsetKey.self, value: proxy.frame(in: .named("homeScroll")).minY)
                        }
                    }
                    VStack(alignment: .leading, spacing: 0) {
                        Text("All house help services").font(ProntoType.font(20, .bold)).foregroundStyle(Color(white: 0.13))
                            .id("homeCatalogHeading")
                        Text("Schedule & book for later").font(ProntoType.font(13.3)).foregroundStyle(Color(white: 0.32)).padding(.top, 3)
                        if gatewayEnabled && !gatewayCatalogReady {
                            if let gatewayCatalogError {
                                VStack(alignment: .leading, spacing: 8) {
                                    Text(gatewayCatalogError).font(ProntoType.font(13))
                                    Button("Retry") { Task { await loadLocalCatalog() } }
                                }.padding(.vertical, 12)
                            } else if liveGateway != nil {
                                ProgressView().padding(.vertical, 12)
                            } else {
                                Text("The shared gateway is not configured correctly.").font(ProntoType.font(13))
                            }
                        }
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 13) {
                            ForEach(gatewayEnabled ? services.filter { localCatalog[$0.id] != nil } : services) { service in serviceCard(service) }
                        }
                        .padding(.top, 30)
                        homeTrustFooter.id("homeTrustFooter")
                        Color.clear.frame(height: cartCount > 0 ? 155 : 88).id("homeFooterBottom")
                    }
                        .padding(.horizontal, 13).padding(.top, 25)
                }
            }
            .coordinateSpace(name: "homeScroll")
            .modifier(HomeScrollTrackingModifier(isScrolled: $homeScrolled))
            .overlay(alignment: .top) {
                HStack(alignment: .top, spacing: 8) {
                    Button { route = .location } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 6) { Text(selectedAddress.isEmpty ? "Gurugram" : String(selectedAddress.split(separator: ",").first ?? "Home")).font(ProntoType.font(18.5, .bold)); Image(systemName: "chevron.down").font(.system(size: 12, weight: .bold)) }
                            Text(selectedAddress.isEmpty ? "Gurugram, Haryana, India" : selectedAddress).font(ProntoType.font(11.5, .medium)).lineLimit(1).frame(maxWidth: 235, alignment: .leading)
                            .foregroundStyle(homeScrolled ? Color(white: 0.32) : .white)
                        }.foregroundStyle(homeScrolled ? ProntoStyle.ink : .white)
                    }
                    Spacer(minLength: 2)
                    Button { walletFromShortcut = true; tab = 2 } label: { Image("LiveHomeWallet").interpolation(.high).resizable().frame(width: 40, height: 41).clipShape(Circle()) }
                        .accessibilityLabel("Wallet")
                    Button { route = .pass } label: { Image("LiveHomeGift").interpolation(.high).resizable().frame(width: 41, height: 51).clipShape(ProntoGiftMask()) }
                        .accessibilityLabel("Offers")
                    Button { route = .profile } label: { Image("LiveHomeProfile").interpolation(.high).resizable().frame(width: 40, height: 41).clipShape(Circle()) }
                        .accessibilityLabel("Profile")
                }
                .padding(.horizontal, 13).padding(.top, 63).padding(.bottom, 10)
                .background(homeScrolled ? Color.white : Color.clear)
                .shadow(color: homeScrolled ? .black.opacity(0.06) : .clear, radius: 4, y: 2)
            }
            .overlay(alignment: .bottom) {
                if cartCount > 0, let service = cartService {
                    ZStack(alignment: .bottom) {
                        if homeCartExpanded {
                            GeometryReader { geometry in
                                ZStack(alignment: .bottom) {
                                    Color.black.opacity(0.48)
                                        .onTapGesture { closeHomeCartReview() }
                                        .accessibilityHidden(true)
                                    homeCartReview.frame(height: geometry.size.height * 0.637)
                                }
                            }
                        }
                        homeCartSummary(service)
                    }
                }
            }
            .ignoresSafeArea(edges: .top)
            .onAppear {
                #if DEBUG
                if ProcessInfo.processInfo.arguments.contains("--preview-home-footer") {
                    homeScrolled = true
                    DispatchQueue.main.async { scrollProxy.scrollTo("homeFooterBottom", anchor: .bottom) }
                }
                if ProcessInfo.processInfo.arguments.contains("--preview-home-shaadi-selected") {
                    homeScrolled = true
                    DispatchQueue.main.async {
                        scrollProxy.scrollTo("homeCatalogHeading", anchor: UnitPoint(x: 0.5, y: 0.22))
                    }
                }
                #endif
            }
        }
    }

    private func homeCartSummary(_ service: Service) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 9) {
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) { homeCartExpanded.toggle() }
                } label: {
                    HStack(spacing: 8) {
                        serviceIcon(service, size: 42)
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 8) {
                                Text("\(cartCount) service\(cartCount == 1 ? "" : "s")")
                                    .font(ProntoType.font(14.5, .semibold))
                                Image(systemName: homeCartExpanded ? "chevron.down" : "chevron.up")
                                    .font(.system(size: 13, weight: .semibold))
                            }
                            Text(service.name).font(ProntoType.font(12.6))
                                .foregroundStyle(ProntoStyle.muted).lineLimit(1)
                        }
                        Spacer(minLength: 0)
                    }
                    .foregroundStyle(ProntoStyle.ink)
                    .contentShape(Rectangle())
                }
                .accessibilityLabel(homeCartExpanded ? "Hide review" : "Expand selected services")
                .accessibilityValue("\(cartCount) services, \(service.name)")
                Button("Go to cart") {
                    route = .cart
                }
                .font(ProntoType.font(13, .medium)).foregroundStyle(.white)
                .frame(width: 98, height: 36)
                .background(ProntoStyle.brandBlue, in: RoundedRectangle(cornerRadius: 16))
            }
            .frame(height: 64).padding(.horizontal, 9)
        }
        .buttonStyle(.plain)
        .background(LinearGradient(colors: [.white, Color(white: 0.96)], startPoint: .top, endPoint: .bottom),
                    in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(.black.opacity(0.09)))
        .shadow(color: .black.opacity(0.035), radius: 5, y: 2)
        .padding(.horizontal, 12).padding(.bottom, 90)
        .onChange(of: cartCount) { _, count in if count == 0 { homeCartExpanded = false } }
    }

    private func closeHomeCartReview() {
        withAnimation(.easeInOut(duration: 0.2)) { homeCartExpanded = false }
    }

    private var homeCartReview: some View {
        VStack(alignment: .leading, spacing: 22) {
            HStack {
                Text("Review Services").font(ProntoType.font(15, .semibold))
                Spacer()
                Button(action: closeHomeCartReview) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 23, weight: .medium))
                        .foregroundStyle(Color(white: 0.60))
                        .frame(width: 36, height: 36)
                }
                .accessibilityLabel("Collapse selected services")
            }
            ScrollView(showsIndicators: false) {
                VStack(spacing: 0) {
                    HStack(alignment: .top) {
                        Text("Scheduled booking").font(ProntoType.font(17, .bold))
                        Spacer()
                        Text("\(cartCount) service\(cartCount == 1 ? "" : "s")")
                            .font(ProntoType.font(11, .semibold)).foregroundStyle(ProntoStyle.serviceLabel)
                    }
                    .padding(.bottom, 14)
                    ForEach(services.filter { $0.quantity > 0 }) { service in
                        Divider()
                        HStack(spacing: 13) {
                            serviceIcon(service, size: 54)
                            Text(service.name).font(ProntoType.font(15, .semibold)).lineLimit(1)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Text("₹\(cartLinePrice(service))").font(ProntoType.font(16, .semibold)).fixedSize()
                            quantityControl(service, review: true)
                        }
                        .padding(.top, 13)
                        .padding(.bottom, 1)
                    }
                }
                .padding(13)
                .background(.white, in: RoundedRectangle(cornerRadius: 14))
            }
        }
        .buttonStyle(.plain)
        .foregroundStyle(ProntoStyle.serviceHeading)
        .padding(.horizontal, 13)
        .padding(.top, 18)
        .padding(.bottom, 155)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(ProntoStyle.canvas, in: UnevenRoundedRectangle(topLeadingRadius: 16, topTrailingRadius: 16))
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    private var homeTrustFooter: some View {
        VStack(spacing: 0) {
            HomeFooterWave().stroke(Color(white: 0.91), lineWidth: 1.2)
                .frame(height: 4)
                .padding(.bottom, 35)
            Text("Relax, your home is in\nprofessional hands")
                .font(ProntoType.font(15.7, .bold))
                .foregroundStyle(ProntoStyle.serviceHeading)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 18)
                .padding(.bottom, 23)
            HStack(spacing: 8) {
                homeTrustStat(top: "Trusted by", value: "15 lakh", bottom: "Families")
                homeTrustStat(top: "Rated", value: "4.8", bottom: "50k Ratings")
            }
            .padding(.horizontal, 32)
            .padding(.bottom, 12)
            Image("SevamLiveHomeFooter")
                .resizable()
                .aspectRatio(620.0 / 427.0, contentMode: .fit)
                .accessibilityLabel("Sevam professional in uniform in front of a city illustration")
        }
        .padding(.horizontal, -13)
        .padding(.top, 64)
    }

    private var capturedProntoFooter: some View {
        Image("SevamCapturedProntoFooter")
            .resizable()
            .aspectRatio(1206.0 / 1026.0, contentMode: .fit)
            .accessibilityLabel("Relax, your home is in professional hands. Trusted by 15 lakh families. Rated 4.8 with 3 lakh plus ratings.")
    }

    private func homeTrustStat(top: String, value: String, bottom: String) -> some View {
        HStack(spacing: 5) {
            Image("LiveHomeLaurelLeading").resizable().scaledToFit()
                .frame(width: 33, height: 59).accessibilityHidden(true)
            VStack(spacing: 3) {
                Text(top).font(ProntoType.font(10.5, .medium)).foregroundStyle(Color(white: 0.32))
                Text(value).font(ProntoType.font(19.5, .bold)).foregroundStyle(ProntoStyle.ink)
                Text(bottom).font(ProntoType.font(10.5, .medium)).foregroundStyle(Color(white: 0.32))
            }
            Image("LiveHomeLaurelTrailing").resizable().scaledToFit()
                .frame(width: 33, height: 59).accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity)
    }

    private struct HomeFooterWave: Shape {
        func path(in rect: CGRect) -> Path {
            var path = Path()
            path.move(to: CGPoint(x: 0, y: rect.midY))
            for x in stride(from: 1.0, through: rect.width, by: 5.0) {
                let y = rect.midY + sin(x * .pi / 23.5) * 2.4
                path.addLine(to: CGPoint(x: x, y: y))
            }
            return path
        }
    }

    private var instantServiceAvailable: Bool {
        homeInstantAvailable
    }

    private var homeScheduleSummary: String {
        guard let cartScheduleSlot,
              ProntoDemoBooking.scheduledDate(day: cartScheduleDay, time: cartScheduleSlot) != nil else {
            return "Pick a slot"
        }
        return "\(cartScheduleDay), \(cartScheduleSlot.replacingOccurrences(of: ":00", with: ""))"
    }

    private var hero: some View {
        ZStack(alignment: .topLeading) {
            ProntoStyle.homeBlue
            VStack(alignment: .leading, spacing: 0) {
                GeometryReader { geometry in
                    ZStack(alignment: .trailing) {
                        Image("SevamHomeBannerPortrait")
                            .resizable().scaledToFit()
                            .frame(width: geometry.size.width * 0.47, height: geometry.size.height)
                            .accessibilityHidden(true)
                        Text("One professional,\n16+ home cleaning\nservices")
                            .font(ProntoType.font(21.5, .regular))
                            .minimumScaleFactor(0.76)
                            .lineLimit(3)
                            .foregroundStyle(.white)
                            .frame(width: geometry.size.width * 0.59, alignment: .leading)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .frame(height: 158)
                .padding(.top, 120)
                .padding(.bottom, 7)
                HStack(spacing: 16) {
                    Button {
                        if instantServiceAvailable {
                            chosenService = 1
                            route = .service
                        } else {
                            openSchedule(for: 1)
                        }
                    } label: {
                        VStack(alignment: .leading, spacing: 0) {
                            Text("Get Instant\nService").font(ProntoType.font(14.5, .bold))
                                .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true).foregroundStyle(ProntoStyle.serviceHeading)
                            Spacer()
                            HStack(alignment: .bottom) {
                                if !instantServiceAvailable {
                                    Text("Back at 7AM").font(.system(size: 11, weight: .medium)).foregroundStyle(.gray)
                                }
                                Spacer(minLength: 0)
                                if instantServiceAvailable {
                                    Image("SevamCapturedInstantBolt").resizable().scaledToFit()
                                        .frame(width: 38, height: 57)
                                        .accessibilityHidden(true)
                                } else {
                                    Image(systemName: "bolt").font(.system(size: 45, weight: .medium))
                                        .foregroundStyle(.gray)
                                        .accessibilityHidden(true)
                                }
                            }
                        }.padding(.top, 8).padding(.leading, 12).padding(.trailing, 13).padding(.bottom, 4)
                            .frame(maxWidth: .infinity).frame(height: 119)
                            .background(homeActionBackground, in: RoundedRectangle(cornerRadius: 21))
                            .overlay(RoundedRectangle(cornerRadius: 21).stroke(ProntoStyle.brandBlue.opacity(0.24)))
                    }
                    Button { openSchedule(for: 1) } label: {
                        VStack(alignment: .leading, spacing: 0) {
                            Text("Schedule for\nLater").font(ProntoType.font(14.5, .bold))
                                .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true).foregroundStyle(ProntoStyle.serviceHeading)
                            Spacer()
                            HStack(alignment: .bottom) {
                                Text(homeScheduleSummary).font(.system(size: 11, weight: .semibold)).foregroundStyle(ProntoStyle.brandBlue)
                                    .padding(.horizontal, 11).padding(.top, 7).padding(.bottom, 5)
                                    .background(homeScheduleSummary == "Pick a slot" ? ProntoStyle.brandWash : .clear, in: Capsule())
                                    .overlay { if homeScheduleSummary != "Pick a slot" { Capsule().strokeBorder(ProntoStyle.brandBlue.opacity(0.24)) } }
                                    .padding(.bottom, 12)
                                Spacer(minLength: 2)
                                Image("SevamScheduleCalendarHighRes").resizable().scaledToFit().frame(width: 48, height: 48)
                                    .accessibilityHidden(true)
                            }
                        }.padding(.top, 5).padding(.leading, 12).padding(.trailing, 10).padding(.bottom, 4)
                            .frame(maxWidth: .infinity).frame(height: 119)
                            .background(homeActionBackground, in: RoundedRectangle(cornerRadius: 21))
                            .overlay(RoundedRectangle(cornerRadius: 21).stroke(ProntoStyle.brandBlue.opacity(0.24)))
                    }
                }.padding(.bottom, 10)
            }.padding(.horizontal, 18)
        }
        .frame(height: 414)
        .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: 0, bottomTrailingRadius: 0))
        .foregroundStyle(.white)
    }

    private var homeActionBackground: LinearGradient {
        LinearGradient(colors: [.white, Color(red: 0.95, green: 0.97, blue: 1)], startPoint: .top, endPoint: .bottom)
    }

    private func serviceCard(_ service: Service) -> some View {
        let usesCapturedHomePanel = [0, 1, 20].contains(service.id)
        return VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .topLeading) {
                Button { chosenService = service.id; route = .service } label: {
                    if usesCapturedHomePanel {
                        serviceArtwork(service).frame(maxWidth: .infinity).frame(height: 120).clipped()
                            .overlay(alignment: .topLeading) {
                                if service.quantity > 0 {
                                    GeometryReader { proxy in
                                        let width = proxy.size.width / 354
                                        let height = proxy.size.height / 354
                                        RoundedRectangle(cornerRadius: 36 * height)
                                            .fill(Color(red: 238.0 / 255, green: 242.0 / 255, blue: 241.0 / 255))
                                            .frame(width: 149 * width, height: 137 * height)
                                            .offset(x: 202 * width, y: 225 * height)
                                    }
                                    .clipped()
                                    .allowsHitTesting(false)
                                }
                            }
                    } else {
                        serviceArtwork(service)
                            .frame(maxWidth: .infinity).frame(height: 120)
                            .background(Color(red: 241.0 / 255, green: 245.0 / 255, blue: 246.0 / 255))
                            .clipShape(RoundedRectangle(cornerRadius: 20))
                    }
                }.buttonStyle(.plain).accessibilityHidden(true)
                if service.isNew && !usesCapturedHomePanel { Text("NEW").font(ProntoType.font(11.5, .bold)).foregroundStyle(.white).padding(.horizontal, 9).padding(.vertical, 3).background(Color(red: 232.0 / 255, green: 43.0 / 255, blue: 32.0 / 255), in: RoundedRectangle(cornerRadius: 3)).padding(.top, 4).padding(.leading, 1) }
                if let rating = service.rating, !usesCapturedHomePanel {
                    HStack(spacing: 4) {
                        Image(systemName: "star")
                            .overlay { Image(systemName: "star.leadinghalf.filled") }
                            .foregroundStyle(Color(red: 1, green: 214.0 / 255, blue: 87.0 / 255))
                        Text(rating).foregroundStyle(ProntoStyle.ink)
                    }
                    .font(.system(size: 9.5, weight: .semibold))
                    .padding(.horizontal, 8).padding(.vertical, 5)
                    .background(.white, in: Capsule())
                    .frame(maxWidth: .infinity, alignment: .topTrailing)
                    .padding(.top, 1).padding(.trailing, 4)
                }
                HStack {
                    if service.quantity > 0, let minutes = cartMinutes(service) {
                        HStack(spacing: 0) {
                            Button { changeCartDuration(service, direction: -1) } label: {
                                Image(systemName: "minus").frame(width: 29, height: 42)
                            }.accessibilityLabel(service.id == 0 ? "Decrease service duration" : "Decrease \(service.name) duration")
                            Text("\(minutes)").font(ProntoType.font(15, .bold))
                                .frame(minWidth: 29).fixedSize()
                                .accessibilityLabel("\(minutes) minutes")
                            Button { changeCartDuration(service, direction: 1) } label: {
                                Image(systemName: "plus").frame(width: 29, height: 42)
                            }.accessibilityLabel(service.id == 0 ? "Increase service duration" : "Increase \(service.name) duration")
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(Color(red: 0.14, green: 0.40, blue: 0.83))
                        .frame(width: 102, height: 42)
                        .overlay(alignment: .bottom) {
                            Text("Minutes").font(ProntoType.font(9.5)).foregroundStyle(ProntoStyle.muted)
                                .padding(.horizontal, 3).background(.white)
                                .offset(y: 7).accessibilityHidden(true)
                        }
                    } else {
                        addButton(service)
                            .opacity(usesCapturedHomePanel ? 0.001 : 1)
                    }
                }
                .buttonStyle(.plain)
                .foregroundStyle(Color(red: 0.14, green: 0.40, blue: 0.83))
                .frame(minHeight: service.quantity > 0 ? 43 : nil)
                .background(usesCapturedHomePanel && service.quantity == 0 ? Color.clear : .white, in: RoundedRectangle(cornerRadius: 14))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(usesCapturedHomePanel && service.quantity == 0 ? .clear : Color.black.opacity(0.06)))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                .padding(.trailing, 3)
                .offset(y: 2)
            }.frame(height: 120)
            Button { chosenService = service.id; route = .service } label: {
                VStack(alignment: .leading, spacing: 3) {
                    Text(service.name).font(.system(size: 13, weight: .semibold)).lineLimit(2).fixedSize(horizontal: false, vertical: true).padding(.top, 11)
                    HStack(spacing: 6) {
                        Text("₹\(service.quantity > 0 ? cartPrices[service.id] ?? catalogPrice(service) : catalogPrice(service))")
                            .font(.system(size: 14, weight: .bold))
                        if let old = catalogOldPrice(service) {
                            Text("₹\(old)").font(.system(size: 11)).strikethrough().foregroundStyle(.gray)
                        }
                    }
                }.frame(maxWidth: .infinity, alignment: .leading).foregroundStyle(ProntoStyle.ink).padding(.horizontal, 9)
            }.buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity).frame(height: 200, alignment: .topLeading)
        .background(.white, in: RoundedRectangle(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(Color.black.opacity(0.06))).clipShape(RoundedRectangle(cornerRadius: 20))
    }

    private func originalArtworkName(_ id: Int) -> String? {
        switch id {
        case 3: "Original-bathroom-surface-cleaning"
        case 4: "Original-dusting"
        case 5: "Original-sweeping-mopping"
        case 6: "Original-utensils"
        case 7: "Original-fridge-surface-cleaning"
        case 8: "Original-kitchen-cleaning"
        case 9: "Original-kitchen-prep"
        case 10: "Original-balcony"
        case 11: "Original-fan-cleaning"
        case 12: "Original-ironing-folding"
        case 13: "Original-kitchen-cabinet-cleaning"
        case 14: "Original-complete-wardrobe-cleaning"
        case 15: "Original-window"
        case 16: "Original-laundry"
        case 17: "Original-pre-party-express-clean"
        case 18: "Original-after-party-express-clean"
        case 19: "Original-packing-unpacking"
        case 22: "Original-plant-care"
        default: nil
        }
    }

    private func catalogOldPrice(_ service: Service) -> Int? {
        guard let old = service.oldPrice else { return nil }
        guard service.quantity > 0, let minutes = cartMinutes(service) else { return old }
        let baseMinutes = [2, 7].contains(service.id) ? 60 : [13, 14].contains(service.id) ? 180 : 30
        return old * minutes / baseMinutes
    }

    @ViewBuilder private func serviceArtwork(_ service: Service) -> some View {
        if service.id == 21 {
            Image("CatalogCarNonseasonal").resizable().scaledToFill()
        } else if let asset = originalArtworkName(service.id) {
            Image(asset).resizable().scaledToFit()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(red: 241.0 / 255, green: 245.0 / 255, blue: 246.0 / 255))
        } else if service.id == 20 {
            Image("SevamCapturedHomeVerifiedCurrent").resizable()
        } else if service.id == 0 {
            Image("SevamCapturedHomeShaadiCurrent").resizable()
        } else if service.id == 1 {
            Image("SevamCapturedHomeHourlyCurrent").resizable()
        } else if service.id == 2 {
            Image("RepairedDeepBathroomCard").resizable()
        } else if (3...14).contains(service.id) {
            GeometryReader { proxy in
                let tile = max(proxy.size.width, proxy.size.height)
                let index = service.id
                Image("RemainingServices")
                    .resizable()
                    .frame(width: tile * 5, height: tile * 3)
                    .offset(x: -tile * CGFloat(index % 5), y: -tile * CGFloat(index / 5))
            }
        } else {
            ZStack {
                RoundedRectangle(cornerRadius: 20).fill(service.tint.opacity(0.19))
                Image(systemName: service.icon).font(.system(size: 52, weight: .medium)).foregroundStyle(service.tint)
            }
        }
    }

    @ViewBuilder private func addButton(_ service: Service) -> some View {
        if service.quantity == 0 {
            Button {
                if service.id == 20 {
                    verifiedMinutes = nil
                    chosenService = 20
                    route = .service
                    return
                }
                adjust(service, 1)
                if service.id == 1 {
                    detailDuration = 30
                    cartPrices[1] = localPrice(1, minutes: 30, fallback: hourlyPrice(30))
                    chosenService = 1
                    route = .service
                }
            } label: { Image(systemName: "plus").font(.system(size: 21, weight: .semibold)).frame(width: 48, height: 44).background(.white, in: RoundedRectangle(cornerRadius: 13)) }
                .accessibilityLabel("Add \(service.name)")
        } else {
            HStack(spacing: 13) {
                Button { adjust(service, -1) } label: { Image(systemName: "minus").fontWeight(.bold) }
                    .accessibilityLabel("Decrease quantity of \(service.name)")
                Text("\(service.quantity)").font(.system(size: 14, weight: .bold))
                    .accessibilityLabel("Quantity: \(service.quantity)")
                Button { adjust(service, 1) } label: { Image(systemName: "plus").fontWeight(.bold) }
                    .accessibilityLabel("Increase quantity of \(service.name)")
            }.frame(height: 40).padding(.horizontal, 9).background(.white, in: RoundedRectangle(cornerRadius: 13))
        }
    }

    @ViewBuilder private func serviceThumbnail(_ service: Service) -> some View {
        switch service.id {
        case 0: Image("CapturedShaadi").resizable().scaledToFill()
        case 1: Image("CapturedHourlyCard").resizable().scaledToFill()
        case 2: Image("RepairedDeepBathroomCard").resizable().scaledToFill()
        case 20: Image("VerifiedCartPortrait").resizable().scaledToFill()
        default: serviceArtwork(service)
        }
    }

    private func serviceIcon(_ service: Service, size: CGFloat) -> some View {
        Group {
            serviceThumbnail(service)
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.16))
    }

    private var bottomBar: some View {
        HStack(spacing: 0) {
            tabButton(0, "house", "Home")
            tabButton(1, "list.clipboard", "Bookings")
            tabButton(2, "wallet.pass", "Money")
        }
        .padding(.horizontal, 18).padding(.top, 12).padding(.bottom, 22)
        .background(.white.shadow(.drop(color: .black.opacity(0.06), radius: 6, y: -3)))
    }
    private func tabButton(_ index: Int, _ icon: String, _ title: String) -> some View {
        Button {
            if index == 1 { bookingsReturnToProfile = false }
            walletFromShortcut = false
            tab = index
        } label: {
            HStack(spacing: 8) {
                let artwork = ["CapturedTabHome", "CapturedTabBookings", "CapturedTabMoney"][index]
                Image(index == tab ? artwork + "Selected" : artwork)
                    .renderingMode(.template).interpolation(.high).resizable().scaledToFit()
                    .frame(width: 25, height: 25).accessibilityHidden(true)
                Text(title).font(ProntoType.font(14.5, index == tab ? .medium : .regular))
            }.foregroundStyle(index == tab ? Color(red: 0.14, green: 0.40, blue: 0.83) : Color(red: 0.33, green: 0.35, blue: 0.38))
                .frame(maxWidth: .infinity).frame(height: 46)
                .background(index == tab ? Color(red: 0.92, green: 0.95, blue: 1) : .clear, in: RoundedRectangle(cornerRadius: 17))
        }.buttonStyle(.plain)
            .accessibilityLabel(title)
            .accessibilityAddTraits(index == tab ? .isSelected : [])
    }

    private var bookingsLoading: some View {
        let tint = Color(red: 0.89, green: 0.90, blue: 0.94)
        return VStack(alignment: .leading, spacing: 17) {
            Rectangle().fill(tint).frame(height: 147)
            VStack(alignment: .leading, spacing: 17) {
                Capsule().fill(tint).frame(width: 153, height: 17)
                HStack(spacing: 22) {
                    Capsule().fill(tint).frame(height: 39)
                    Capsule().fill(tint).frame(height: 39)
                }
                VStack(spacing: 22) {
                    ForEach(0..<3, id: \.self) { _ in
                        HStack(alignment: .top, spacing: 19) {
                            VStack(spacing: 4) {
                                Circle().fill(tint).frame(width: 9, height: 9)
                                Rectangle().fill(tint).frame(width: 2, height: 150)
                            }
                            VStack(alignment: .leading, spacing: 11) {
                                Capsule().fill(tint).frame(width: 166, height: 15)
                                Capsule().fill(tint).frame(width: 106, height: 11)
                                HStack(spacing: 11) {
                                    RoundedRectangle(cornerRadius: 12).fill(tint).frame(width: 44, height: 44)
                                    VStack(alignment: .leading, spacing: 7) {
                                        Capsule().fill(tint).frame(width: 112, height: 12)
                                        Capsule().fill(tint).frame(width: 78, height: 10)
                                    }
                                    Spacer()
                                }.padding(12).overlay(RoundedRectangle(cornerRadius: 11).strokeBorder(.black.opacity(0.06)))
                            }
                            .padding(15).background(.white, in: RoundedRectangle(cornerRadius: 16))
                        }
                    }
                }.padding(.top, 13).padding(.leading, 7)
            }.padding(.horizontal, 17)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .clipped().background(ProntoStyle.canvas)
        .accessibilityElement(children: .ignore).accessibilityLabel("Loading bookings")
    }

    private var bookingsPage: some View {
        VStack(spacing: 0) {
            HStack(spacing: 9) {
                if bookingsReturnToProfile {
                    Button { bookingsReturnToProfile = false; tab = 0; route = .profile } label: {
                        Image(systemName: "arrow.left").font(.system(size: 18, weight: .semibold)).frame(width: 23, height: 44)
                    }.accessibilityLabel("Back")
                }
                Text("My Bookings").font(ProntoType.font(17, .bold))
                Spacer()
                if !refreshingBookings {
                    Button { route = .supportChat } label: {
                        HStack(spacing: 5) {
                            Image("CapturedBookingsHelp").interpolation(.high).resizable().scaledToFit().frame(width: 18, height: 18)
                            Text("Help").font(ProntoType.font(14.5, .semibold))
                        }.padding(.horizontal, 13).frame(height: 38)
                            .overlay(Capsule().strokeBorder(Color.black.opacity(0.08)))
                    }
                }
            }.padding(.leading, 21).padding(.trailing, 17).frame(height: refreshingBookings ? 48 : 66)
                .padding(.top, -8)
                .background(.white.shadow(.drop(color: .black.opacity(0.05), radius: 2, y: 3)))
            if refreshingBookings {
                bookingsLoading
            } else {
                HStack(spacing: 0) { filterButton("Upcoming"); filterButton("Previous") }
                    .padding(4).background(.white, in: Capsule())
                    .overlay(Capsule().strokeBorder(Color.black.opacity(0.08)))
                    .padding(.horizontal, 17).padding(.top, 13)
                GeometryReader { geometry in
                    let bookings = demoBookings.filter { $0.isUpcoming() == (bookingFilter == "Upcoming") }
                        .sorted { $0.startsAt < $1.startsAt }
                    if gatewayEnabled {
                        liveBookingHistory
                    } else if bookings.isEmpty {
                        VStack(spacing: 10) {
                            Image("SevamCapturedBookingsCalendar").resizable().scaledToFit().frame(width: 122, height: 145)
                                .accessibilityHidden(true)
                            Text("No bookings found").font(ProntoType.font(15)).foregroundStyle(Color(white: 0.58))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.top, min(92, max(0, geometry.size.height - 190) / 2))
                    } else {
                        ScrollView {
                            LazyVStack(spacing: 12) {
                                ForEach(bookings) { booking in
                                    Button {
                                        if booking.isUpcoming() && (booking.verifiedUpgrade || booking.items.contains { $0.serviceID == 20 }) {
                                            selectedVerifiedDemoBooking = booking
                                        } else {
                                            selectedDemoBooking = booking
                                        }
                                    } label: {
                                        demoBookingCard(booking)
                                    }.buttonStyle(.plain)
                                        .accessibilityIdentifier(booking.localBackendID == nil ? "demo-booking-\(booking.id)" : "local-backend-booking-\(booking.localBackendID ?? 0)-\(booking.localBackendRequestID ?? "")")
                                }
                            }.padding(17)
                        }
                    }
                }
            }
        }
        .foregroundStyle(ProntoStyle.ink).background(.white).padding(.bottom, bookingsReturnToProfile ? 0 : 80)
        .task {
            if gatewayEnabled { await refreshGatewayBookings() }
            if localCheckoutRequested { await refreshLocalBookingStatuses() }
        }
        .sheet(isPresented: $showGatewaySignIn, onDismiss: {
            Task { await refreshGatewayBookings() }
        }) {
            if let gateway = liveGateway {
                SevamGatewaySignIn(gateway: gateway) { showGatewaySignIn = false }
            }
        }
        .sheet(item: $selectedLiveBooking) { booking in
            liveBookingDetails(booking)
        }
        .sheet(item: $selectedDemoBooking) { booking in
            demoBookingDetails(booking).presentationDragIndicator(.visible)
        }
        .fullScreenCover(item: $selectedVerifiedDemoBooking) { booking in
            verifiedDemoBookingStatus(booking)
                .preferredColorScheme(.dark)
        }
    }

    private var demoBookings: [ProntoDemoBooking] {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--preview-bookings") { return [] }
        #endif
        return (try? JSONDecoder().decode([ProntoDemoBooking].self, from: Data(demoBookingsData.utf8))) ?? []
    }

    private func saveDemoBookings(_ bookings: [ProntoDemoBooking]) {
        if let data = try? JSONEncoder().encode(bookings), let json = String(data: data, encoding: .utf8) {
            demoBookingsData = json
        }
    }

    @MainActor private func refreshLocalBookingStatuses() async {
        guard let api = ProntoLocalAPI(), api.supportsLocalBookingTests,
              demoBookings.contains(where: { $0.localBackendID != nil }) else { return }
        refreshingBookings = true
        defer { refreshingBookings = false }
        guard let receipts = try? await api.localBookingHistory() else { return }
        guard !Task.isCancelled else { return }
        var bookings = demoBookings
        var changed = false
        for index in bookings.indices {
            guard let id = bookings[index].localBackendID, let key = bookings[index].localBackendRequestID,
                  let receipt = receipts.first(where: { $0.id == id && $0.request?.clientRequestID == key }) else { continue }
            let status: ProntoDemoBooking.Status = receipt.status == "cancelled" ? .cancelled : .scheduled
            if bookings[index].status != status {
                bookings[index].status = status
                changed = true
            }
        }
        if changed { saveDemoBookings(bookings) }
    }

    private func demoDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_IN")
        formatter.timeZone = ProntoScheduleCalendar.india.timeZone
        formatter.dateFormat = "EEE, d MMM · h:mm a"
        return formatter.string(from: date)
    }

    private func demoAmount(_ paise: Int) -> String {
        paise.isMultiple(of: 100) ? "₹\(paise / 100)" : String(format: "₹%.2f", Double(paise) / 100)
    }

    private func demoBookingCard(_ booking: ProntoDemoBooking) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(booking.localBackendID == nil ? "Demo booking" : "Local booking")
                    .font(ProntoType.font(12, .medium)).foregroundStyle(ProntoStyle.brandBlue)
                Spacer()
                Text(booking.status == .cancelled ? "Cancelled" : booking.localBackendID == nil ? "Scheduled" : "Local pending")
                    .font(ProntoType.font(12, .medium)).foregroundStyle(ProntoStyle.muted)
            }
            Text(booking.items.map(\.displayName).joined(separator: ", "))
                .font(ProntoType.font(16, .bold)).foregroundStyle(ProntoStyle.ink)
            Text(demoDate(booking.startsAt)).font(ProntoType.font(13, .medium))
            if let recurrence = booking.recurrence {
                Text("\(recurrence) · \(booking.visits) visits")
                    .font(ProntoType.font(12, .medium)).foregroundStyle(ProntoStyle.muted)
            }
            Text(booking.address).font(ProntoType.font(12)).foregroundStyle(ProntoStyle.muted).lineLimit(2)
            HStack {
                Text(demoAmount(booking.totalPaise)).font(ProntoType.font(14, .bold))
                Spacer()
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold))
            }
        }
        .foregroundStyle(ProntoStyle.ink)
        .padding(16).frame(maxWidth: .infinity, alignment: .leading)
        .background(.white, in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(Color.black.opacity(0.09)))
    }

    private func demoBookingDetails(_ booking: ProntoDemoBooking) -> some View {
        ScrollView {
        VStack(alignment: .leading, spacing: 18) {
            Text("Booking details").font(ProntoType.font(21, .bold))
            demoBookingCard(booking)
            ForEach(booking.items, id: \.serviceID) { item in
                Text("\(item.displayName) · \(item.minutes) mins × \(item.quantity)")
                    .font(ProntoType.font(14, .medium))
            }
            if let recurrence = booking.recurrence {
                Text("\(recurrence) · \(booking.visits) visits").font(ProntoType.font(14))
                if let dates = booking.recurrenceDates, !dates.isEmpty {
                    DisclosureGroup("Visit schedule") {
                        ForEach(Array(dates.enumerated()), id: \.offset) { index, date in
                            Text("\(index + 1). \(demoDate(date))")
                                .font(ProntoType.font(13)).frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.vertical, 4)
                        }
                    }.font(ProntoType.font(14, .medium))
                }
            }
            Text(booking.localBackendID == nil
                 ? "This booking is saved on this device only. No payment or professional assignment has occurred."
                 : "This booking is pending in the local development service. No payment or professional assignment has occurred.")
                .font(ProntoType.font(13)).foregroundStyle(ProntoStyle.muted)
            if booking.isUpcoming() {
                Button("Cancel demo booking", role: .destructive) {
                    Task { if await cancelDemoBooking(booking) { selectedDemoBooking = nil } }
                }
                .disabled(cancellingBooking)
            }
            Button("Done") { selectedDemoBooking = nil }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(22)
        }
        .presentationDetents([.medium, .large])
        .alert(item: $localNotice) { notice in Alert(title: Text(notice.title), message: Text(notice.message), dismissButton: .default(Text("OK"))) }
    }

    @MainActor private func cancelDemoBooking(_ booking: ProntoDemoBooking) async -> Bool {
        guard !cancellingBooking else { return false }
        cancellingBooking = true
        defer { cancellingBooking = false }
        if let id = booking.localBackendID {
            guard let api = ProntoLocalAPI(), api.supportsLocalBookingTests else {
                localNotice = LocalNotice(title: "Cancellation unavailable", message: "Reconnect the local development service to cancel this booking.")
                return false
            }
            do {
                guard let requestID = booking.localBackendRequestID else {
                    throw ProntoLocalAPI.BookingError(message: "The original booking reference is missing.")
                }
                _ = try await api.cancelLocalBooking(id: id, expectedRequestID: requestID)
            }
            catch {
                localNotice = LocalNotice(title: "Cancellation failed", message: error.localizedDescription)
                return false
            }
        }
        var bookings = demoBookings
        if let index = bookings.firstIndex(where: { $0.id == booking.id }) {
            bookings[index].status = .cancelled
            saveDemoBookings(bookings)
            return true
        }
        return false
    }

    private func verifiedDemoBookingStatus(_ booking: ProntoDemoBooking) -> some View {
        let headerBlue = Color(red: 0.02, green: 0.26, blue: 0.75)
        return VStack(spacing: 0) {
            VStack(spacing: 0) {
                HStack {
                    Button { selectedVerifiedDemoBooking = nil } label: {
                        Image(systemName: "arrow.left")
                            .font(.system(size: 20, weight: .medium))
                            .frame(width: 45, height: 45)
                            .background(ProntoStyle.brandNavy.opacity(0.23), in: Circle())
                    }.accessibilityLabel("Back")
                    Spacer()
                    Menu {
                        Button("Cancel demo booking", role: .destructive) {
                            Task { if await cancelDemoBooking(booking) { selectedVerifiedDemoBooking = nil } }
                        }
                        .disabled(cancellingBooking)
                        Button("Done") { selectedVerifiedDemoBooking = nil }
                    } label: {
                        VStack(spacing: 3) {
                            ForEach(0..<3) { _ in
                                Circle().frame(width: 3, height: 3)
                            }
                        }
                            .foregroundStyle(.white)
                            .frame(width: 45, height: 45)
                            .background(ProntoStyle.brandNavy.opacity(0.23), in: Circle())
                    }.accessibilityLabel("Booking options")
                }.padding(.horizontal, 17)
                Image(systemName: "checkmark")
                    .font(.system(size: 25, weight: .heavy))
                    .foregroundStyle(ProntoStyle.brandBlue)
                    .frame(width: 49, height: 49)
                    .background(.white, in: Circle())
                    .accessibilityHidden(true)
                Text("Getting things ready")
                    .font(ProntoType.font(25, .bold))
                    .padding(.top, 17)
                    .padding(.bottom, 39)
            }
            .padding(.top, 5)
            .frame(maxWidth: .infinity)
            .foregroundStyle(.white)
            .background(headerBlue)
            ScrollView {
                VStack(spacing: 15) {
                    HStack(spacing: 0) {
                        Text("Scheduled for")
                            .font(ProntoType.font(16, .bold))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 17)
                        Text(demoDate(booking.startsAt))
                            .font(ProntoType.font(13, .bold))
                            .multilineTextAlignment(.center)
                            .foregroundStyle(.white)
                            .frame(width: 100)
                            .frame(minHeight: 76)
                            .background(headerBlue)
                    }
                    .frame(minHeight: 76)
                    .background(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 13))
                    .overlay(RoundedRectangle(cornerRadius: 13).strokeBorder(ProntoStyle.brandBlue, lineWidth: 1))
                    VStack(alignment: .leading, spacing: 14) {
                        HStack(spacing: 13) {
                            Image("SevamVerifiedSampleProfessional").resizable().scaledToFit()
                                .frame(width: 64, height: 64)
                                .clipShape(RoundedRectangle(cornerRadius: 15))
                                .accessibilityHidden(true)
                            Text("Hello, I’m Rupa, your Sevam professional.")
                                .font(ProntoType.font(15, .medium))
                        }
                        Divider()
                        Label("Sample professional", systemImage: "briefcase.fill")
                            .font(ProntoType.font(13, .medium))
                            .foregroundStyle(ProntoStyle.muted)
                        HStack {
                            Text("Service OTP")
                                .font(ProntoType.font(14, .medium))
                            Spacer()
                            Text("Unavailable")
                                .font(ProntoType.font(12, .medium))
                                .foregroundStyle(.white)
                                .padding(8)
                                .background(ProntoStyle.ink, in: RoundedRectangle(cornerRadius: 8))
                        }
                        .padding(10)
                        .background(Color(red: 0.97, green: 0.94, blue: 0.90), in: RoundedRectangle(cornerRadius: 12))
                        Text("Demo only. No professional has been assigned and no recording has started.")
                            .font(ProntoType.font(13))
                            .foregroundStyle(ProntoStyle.serviceBody)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(15)
                    .background(.white, in: RoundedRectangle(cornerRadius: 17))
                    HStack(spacing: 13) {
                        Image(systemName: "checkmark.shield.fill")
                            .font(.system(size: 25))
                            .foregroundStyle(.white)
                            .frame(width: 45, height: 45)
                            .background(ProntoStyle.brandBlue, in: Circle())
                        Text("Sevam Verified").font(ProntoType.font(16, .bold))
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(15)
                    .background(.white, in: RoundedRectangle(cornerRadius: 17))
                    ShareLink(item: "Sevam demo booking · \(booking.items.map(\.displayName).joined(separator: ", ")) · \(demoDate(booking.startsAt))") {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Booked for someone else?")
                                    .font(ProntoType.font(16, .bold))
                                Text("Share your booking details with them")
                                    .font(ProntoType.font(13))
                                    .foregroundStyle(ProntoStyle.serviceBody)
                            }
                            Spacer()
                            Image(systemName: "square.and.arrow.up")
                                .font(.system(size: 19, weight: .semibold))
                                .foregroundStyle(.white)
                                .frame(width: 43, height: 43)
                                .background(headerBlue, in: Circle())
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(15)
                        .background(.white, in: RoundedRectangle(cornerRadius: 17))
                    }
                    .buttonStyle(.plain)
                    demoBookingCard(booking)
                    Button("Cancel demo booking", role: .destructive) {
                        Task { if await cancelDemoBooking(booking) { selectedVerifiedDemoBooking = nil } }
                    }.font(ProntoType.font(15, .medium)).padding(.vertical, 12).disabled(cancellingBooking)
                }
                .padding(.horizontal, 21)
                .padding(.vertical, 17)
            }
            .background(Color(red: 0.94, green: 0.94, blue: 0.97))
        }
        .foregroundStyle(ProntoStyle.serviceInk)
        .background(headerBlue.ignoresSafeArea(edges: .top))
        .alert(item: $localNotice) { notice in Alert(title: Text(notice.title), message: Text(notice.message), dismissButton: .default(Text("OK"))) }
    }

    private func filterButton(_ title: String) -> some View {
        Button { withAnimation(.easeInOut(duration: 0.2)) { bookingFilter = title } } label: {
            Text(title).font(ProntoType.font(13, .semibold))
                .foregroundStyle(bookingFilter == title ? .white : ProntoStyle.ink)
                .frame(maxWidth: .infinity).frame(height: 37)
                .background(bookingFilter == title ? Color(red: 0.24, green: 0.31, blue: 0.43) : .clear, in: Capsule())
        }.buttonStyle(.plain).accessibilityAddTraits(bookingFilter == title ? .isSelected : [])
    }

    private var moneyPage: some View {
        ScrollViewReader { reader in
            ScrollView(showsIndicators: false) {
                VStack(spacing: 0) {
                    walletHero("SevamCapturedMoneyHero") { walletFromShortcut = false; tab = 0 } help: {
                        withAnimation { reader.scrollTo("walletHelp", anchor: .bottom) }
                    }
                    VStack(spacing: 17) {
                        VStack(spacing: 13) {
                            Button { showWalletBalance = true } label: {
                                HStack(spacing: 8) {
                                    Text("Wallet Balance").font(ProntoType.font(15))
                                    Image(systemName: "info.circle").font(.system(size: 13))
                                }
                            }.buttonStyle(.plain)
                            Text("₹0").font(ProntoType.font(51, .bold)).foregroundStyle(ProntoStyle.brandBlue)
                            Text("Your balance is low. Please add money to continue enjoying coin benefits")
                                .font(ProntoType.font(12)).multilineTextAlignment(.center)
                                .foregroundStyle(Color(white: 0.62)).padding(.horizontal, 24).padding(.bottom, 3)
                            Image("SevamCapturedMoneyOffer").resizable().aspectRatio(892.0 / 160, contentMode: .fit)
                                .clipShape(RoundedRectangle(cornerRadius: 16))
                                .accessibilityLabel("Get 5% extra on adding ₹250 or more")
                        }.padding(.top, 18).padding(.bottom, 4).padding(.horizontal, 4)
                            .background(.white, in: RoundedRectangle(cornerRadius: 19))
                            .shadow(color: .black.opacity(0.04), radius: 15, y: 8)
                        VStack(alignment: .leading, spacing: 14) {
                            Text("Add money").font(ProntoType.font(17, .bold)).padding(.bottom, 3)
                            HStack(spacing: 0) {
                                Text("₹")
                                TextField("250", value: $walletAmount, format: .number.grouping(.never))
                                    .keyboardType(.numberPad).accessibilityLabel("Amount to add")
                            }.font(ProntoType.font(34, .bold))
                                .padding(.horizontal, 18).frame(height: 79)
                                .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Color.black.opacity(0.13)))
                            Text("You will get ₹\(walletCredit) in the wallet!")
                                .font(ProntoType.font(13)).foregroundStyle(ProntoStyle.serviceBody)
                            HStack(spacing: 14) { moneyOption(250); moneyOption(500); moneyOption(1000) }
                                .padding(.bottom, 16)
                            Button {
                                localNotice = LocalNotice(title: "Payment unavailable", message: "Payments are not connected in this local recreation.")
                            } label: {
                                Text("Add ₹\(walletAmount) to wallet").font(ProntoType.font(17, .bold)).foregroundStyle(.white)
                                    .frame(maxWidth: .infinity).frame(height: 59)
                                    .background(ProntoStyle.brandBlue, in: RoundedRectangle(cornerRadius: 16))
                            }.disabled(walletAmount <= 0)
                        }.padding(13).background(.white, in: RoundedRectangle(cornerRadius: 17))
                        walletExplanations
                            .padding(.bottom, walletFromShortcut ? 44 : 122)
                            .id("walletHelp")
                    }.padding(.horizontal, 13).padding(.top, -44)
                }
            }.background(ProntoStyle.canvas).ignoresSafeArea()
            #if DEBUG
            .onAppear {
                if ProcessInfo.processInfo.arguments.contains("--preview-money-help") {
                    DispatchQueue.main.async { reader.scrollTo("walletHelp", anchor: .bottom) }
                }
            }
            #endif
        }
        .foregroundStyle(ProntoStyle.ink)
        .fullScreenCover(isPresented: $showGiftClaim) { giftClaimPage }
    }

    private var walletCredit: String {
        let amount = Decimal(walletAmount)
        let credit = amount >= 250 ? amount * Decimal(105) / 100 : amount
        return NSDecimalNumber(decimal: credit).stringValue
    }

    private func moneyOption(_ amount: Int) -> some View {
        Button { walletAmount = amount } label: {
            Text("₹" + String(amount)).font(.system(size: 16, weight: .bold))
                .frame(maxWidth: .infinity).frame(height: 50)
                .background(walletAmount == amount ? ProntoStyle.brandWash : Color(white: 0.98), in: RoundedRectangle(cornerRadius: 13))
                .overlay(RoundedRectangle(cornerRadius: 13).strokeBorder(walletAmount == amount ? ProntoStyle.brandBlue.opacity(0.8) : Color.black.opacity(0.08), lineWidth: 1.7))
                .overlay(alignment: .bottom) {
                    Text("+₹" + NSDecimalNumber(decimal: Decimal(amount) / 20).stringValue)
                        .font(.system(size: 10, weight: .bold)).foregroundStyle(.white)
                        .padding(.horizontal, 7).padding(.vertical, 3)
                        .background(Color(red: 0.18, green: 0.50, blue: 0.94), in: RoundedRectangle(cornerRadius: 3))
                        .offset(y: 8)
                }
        }.buttonStyle(.plain).accessibilityAddTraits(walletAmount == amount ? .isSelected : [])
    }

    private func walletHero(_ artwork: String, back: @escaping () -> Void, help: @escaping () -> Void) -> some View {
        Image(artwork).resizable().aspectRatio(620.0 / 368, contentMode: .fit)
            .accessibilityLabel(artwork == "SevamCapturedMoneyHero" ? "Sevam Money" : "Claim a Gift Card")
            .overlay(alignment: .top) {
                HStack {
                    Button(action: back) { Image(systemName: "chevron.left").font(.system(size: 23, weight: .light)) }
                        .accessibilityLabel("Back")
                    Spacer()
                    Button(action: help) { Image(systemName: "questionmark").font(.system(size: 21, weight: .bold)) }
                        .accessibilityLabel("Help")
                }
                .buttonStyle(WalletHeaderButtonStyle())
                .padding(.horizontal, 17).padding(.top, 62)
            }
    }

    private var walletExplanations: some View {
        VStack(spacing: 17) {
            Button { showGiftClaim = true } label: {
                HStack(spacing: 13) {
                    Image("SevamCapturedGiftClaimIcon").resizable().frame(width: 39, height: 39).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 5) {
                        Text("Claim a gift card").font(ProntoType.font(15, .bold))
                        Text("Enter gift card details to claim").font(ProntoType.font(12)).foregroundStyle(Color(white: 0.60))
                    }
                    Spacer()
                    Image(systemName: "chevron.right").foregroundStyle(Color(white: 0.65))
                }.padding(13).background(.white, in: RoundedRectangle(cornerRadius: 16))
            }.buttonStyle(.plain)
            HStack(spacing: 0) {
                moneyBenefit("SevamCapturedWalletReward", "Earn Rewards", "on every top-up")
                Divider().frame(height: 64)
                moneyBenefit("SevamCapturedWalletCheckout", "Quick Checkout", "on every booking")
                Divider().frame(height: 64)
                moneyBenefit("SevamCapturedWalletAccess", "Universal Access", "on all bookings")
            }.padding(.vertical, 15)
            walletSteps(title: "How it works", lines: [
                "Add money to your Sevam wallet and receive promotional rewards.",
                "Checkout instantly with balance in your Sevam wallet across all orders.",
                "Wallet balance cannot be withdrawn and can only be used on Sevam, in accordance with applicable laws."
            ])
            walletSteps(title: "Using your Balance", lines: [
                "Seamlessly pay for bookings with balance in your wallet at Sevam.",
                "Promotional rewards expire 15 days after being credited.",
                "Cash balance expires 1 year from the date of credit."
            ], connected: false)
        }
    }

    private func walletSteps(title: String, lines: [String], connected: Bool = true) -> some View {
        VStack(alignment: .leading, spacing: 13) {
            Text(title).font(ProntoType.font(17, .semibold))
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(lines.enumerated()), id: \.offset) { index, line in
                    HStack(alignment: .top, spacing: 13) {
                        Image(systemName: connected ? "circle.fill" : "sparkle")
                            .font(.system(size: 11)).foregroundStyle(ProntoStyle.brandBlue)
                            .frame(width: 11).padding(.top, 5)
                            .accessibilityHidden(true)
                        Text(line).font(ProntoType.font(12.6)).lineSpacing(5)
                            .foregroundStyle(Color(white: 0.15))
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(minHeight: 23, alignment: .topLeading)
                    .padding(.bottom, index < lines.count - 1 ? 13 : 0)
                    .background(alignment: .leading) {
                        if connected && index < lines.count - 1 {
                            GeometryReader { bounds in
                                Path { path in
                                    path.move(to: CGPoint(x: 5.5, y: 15))
                                    path.addLine(to: CGPoint(x: 5.5, y: bounds.size.height + 3))
                                }
                                .stroke(ProntoStyle.brandBlue.opacity(0.7), style: StrokeStyle(lineWidth: 1.3, dash: [4, 4]))
                            }.frame(width: 11)
                        }
                    }
                }
            }
        }.padding(13).padding(.bottom, 13).background(.white, in: RoundedRectangle(cornerRadius: 17))
    }

    private var walletBalanceOverlay: some View {
        GeometryReader { geometry in
            ZStack(alignment: .bottom) {
                Color.black.opacity(0.48).onTapGesture { showWalletBalance = false }
                VStack(spacing: 17) {
                    HStack {
                        Text("Wallet Balance").font(ProntoType.font(19, .bold))
                        Spacer()
                        Button { showWalletBalance = false } label: {
                            Image(systemName: "xmark.circle.fill").font(.system(size: 21)).foregroundStyle(Color(white: 0.78))
                        }.accessibilityLabel("Close")
                    }.padding(.horizontal, 17)
                    VStack(spacing: 6) {
                        billRow("Cash Balance", "₹0")
                        billRow("Reward Balance", "₹0")
                        Divider()
                        billRow("Total Balance", "₹0", bold: true)
                    }.padding(13).background(.white, in: RoundedRectangle(cornerRadius: 17)).padding(.horizontal, 13)
                    Button("Ok, got it!") { showWalletBalance = false }
                        .font(ProntoType.font(17, .semibold)).foregroundStyle(.white)
                        .frame(maxWidth: .infinity).frame(height: 47)
                        .background(ProntoStyle.brandBlue, in: RoundedRectangle(cornerRadius: 9))
                        .padding(.top, 17).padding(.horizontal, 13).padding(.bottom, 31)
                        .background(.white)
                }
                .padding(.top, 24)
                .background(ProntoStyle.canvas, in: UnevenRoundedRectangle(topLeadingRadius: 14, topTrailingRadius: 14))
            }
        }.ignoresSafeArea().accessibilityAddTraits(.isModal)
    }

    private var giftClaimPage: some View {
        VStack(spacing: 0) {
            ScrollViewReader { reader in
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 26) {
                        walletHero("SevamCapturedClaimGiftHero") {
                            showGiftClaim = false
                        } help: {
                            withAnimation { reader.scrollTo("giftInstructions", anchor: .center) }
                        }
                        VStack(alignment: .leading, spacing: 17) {
                            Text("Enter your Gift Voucher Code here").font(ProntoType.font(14)).foregroundStyle(Color(white: 0.62))
                            TextField("", text: $giftCardCode, prompt: Text("Enter gift card code").foregroundStyle(Color(white: 0.52)))
                                .accessibilityLabel("Enter gift card code")
                                .textInputAutocapitalization(.characters).autocorrectionDisabled()
                                .font(ProntoType.font(15)).padding(.horizontal, 16).frame(height: 50)
                                .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Color.black.opacity(0.14)))
                        }.padding(14).background(.white, in: RoundedRectangle(cornerRadius: 18)).padding(.horizontal, 13)
                        walletSteps(title: "How it works", lines: [
                            "Enter your gift voucher code in the field above",
                            "Tap ’Apply’ to verify your voucher",
                            "Credits are instantly added to your Sevam wallet"
                        ]).padding(.horizontal, 13).padding(.top, -8).id("giftInstructions")
                    }.padding(.bottom, 25)
                }
            }
            Button {
                localNotice = LocalNotice(title: giftCardCode.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Enter gift card code" : "Gift card unavailable", message: giftCardCode.isEmpty ? "Please enter your gift card code." : "Gift card redemption requires a connected service.")
            } label: {
                Text("Apply").font(ProntoType.font(16, .semibold)).foregroundStyle(.white)
                    .frame(maxWidth: .infinity).frame(height: 48)
                    .background(ProntoStyle.brandBlue, in: RoundedRectangle(cornerRadius: 9))
            }.padding(.horizontal, 17).padding(.top, 13).background(Color.white.ignoresSafeArea(edges: .bottom))
        }.background(ProntoStyle.canvas).foregroundStyle(ProntoStyle.ink).ignoresSafeArea(edges: .top)
            .alert(item: $localNotice) { notice in Alert(title: Text(notice.title), message: Text(notice.message), dismissButton: .default(Text("OK"))) }
    }

    private func moneyBenefit(_ artwork: String, _ title: String, _ detail: String) -> some View {
        VStack(spacing: 5) {
            Image(artwork).resizable().frame(width: 39, height: 39).accessibilityHidden(true)
                .padding(.bottom, 4)
            Text(title).font(ProntoType.font(12, .semibold))
                .lineLimit(1).minimumScaleFactor(0.8)
            Text(detail).font(ProntoType.font(11.5)).lineLimit(1).minimumScaleFactor(0.8)
        }.foregroundStyle(Color(white: 0.52)).frame(maxWidth: .infinity)
    }

    private var schedulePage: some View {
        VStack(spacing: 0) {
            HStack { Button { route = nil } label: { Image(systemName: "arrow.left").font(.system(size: 19, weight: .semibold)) }; Text("Schedule for later").font(.system(size: 18, weight: .semibold)); Spacer() }.foregroundStyle(ProntoStyle.ink).padding(.horizontal, 25).padding(.top, 55).padding(.bottom, 18).background(.white)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) { ForEach(ProntoScheduleCalendar.dayLabels(), id: \.self) { day in
                    Button { chosenDay = day; chosenSlot = nil } label: { Text(day).font(.system(size: 14, weight: chosenDay == day ? .bold : .medium)).foregroundStyle(ProntoStyle.ink).padding(.horizontal, 20).padding(.vertical, 13).background(chosenDay == day ? ProntoStyle.brandWash : .white, in: RoundedRectangle(cornerRadius: 13)).overlay(RoundedRectangle(cornerRadius: 13).stroke(chosenDay == day ? ProntoStyle.brandBlue.opacity(0.5) : Color.black.opacity(0.08))) }
                } }.padding(.horizontal, 24)
            }.padding(.bottom, 15).background(.white)
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 25) {
                    VStack(alignment: .leading, spacing: 22) {
                        VStack(alignment: .leading, spacing: 13) {
                            Text("Service duration").font(.system(size: 16, weight: .semibold)).foregroundStyle(ProntoStyle.muted)
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 13) {
                                    ForEach(scheduleOptions, id: \.minutes) { option in
                                        scheduleDurationCard(option.minutes, price: option.price, original: option.originalPrice)
                                    }
                                }.padding(.horizontal, 2)
                            }
                        }
                        VStack(alignment: .leading, spacing: 13) {
                            Text("Service start time").font(.system(size: 16, weight: .semibold)).foregroundStyle(ProntoStyle.muted)
                            HStack(spacing: 0) { periodButton("Morning", "sunrise"); periodButton("Afternoon", "sun.max"); periodButton("Evening", "moon") }.padding(3).background(.white, in: Capsule()).overlay(Capsule().stroke(Color.black.opacity(0.07)))
                        }
                        if usesLocalAvailability && availabilityFailedKey == scheduleRequestKey {
                            VStack(spacing: 12) {
                                Text("Couldn't load available times.").foregroundStyle(ProntoStyle.muted)
                                Button("Try again") { availabilityRetry += 1 }
                                    .font(.system(size: 15, weight: .semibold)).foregroundStyle(ProntoStyle.brandBlue)
                            }.frame(maxWidth: .infinity).padding(.vertical, 28)
                        } else if usesLocalAvailability && availabilityKey != scheduleRequestKey {
                            ProgressView("Checking available times")
                                .frame(maxWidth: .infinity).padding(.vertical, 28)
                        } else if scheduleSlots.isEmpty {
                            soldOutScheduleCard(title: "More slots open between 7–11 AM on the same day. Instant slots become available throughout the day.")
                        } else {
                            VStack(spacing: 0) {
                                HStack(spacing: 10) { Image(systemName: "checkmark.seal.fill").font(.system(size: 30)).foregroundStyle(ProntoStyle.brandBlue); VStack(alignment: .leading, spacing: 3) { HStack { Text("Sevam Verified").font(.system(size: 14, weight: .bold)); Image(systemName: "arrow.right.circle.fill").font(.system(size: 13)).foregroundStyle(.white.opacity(0.75)) }; Text("Top rated pros, recorded service").font(.system(size: 11)) }; Spacer(minLength: 0); Image("SevamCleanerHero").resizable().scaledToFit().frame(width: 58, height: 64, alignment: .bottom).clipped() }.foregroundStyle(.white).padding(.leading, 14).frame(height: 66).background(LinearGradient(colors: [Color(red: 0.03, green: 0.20, blue: 0.50), Color(red: 0.02, green: 0.09, blue: 0.25)], startPoint: .leading, endPoint: .trailing), in: UnevenRoundedRectangle(topLeadingRadius: 18, topTrailingRadius: 18))
                                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 9) {
                                    ForEach(scheduleSlots, id: \.self) { slot in
                                        Button {
                                            chosenSlot = slot
                                        } label: { Text(slot).font(.system(size: 12, weight: chosenSlot == slot ? .bold : .medium)).foregroundStyle(ProntoStyle.ink).frame(maxWidth: .infinity).frame(height: 40).background(chosenSlot == slot ? ProntoStyle.brandWash : .white, in: RoundedRectangle(cornerRadius: 12)).overlay(RoundedRectangle(cornerRadius: 12).stroke(chosenSlot == slot ? ProntoStyle.brandBlue : Color.black.opacity(0.08))) }
                                    }
                                }.padding(10).background(.white, in: UnevenRoundedRectangle(bottomLeadingRadius: 18, bottomTrailingRadius: 18)).overlay(UnevenRoundedRectangle(bottomLeadingRadius: 18, bottomTrailingRadius: 18).stroke(Color.black.opacity(0.08)))
                            }
                            VStack(alignment: .leading, spacing: 12) { HStack { Text("Standard slots").font(.system(size: 15, weight: .semibold)); Image(systemName: "arrow.right"); Spacer() }; Text("All our Pros are busy making homes shine ✨ Try another date or check back in a bit.").font(.system(size: 14)).foregroundStyle(ProntoStyle.muted) }.padding(18).background(.white, in: RoundedRectangle(cornerRadius: 18))
                        }
                    }.padding(20).background(.white, in: RoundedRectangle(cornerRadius: 24)).shadow(color: .black.opacity(0.04), radius: 10, y: 4)
                    VStack(alignment: .leading, spacing: 5) { Text("NOTE").font(.system(size: 11, weight: .bold)).tracking(1); Text("Professionals arrive within 30 minutes of the selected slot.").font(.system(size: 14)).foregroundStyle(ProntoStyle.muted) }.padding(.horizontal, 6).padding(.bottom, 15)
                }.padding(.horizontal, 20).padding(.top, 20)
            }.background(ProntoStyle.canvas)
            Button {
                guard let chosenSlot, scheduleSlots.contains(chosenSlot) else { return }
                if let idx = services.firstIndex(where: { $0.id == chosenService }) { services[idx].quantity += 1 }
                if let option = scheduleOptions.first(where: { $0.minutes == scheduleMinutes }) {
                    cartPrices[chosenService] = localPrice(chosenService, minutes: scheduleMinutes, fallback: option.price)
                }
                switch chosenService {
                case 0: bundleMinutes = scheduleMinutes
                case 1: detailDuration = scheduleMinutes
                default: otherServiceDurations[chosenService] = scheduleMinutes
                }
                cartScheduleDay = chosenDay
                cartScheduleSlot = chosenSlot
                cartScheduleSurcharge = 0
                cartMode = "Scheduled"
                route = .cart
            } label: { Text("Add to cart").font(.system(size: 17, weight: .bold)).foregroundStyle(.white).frame(maxWidth: .infinity).padding(.vertical, 17).background(chosenSlot == nil ? Color.gray.opacity(0.30) : ProntoStyle.brandBlue, in: RoundedRectangle(cornerRadius: 14)) }.disabled(chosenSlot == nil).padding(.horizontal, 28).padding(.vertical, 13).background(.white)
        }.background(.white).ignoresSafeArea(edges: .top)
            .onAppear {
                if !scheduleOptions.contains(where: { $0.minutes == scheduleMinutes }) {
                    scheduleMinutes = scheduleOptions.first?.minutes ?? 30
                    chosenSlot = nil
                }
            }
            .task(id: "\(scheduleRequestKey)|\(availabilityRetry)") { await loadLocalAvailability() }
    }
    private func soldOutScheduleCard(title: String) -> some View {
        VStack(spacing: 20) { Image(systemName: "tag.slash.fill").font(.system(size: 40)).foregroundStyle(.red.opacity(0.75)); Text("SOLD OUT").font(.system(size: 15, weight: .black)).foregroundStyle(.red); Text("FULLY BOOKED").font(.system(size: 13, weight: .bold)).tracking(2).foregroundStyle(ProntoStyle.muted); Text(title).font(.system(size: 16, weight: .medium)).multilineTextAlignment(.center).foregroundStyle(ProntoStyle.ink) }.frame(maxWidth: .infinity).padding(.horizontal, 28).padding(.vertical, 34)
    }
    private var soldOutPlacard: some View {
        ZStack {
            Path { path in
                path.move(to: CGPoint(x: 50, y: 3))
                path.addLine(to: CGPoint(x: 25, y: 30))
                path.move(to: CGPoint(x: 50, y: 3))
                path.addLine(to: CGPoint(x: 75, y: 30))
            }.stroke(Color.gray.opacity(0.55), lineWidth: 1.2)
            Circle().fill(ProntoStyle.brandBlue).frame(width: 6, height: 6).position(x: 50, y: 3)
            Text("SOLD OUT").font(.system(size: 11, weight: .black)).tracking(0.5).foregroundStyle(.red)
                .padding(.horizontal, 5).padding(.vertical, 4).background(.white)
                .overlay(Rectangle().stroke(Color.red, lineWidth: 1.8))
                .rotationEffect(.degrees(-7)).position(x: 50, y: 43)
        }.frame(width: 100, height: 62)
    }
    private func scheduleModeButton(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.system(size: 13, weight: .semibold)).foregroundStyle(selected ? .white : ProntoStyle.ink).frame(maxWidth: .infinity).padding(.vertical, 11).background(selected ? ProntoStyle.brandBlue : .clear, in: Capsule())
        }
    }
    private func periodButton(_ title: String, _ icon: String) -> some View {
        Button { chosenPeriod = title; chosenSlot = nil } label: { HStack(spacing: 6) { Image(systemName: icon); Text(title) }.font(.system(size: 13, weight: .semibold)).foregroundStyle(chosenPeriod == title ? .white : ProntoStyle.ink).frame(maxWidth: .infinity).padding(.vertical, 12).background(chosenPeriod == title ? ProntoStyle.brandBlue : .clear, in: Capsule()) }
    }

    private var scheduleOptions: [(minutes: Int, price: Int, originalPrice: Int?)] {
        guard let service = services.first(where: { $0.id == chosenService }) else { return [] }
        return availableDurations(for: service)
    }

    private func openSchedule(for serviceID: Int) {
        guard let service = services.first(where: { $0.id == serviceID }) else { return }
        chosenService = serviceID
        scheduleMinutes = availableDurations(for: service).first?.minutes ?? 30
        chosenSlot = nil
        route = .schedule
    }

    private func scheduleDurationCard(_ minutes: Int, price: Int, original: Int?) -> some View {
        let hours = (Double(minutes) / 60).formatted(.number.precision(.fractionLength(0...2)))
        let duration = chosenService == 1 ? "\(hours) hr" : "\(minutes) mins"
        return Button { scheduleMinutes = minutes; chosenSlot = nil } label: {
            VStack(spacing: 4) {
                Text(duration).font(.system(size: 14, weight: .bold))
                HStack(spacing: 3) {
                    Text("₹\(localPrice(chosenService, minutes: minutes, fallback: price))").font(.system(size: 12, weight: .semibold))
                    if let original {
                        Text("₹\(original)").font(.system(size: 9, weight: .medium)).strikethrough().foregroundStyle(.gray)
                    }
                }
            }
            .foregroundStyle(ProntoStyle.ink)
            .frame(width: 84, height: 53)
            .background(scheduleMinutes == minutes ? ProntoStyle.brandWash : .white, in: RoundedRectangle(cornerRadius: 13))
            .overlay(RoundedRectangle(cornerRadius: 13).stroke(scheduleMinutes == minutes ? ProntoStyle.brandBlue.opacity(0.65) : Color.black.opacity(0.08), lineWidth: scheduleMinutes == minutes ? 1.4 : 1))
        }.buttonStyle(.plain)
    }

    @ViewBuilder private var serviceDetailPage: some View {
        let service = services.first(where: { $0.id == chosenService }) ?? services[0]
        if service.id == 20 {
            verifiedServicePage
        } else {
            standardServiceDetailPage(service)
        }
    }

    private func perTaskServicePage(_ service: Service) -> some View {
        let detail = serviceDetail(for: service)
        return ZStack(alignment: .bottom) {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    perTaskHero(service)
                    VStack(alignment: .leading, spacing: 20) {
                        VStack(alignment: .leading, spacing: 5) {
                            Text(service.name)
                                .font(ProntoType.font(24, .bold))
                                .foregroundStyle(ProntoStyle.ink)
                            HStack(spacing: 5) {
                                Text("₹\(service.price)")
                                    .font(ProntoType.font(17, .bold))
                                    .foregroundStyle(ProntoStyle.ink)
                                if let old = service.oldPrice {
                                    Text("₹\(old)")
                                        .font(ProntoType.font(12, .medium))
                                        .strikethrough()
                                        .foregroundStyle(ProntoStyle.muted)
                                }
                            }
                        }
                        VStack(spacing: 0) {
                            Rectangle().fill(Color.black.opacity(0.08)).frame(height: 1)
                            HStack(spacing: 5) {
                                Image(systemName: "star.fill").foregroundStyle(Color(red: 1, green: 0.79, blue: 0.22))
                                Text((service.rating ?? "4.9").replacingOccurrences(of: ")", with: " ratings)"))
                                    .foregroundStyle(ProntoStyle.muted)
                            }
                            .font(ProntoType.font(13, .medium))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, 12)
                            Rectangle().fill(Color.black.opacity(0.08)).frame(height: 1)
                        }
                        perTaskChecklist("Includes", lines: detail.included, included: true)
                        perTaskChecklist("Does not include", lines: detail.excluded, included: false)
                        VStack(alignment: .leading, spacing: 16) {
                            Text("How it’s done?")
                                .font(ProntoType.font(19, .bold))
                                .foregroundStyle(ProntoStyle.ink)
                            ForEach(detail.steps, id: \.title) { step in
                                HStack(spacing: 14) {
                                    Image(step.artwork).resizable().scaledToFit()
                                        .frame(width: 64, height: 60)
                                        .accessibilityHidden(true)
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(step.title).font(ProntoType.font(15, .bold)).foregroundStyle(ProntoStyle.ink)
                                        Text(step.description).font(ProntoType.font(13)).foregroundStyle(ProntoStyle.muted)
                                    }
                                }
                            }
                        }
                        .padding(.top, 5)
                        capturedProntoFooter.padding(.horizontal, -17)
                    }
                    .padding(.horizontal, 17)
                    .padding(.top, 19)
                    .padding(.bottom, 95)
                }
            }
            .prontoUnblurredScrollTop()
            .ignoresSafeArea(edges: .top)
            .background(.white)
            .overlay(alignment: .top) {
                HStack {
                    Button { route = nil } label: {
                        Image(systemName: "arrow.left")
                            .font(ProntoType.font(19, .medium))
                            .foregroundStyle(ProntoStyle.ink)
                            .frame(width: 44, height: 44)
                            .background(.white.opacity(0.65), in: Circle())
                    }.accessibilityLabel("Back")
                    Spacer()
                    ShareLink(item: "\(service.name) on Sevam, starting at ₹\(service.price)") {
                        ProntoShareGlyph()
                            .frame(width: 20, height: 20)
                            .foregroundStyle(ProntoStyle.ink)
                            .frame(width: 44, height: 44)
                            .background(.white.opacity(0.65), in: Circle())
                    }.accessibilityLabel("Share")
                }
                .padding(.horizontal, 16)
                .padding(.top, 14)
            }
            HStack {
                if cartCount > 0 {
                    Text("\(cartCount) service\(cartCount == 1 ? "" : "s")")
                        .font(ProntoType.font(15, .bold))
                        .foregroundStyle(ProntoStyle.ink)
                }
                Spacer()
                Button {
                    if service.quantity > 0 {
                        goFromService(to: .cart)
                    } else {
                        adjust(service, 1)
                    }
                } label: {
                    Text(service.quantity > 0 ? "Go to cart" : "Add to cart")
                        .font(ProntoType.font(16, .bold))
                        .foregroundStyle(.white)
                        .frame(width: 154, height: 47)
                        .background(ProntoStyle.brandBlue, in: RoundedRectangle(cornerRadius: 10))
                }
            }
            .padding(.horizontal, 22)
            .padding(.top, 13)
            .padding(.bottom, 5)
            .background(Color(red: 0.97, green: 0.96, blue: 0.98))
        }
    }

    private func servicePhoto(for id: Int) -> String {
        [3, 4, 5, 6, 7, 8, 10, 11, 16].contains(id) ? "SevamLiveDetail\(id)" : "LiveDetail\(id)"
    }

    @ViewBuilder private func perTaskHero(_ service: Service) -> some View {
        if (3...12).contains(service.id) || [16, 19].contains(service.id) {
            Image(servicePhoto(for: service.id))
                .resizable()
                .aspectRatio(1206.0 / 1073.0, contentMode: .fit)
                .accessibilityHidden(true)
        } else if [13, 14, 15].contains(service.id), let artwork = originalArtworkName(service.id) {
            illustratedTaskHero(artwork)
        } else {
            fallbackTaskHero(service)
        }
    }

    private func illustratedTaskHero(_ artwork: String) -> some View {
        GeometryReader { proxy in
            let height = proxy.size.width * (1073.0 / 1206.0)
            ZStack {
                LinearGradient(
                    colors: [Color(red: 240.0 / 255, green: 245.0 / 255, blue: 248.0 / 255),
                             Color(red: 227.0 / 255, green: 237.0 / 255, blue: 236.0 / 255)],
                    startPoint: .top, endPoint: .bottom)
                Image(artwork)
                    .resizable().scaledToFit()
                    .frame(width: height, height: height)
                    .background(Color(red: 241.0 / 255, green: 245.0 / 255, blue: 246.0 / 255))
            }
            .frame(width: proxy.size.width, height: height)
            .clipped()
        }
        .aspectRatio(1206.0 / 1073.0, contentMode: .fit)
        .accessibilityHidden(true)
    }

    private func fallbackTaskHero(_ service: Service) -> some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let height = width * (1073.0 / 1206.0)
            ZStack {
                LinearGradient(colors: [Color(red: 0.94, green: 0.97, blue: 0.97), Color(red: 0.88, green: 0.93, blue: 0.92)], startPoint: .top, endPoint: .bottom)
                if service.id == 16 {
                    Image("LaundryDetailPhoto").resizable().scaledToFill()
                        .frame(width: width, height: height).clipped()
                } else {
                    serviceArtwork(service)
                        .frame(width: height, height: height)
                }
            }
            .frame(width: width, height: height)
            .clipped()
        }
        .aspectRatio(1206.0 / 1073.0, contentMode: .fit)
        .accessibilityHidden(true)
    }

    private func perTaskChecklist(_ title: String, lines: [String], included: Bool) -> some View {
        VStack(alignment: .leading, spacing: 13) {
            Text(title)
                .font(ProntoType.font(19, .bold))
                .foregroundStyle(ProntoStyle.ink)
            ForEach(lines, id: \.self) { line in
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: included ? "checkmark.circle.fill" : "xmark.circle.fill")
                        .font(ProntoType.font(17))
                        .foregroundStyle(included ? ProntoStyle.brandBlue : Color(red: 0.97, green: 0.25, blue: 0.37))
                    Text(line)
                        .font(ProntoType.font(15))
                        .foregroundStyle(ProntoStyle.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private struct ServiceDetail {
        let durations: [(minutes: Int, price: Int, originalPrice: Int?)]
        let steps: [(title: String, description: String, artwork: String)]
        let included: [String]
        let excluded: [String]
        var banner: String?
        var rating: (value: String, count: String)?
        var stepWidth: CGFloat = 70
        var faqs: [(question: String, answer: String)] = []
    }

    private func serviceDetail(for service: Service) -> ServiceDetail {
        switch service.id {
        case 0:
            return ServiceDetail(
                durations: [(90, 239, nil), (120, 319, nil)],
                steps: [
                    ("Plan the Work", "Your Pro agrees what to tackle first in the time booked.", "CapturedShaadiPlan"),
                    ("Prep and Clean", "Cleaning, kitchen prep and setup, in the order you need.", "CapturedShaadiPrep"),
                    ("Final Reset", "A last wipe and tidy so your home is ready.", "CapturedShaadiReset")
                ],
                included: ["Floors swept and mopped before the guests arrive", "Every corner dusted for the big day", "Windows and grills sparkling for the photos", "Ceiling fans cleaned for the gatherings", "Balcony and bathrooms guest-ready"],
                excluded: ["Kitchen, utensils or cooking for functions", "Sofa, carpet, mattress or curtain cleaning", "Decor setup, mandap or venue cleaning", "Cleaning supplies", "Commercial, banquet or construction sites"],
                banner: "SevamStandaloneShaadiBanner",
                stepWidth: 106
            )
        case 1:
            return ServiceDetail(
                durations: [(30, 59, 125), (60, 99, 250), (90, 149, 375), (120, 199, 500), (180, 299, 750)],
                steps: [
                    ("Plan", "Tell your Pro what matters most.", "CapturedHourlyPlan"),
                    ("Work", "They work through your list in the time you booked.", "CapturedHourlyWork"),
                    ("Check", "Final wipe and tidy before they leave.", "CapturedHourlyCheck")
                ],
                included: ["Sweeping, mopping and dusting", "Bathroom and kitchen cleaning", "Utensils and kitchen prep", "Laundry", "Balcony, window and fan cleaning"],
                excluded: ["Ironing", "Deep cleans: walls, wardrobes, cabinets, tubs", "Deep steam, car wash or plant care", "Chandeliers or fragile glass", "Commercial or construction sites"],
                rating: ("4.9", "239.2k"),
                stepWidth: 84,
                faqs: [
                    ("Do I need to provide cleaning supplies?", "Yes. Your Pro uses your supplies - please keep a broom, mop and detergent ready."),
                    ("What if I need more time?", "Add more time from the app before your booking ends."),
                    ("Is there a damage policy?", "Accidental damage is covered up to ₹6,000 per booking (not on coupon bookings). Report it within 24 hours."),
                    ("Are Pros background-verified?", "Yes, every Pro is trained and background-checked."),
                    ("How do I reach support?", "Open Help & Support from your profile to see the available support options.")
                ]
            )
        case 2:
            return ServiceDetail(
                durations: [(60, 350, 450), (120, 700, 900)],
                steps: [
                    ("Prep", "Dust and loose dirt are cleared first.", "CapturedBathroomPrep"),
                    ("Steam clean", "Grime and buildup lifted by high-temperature steam.", "CapturedBathroomSteam"),
                    ("Finish", "Corners and fittings are detailed, then wiped down.", "CapturedBathroomFinish")
                ],
                included: ["Steam clean of WC, basin and fittings", "Tiles, floor and surfaces", "Corners, edges and high-touch spots", "Cabinet and fixture exteriors", "About 60 minutes per bathroom"],
                excluded: ["Guaranteed removal of every stain", "Ceilings or high spots", "Marble crystallisation", "Pest control or repairs", "Commercial or construction sites"],
                banner: "SevamStandaloneBathroomBanner",
                rating: ("5", "22.3k"),
                faqs: [
                    ("What should I keep ready?", "Bathroom cleaner and a mop. Your Pro brings the steamer, bucket and wipes."),
                    ("How is this different from Bathroom Cleaning?", "It uses steam for a deeper clean of grime and hard-to-reach spots."),
                    ("Is there a damage policy?", "Accidental damage is covered up to ₹6,000 per booking (not on coupon bookings). Report it within 24 hours."),
                    ("Are Pros background-verified?", "Yes, every Pro is trained and background-checked."),
                    ("How do I reach support?", "Open Help & Support from your profile to see the available support options.")
                ]
            )
        case 3:
            return liveTaskDetail(3, rating: "69.1k", steps: [
                ("Toilet first", "The toilet bowl is cleaned first.", "LiveStep31"),
                ("Surfaces & basin", "Tiles, taps and washbasin are scrubbed and wiped.", "LiveStep32"),
                ("Finish", "The floor is cleaned and dried.", "LiveStep33")
            ], included: ["Toilet bowl, inside and rim", "Washbasin, taps and fittings", "Wall tiles and visible surfaces", "Floor swept and mopped", "Final wipe and deodorising"], excluded: ["Grout scrubbing or deep cleaning", "Heavy mould or hard-water stains", "Acid or strong descaling chemicals", "Drains or shower curtains", "Commercial or construction sites"])
        case 4:
            return liveTaskDetail(4, rating: "37.9k", steps: [], included: ["Furniture and shelves dry-dusted", "Corners and reachable surfaces", "Outside of bulbs and tube lights", "Switches and plug points", "Under the bed, if easy to move"], excluded: ["Ceiling fans", "Windows, sills, balcony or terrace", "Wet-wiping furniture or electricals", "Chandeliers or fragile glass", "Moving heavy furniture or appliances"])
        case 5:
            return liveTaskDetail(5, rating: "74.6k", steps: [
                ("Sweep", "Floors are swept and the dust is cleared.", "LiveStep51"),
                ("Reach under", "Light furniture is moved to clean beneath.", "LiveStep52"),
                ("Mop", "All swept floors are mopped.", "LiveStep53")
            ], included: ["Sweeping and mopping of selected rooms", "Hall and kitchen floors", "Dust and loose dirt cleared", "Light furniture moved to clean under"], excluded: ["Balcony or outdoor areas", "Stain removal or floor polishing", "Moving beds, sofas or cupboards", "Carpet or rug vacuuming", "Commercial or construction sites"])
        case 6:
            return liveTaskDetail(6, rating: "60k", steps: [
                ("Wash", "Utensils are washed thoroughly.", "LiveStep61"),
                ("Rack", "Washed utensils are dried and racked.", "LiveStep62"),
                ("Clean", "The sink and area are cleaned and dried.", "LiveStep63")
            ], included: ["Utensils washed with your supplies", "Dried and placed in the rack", "Sink and dishwashing area cleaned"], excluded: ["Slabs, tiles or other kitchen cleaning", "Taking out the garbage"])
        case 7:
            return liveTaskDetail(7, rating: "25.6k", steps: [
                ("Empty", "Food is taken out and set aside safely.", "LiveStep71"),
                ("Clean", "Shelves, trays, walls and seals are cleaned and dried.", "LiveStep72"),
                ("Refill", "Items go back in neatly.", "LiveStep73")
            ], included: ["One fridge, inside and out", "Shelves, trays and drawers cleaned", "Inner walls, door and rubber seal wiped", "Food set aside and put back neatly", "Expired items discarded, with your OK"], excluded: ["Moving the fridge or back coils", "Deep freezer or heavy ice", "Repairs, servicing or long-term stains", "Handling meat", "Commercial or construction sites"])
        case 8:
            return liveTaskDetail(8, rating: "32.4k", steps: [
                ("Cabinets", "Cabinet fronts are wiped, top to bottom.", "LiveStep81"),
                ("Tiles & slabs", "Wall tiles and slabs are wiped clean.", "LiveStep82"),
                ("Stove", "The stove, burners and knobs are cleaned.", "LiveStep83")
            ], included: ["Countertops and slabs wiped", "Cabinet fronts, top and bottom", "Stove, burners and knobs", "Visible wall tiles", "Sink exterior cleaned"], excluded: ["Washing or soaking dishes", "Sorting or storing utensils in cabinets", "Removing kitchen waste", "Cleaning inside chimneys, microwaves, fridges, ovens or air fryers"])
        case 9:
            return liveTaskDetail(9, rating: "25.4k", steps: [
                ("Knead", "Dough is kneaded with your ingredients.", "LiveStep91"),
                ("Chop", "Vegetables are washed, peeled and chopped your way.", "LiveStep92"),
                ("Clean up", "The prep area is cleaned after.", "LiveStep93")
            ], included: ["Vegetables washed, peeled and chopped", "Dough kneaded with your flour", "Prepped items set out in bowls", "Post-prep area cleaning"], excluded: ["Cooking, grinding or using appliances", "Cutting meat or frozen items", "Utensil washing or kitchen cleaning", "Decorative or restaurant-style cuts", "Commercial or construction sites"])
        case 10:
            return liveTaskDetail(10, rating: "31.2k", steps: [
                ("Surfaces", "Lights, furniture and areas around pots are dusted.", "LiveStep101"),
                ("Parapet & railings", "The parapet and railings are wiped.", "LiveStep102"),
                ("Floor", "The floor is swept and mopped.", "LiveStep103")
            ], included: ["Floor swept and mopped", "Railings and grills wiped", "Parapet wall cleaned", "Light furniture dusted"], excluded: ["Walls or ceiling", "Watering or plant care", "Terrace or building exteriors", "Moving heavy furniture or pots", "Commercial or construction sites"])
        case 11:
            return liveTaskDetail(11, rating: "29.6k", steps: [
                ("Dust", "The fan is dusted.", "LiveStep111"),
                ("Wipe", "Blades are wiped with a damp cloth.", "LiveStep112"),
                ("Clear up", "Fallen dust is cleaned from the floor.", "LiveStep113")
            ], included: ["Blades and body dusted (outside)", "Blades wiped with a damp cloth", "Fallen dust cleaned up"], excluded: ["Ladder - please keep one ready", "Opening or repairing the fan", "Exhaust, pedestal or table fans", "Unsafe heights or moving heavy furniture", "Commercial or construction sites"])
        case 12:
            return taskDetail(service, steps: [
                ("Prep", "Your Pro sorts the clean daily-wear clothes.", "LiveStepGenericPrep"),
                ("Iron", "Daily-wear garments are ironed.", "LiveStepGenericWork"),
                ("Finish", "Ironed clothes are folded neatly.", "LiveStepGenericFinish")
            ], included: ["Ironing everyday shirts, T-shirts, trousers and similar garments", "Folding ironed clothes neatly"], excluded: ["Steam ironing", "Blazers, coats and sarees", "Party wear or delicate designer clothes", "Bedsheets or curtains", "Washing or hand-washing clothes", "Drying clothes indoors or in the sun", "Putting clothes into wardrobes or cupboards", "Pressing dirty clothes"])
        case 13:
            return taskDetail(service, steps: [
                ("Prep", "Cabinet contents are emptied and set aside.", "LiveStepGenericPrep"),
                ("Clean", "Cabinet interiors and exteriors are wiped.", "LiveStepGenericWork"),
                ("Finish", "Shelves are air-dried before contents are rearranged.", "LiveStepGenericFinish")
            ], included: ["Cleaning cabinet exteriors", "Cleaning cabinet interiors", "Dry and wet wiping", "Emptying and rearranging cabinet contents", "Air-drying the shelves"], excluded: ["Deep oil or grease removal", "Washing utensils or food", "Repairing or repainting cabinets", "Cement and rust stains"])
        case 14:
            return taskDetail(service, steps: [
                ("Prep", "Your Pro empties and sets aside wardrobe contents.", "LiveStepGenericPrep"),
                ("Clean", "Wardrobe interiors, exteriors, handles and edges are cleaned.", "LiveStepGenericWork"),
                ("Finish", "The wardrobe is air-dried and items are rearranged.", "LiveStepGenericFinish")
            ], included: ["Dry dusting", "Cleaning wardrobe interiors", "Emptying and rearranging contents", "Cleaning handles and edges", "Air-drying"], excluded: ["Cleaning clothing or personal belongings", "Ironing", "Polishing wardrobe surfaces", "Moving heavy furniture or appliances"])
        case 15:
            return taskDetail(service, steps: [
                ("Prep", "Your Pro checks the windows and mesh reachable from inside.", "LiveStepGenericPrep"),
                ("Clean", "Mesh, sills and interior tracks are surface-cleaned.", "LiveStepGenericWork"),
                ("Finish", "Accessible channels receive a final wipe.", "LiveStepGenericFinish")
            ], included: ["Removing surface dust from window mesh or screens", "Wiping sills reachable from inside", "Light cleaning of interior tracks or sliding channels"], excluded: ["Cleaning exterior window glass", "Cleaning walls, furniture, balconies or other surfaces", "Accessing windows from outside or the balcony", "Removing old stains, paint or hard deposits", "Deep scrubbing of tracks or grooves"])
        case 16:
            return liveTaskDetail(16, rating: "24k", steps: [
                ("Prep", "Your Pro checks the clothing and preferred detergent.", "LiveStepGenericPrep"),
                ("Wash", "The washing machine is loaded and the appropriate mode selected.", "LiveStepGenericWork"),
                ("Finish", "Detergent is added to the correct compartment and the wash is started.", "LiveStepGenericFinish")
            ], included: ["Washing clothes using the customer’s washing machine", "Adding detergent in the correct compartment", "Selecting appropriate wash mode based on fabric type", "Hanging washed clothes for drying"], excluded: ["Hand-washing of delicate garments", "Ironing or folding clothes", "Arranging clothes inside wardrobes"])
        case 17:
            return taskDetail(service, steps: [
                ("Prep", "Your Pro plans the express clean across the booked time.", "LiveStepGenericPrep"),
                ("Clean", "Living and dining areas, kitchen surfaces and the bathroom are cleaned.", "LiveStepGenericWork"),
                ("Finish", "Floors are swept and mopped, trash removed and utensils washed.", "LiveStepGenericFinish")
            ], included: ["Living room and dining clean", "Kitchen surface cleaning", "Bathroom clean", "Full-house floor sweeping and mopping", "Trash removal", "Utensils"], excluded: ["Upholstery or appliance interiors, chimneys or balcony exteriors", "Heavy grease or stains, construction debris or bulk waste", "Tasks outside the package scope or beyond booked time"])
        case 18:
            return taskDetail(service, steps: [
                ("Prep", "Your Pro checks the booked reset tasks after the gathering.", "LiveStepGenericPrep"),
                ("Clean", "Spills, the kitchen, bathroom and living room are tidied.", "LiveStepGenericWork"),
                ("Finish", "Trash and bottles are removed, floors are swept and mopped, and utensils are washed.", "LiveStepGenericFinish")
            ], included: ["Floor and spill cleanup", "Trash and bottle disposal", "Kitchen reset: counter, sink and stove top", "Bathroom clean", "Living room tidy", "Full-house floor sweeping and mopping", "Utensils"], excluded: ["Vomit cleaning, upholstery or appliance interiors, chimneys or balcony exteriors", "Heavy grease or stains, construction debris or bulk waste", "Tasks outside the package scope or beyond booked time"])
        case 19:
            return taskDetail(service, steps: [
                ("Prep", "Your Pro sorts the clothes, books and household items.", "LiveStepGenericPrep"),
                ("Pack or unpack", "Items are folded, organised and placed in boxes, bags or cupboards.", "LiveStepGenericWork"),
                ("Finish", "Boxes are labelled and the cleared surface is lightly wiped.", "LiveStepGenericFinish")
            ], included: ["Packing or unpacking clothes, shoes, books, toys and linens", "Packing or unpacking kitchen items and dry groceries", "Folding and organising items before packing", "Putting items into boxes, suitcases or cupboards", "Labelling boxes by room or item", "Light dusting or wiping surfaces before placing items", "Basic organisation using existing storage"], excluded: ["Heavy lifting or moving furniture", "Carrying boxes on stairs", "Handling jewellery, cash, documents or valuables", "Packing fragile antiques or artwork", "Dismantling or assembling furniture", "Providing tools, packing materials, boxes or tape", "Decluttering advice or space planning", "Electrical, plumbing or carpentry work", "Transporting items outside the home"])
        case 21:
            return ServiceDetail(
                durations: [(30, 125, nil), (60, 250, nil)],
                steps: [
                    ("Prep", "Park in an open spot with water nearby and remove valuables.", "CapturedCarPrep"),
                    ("Clean", "The outside is washed and the inside wiped down.", "CapturedCarClean"),
                    ("Final check", "A last wipe to make sure it looks good.", "CapturedCarCheck")
                ],
                included: ["One car per booking", "Outside washed with water and cloth", "Doors, mirrors and handles", "Dashboard, steering and console", "Door panels and cup holders"],
                excluded: ["Polishing, waxing or detailing", "Seat shampoo or vacuuming", "Engine bay or deep stains", "Scratch, dent or paint work", "Commercial vehicles"],
                banner: "SevamCapturedCarBanner",
                rating: ("4.9", "22.7k"),
                stepWidth: 104
            )
        case 22:
            return ServiceDetail(
                durations: [(30, 125, nil), (60, 250, nil)],
                steps: [
                    ("Walk-through", "Show your Pro which plants need what.", "CapturedPlantWalkthrough"),
                    ("Care", "Plants are watered, dry leaves removed and soil loosened.", "CapturedPlantCare"),
                    ("Tidy", "Pots and the plant area are cleaned.", "CapturedPlantTidy")
                ],
                included: ["Watering per your instructions", "Dry leaves and weeds removed", "Pots, trays and leaves cleaned", "Soil loosened with hand tools", "Plants rearranged as you like"],
                excluded: ["Landscaping, terrace or society gardens", "Repotting or new soil", "Pruning large trees or shrubs", "Diagnosing or treating disease", "Commercial or construction sites"],
                banner: "SevamCapturedPlantBanner",
                rating: ("4.9", "22.4k"),
                stepWidth: 95
            )
        default:
            let original = service.oldPrice ?? service.price * 2
            return ServiceDetail(
                durations: [(30, service.price, original), (60, service.price * 2, original * 2)],
                steps: [
                    ("Plan", "Tell your Pro what matters most.", "ServicePlan"),
                    ("Work", "They work through your list in the time you booked.", "ServiceWork"),
                    ("Check", "Final wipe and tidy before they leave.", "ServiceCheck")
                ],
                included: ["Professional service at your home", "Floors and reachable surfaces cleaned", "Furniture and surfaces wiped", "Service tools handled by your professional", "Final quality check"],
                excluded: ["Specialist repairs or replacement parts", "Cleaning products and consumables", "Areas outside the selected service"]
            )
        }
    }

    private func liveTaskDetail(_ id: Int, rating: String, steps: [(String, String, String)], included: [String], excluded: [String]) -> ServiceDetail {
        let durations: [(Int, Int, Int?)] = id == 7
            ? [(60, 99, 250), (90, 149, 375), (120, 198, 500), (150, 248, 625), (180, 297, 750)]
            : id == 16
                ? [(30, 59, 125), (60, 99, 250), (90, 149, 375), (120, 198, 500), (150, 248, 625), (180, 297, 750)]
                : [(30, 59, 125), (60, 99, 250), (90, 149, 375)]
        return ServiceDetail(durations: durations, steps: steps, included: included, excluded: excluded,
                             banner: servicePhoto(for: id), rating: ("4.9", rating), stepWidth: 94)
    }

    private func taskDetail(_ service: Service, steps: [(String, String, String)], included: [String], excluded: [String]) -> ServiceDetail {
        let durations: [(Int, Int, Int?)] = [13, 14].contains(service.id)
            ? [(180, 297, 750)]
            : [(30, 59, 125), (60, 99, 250), (90, 149, 375), (120, 198, 500), (150, 248, 625), (180, 297, 750)]
        let ratingParts = (service.rating ?? "4.9 (22.7k)").split(separator: " ")
        let rating = (String(ratingParts.first ?? "4.9"), String(ratingParts.last ?? "(22.7k)").trimmingCharacters(in: CharacterSet(charactersIn: "()")))
        return ServiceDetail(
            durations: durations,
            steps: steps,
            included: included,
            excluded: excluded,
            rating: rating,
            stepWidth: 94
        )
    }

    private func availableDurations(for service: Service) -> [(minutes: Int, price: Int, originalPrice: Int?)] {
        if gatewayEnabled {
            return localCatalog[service.id]?.durations.map {
                ($0.minutes, $0.price, nil)
            } ?? []
        }
        return serviceDetail(for: service).durations
    }

    private func standardServiceDetailPage(_ service: Service) -> some View {
        let isHourly = service.id == 1
        let isLiveTask = (3...19).contains(service.id)
        let usesCompactScope = isLiveTask || [21, 22].contains(service.id)
        let usesCompactRating = isLiveTask || [0, 1, 2, 21, 22].contains(service.id)
        let isCarOrPlant = [21, 22].contains(service.id)
        let detail = serviceDetail(for: service)
        return ZStack(alignment: .bottom) {
            ScrollViewReader { scrollProxy in
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    Group {
                    if isHourly {
                        hourlyBanner
                    } else if let banner = detail.banner {
                        Image(banner).resizable()
                            .aspectRatio(1206.0 / 1073.0, contentMode: .fit)
                            .accessibilityHidden(true)
                    } else if (3...19).contains(service.id) {
                        perTaskHero(service)
                    } else {
                        ZStack(alignment: .top) {
                            LinearGradient(colors: [Color(red: 0.03, green: 0.36, blue: 0.85), Color(red: 0.00, green: 0.20, blue: 0.59)], startPoint: .topLeading, endPoint: .bottomTrailing)
                            GridLines().stroke(.white.opacity(0.07), lineWidth: 1)
                        HStack(spacing: 9) {
                            VStack(alignment: .leading, spacing: 11) {
                                Text("ⓘ  \(service.name.uppercased())").font(ProntoType.font(9, .bold)).tracking(0.4).lineLimit(1).minimumScaleFactor(0.65).foregroundStyle(.white).padding(.horizontal, 8).padding(.vertical, 6).overlay(Capsule().stroke(.white.opacity(0.65)))
                                Text(serviceHeroCopy(for: service)).font(ProntoType.font(19, .bold)).lineSpacing(-1).foregroundStyle(.white).fixedSize(horizontal: false, vertical: true)
                                Button { openSchedule(for: service.id) } label: { Text("BOOK NOW").font(ProntoType.font(11, .bold)).foregroundStyle(ProntoStyle.brandNavy).padding(.horizontal, 15).padding(.vertical, 9).background(.white, in: RoundedRectangle(cornerRadius: 6)) }
                            }.frame(width: 165, alignment: .leading)
                            Spacer(minLength: 0)
                            serviceArtwork(service).frame(width: 120, height: 132).clipShape(RoundedRectangle(cornerRadius: 16))
                        }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center).padding(.horizontal, 22).padding(.top, 100).padding(.bottom, 8)
                        }.frame(height: 342).clipped()
                    }
                    }
                    .background {
                        GeometryReader { geometry in
                            Color.clear.preference(key: ServicePhotoBehindNavigationKey.self,
                                                   value: geometry.frame(in: .named("serviceDetailScroll")).minY)
                        }
                    }

                    VStack(alignment: .leading, spacing: isHourly ? 21 : 22) {
                        VStack(alignment: .leading, spacing: 7) {
                            Text(service.name)
                                .font(ProntoType.font(22, .bold))
                                .foregroundStyle(ProntoStyle.serviceInk)
                                .offset(y: [0, 2].contains(service.id) ? -1.3 : 0)
                            if let rating = detail.rating {
                                HStack(spacing: usesCompactRating ? 5.3 : 6) {
                                    HStack(spacing: usesCompactRating ? 3.5 : 4) {
                                        ForEach(0..<5) { star in
                                            if star == 4 && rating.value != "5" {
                                                Image(systemName: "star")
                                                    .overlay { Image(systemName: "star.leadinghalf.filled") }
                                            } else {
                                                Image(systemName: "star.fill")
                                            }
                                        }
                                    }.font(ProntoType.font(usesCompactRating ? 9.75 : 11)).foregroundStyle(Color(red: 1, green: 214.0 / 255, blue: 87.0 / 255))
                                        .accessibilityHidden(true)
                                    if isHourly {
                                        (Text("\(rating.value) ").bold().foregroundStyle(ProntoStyle.serviceInk)
                                         + Text("(\(rating.count) ratings)").foregroundStyle(ProntoStyle.serviceBody))
                                            .font(ProntoType.font(13, .medium))
                                    } else {
                                        (Text("\(rating.value) ").bold().foregroundStyle(ProntoStyle.serviceInk)
                                         + Text("(\(rating.count) ratings)").foregroundStyle(ProntoStyle.serviceBody))
                                            .font(ProntoType.font(usesCompactRating ? 11.7 : 13, usesCompactRating ? .regular : .medium))
                                    }
                                }.offset(y: service.id == 2 ? -1.3 : 0)
                            }
                        }.padding(.bottom, service.id == 0 ? 5 : 8)
                        VStack(alignment: .leading, spacing: service.id == 0 ? 12.3 : 11) {
                            Text("Select service duration").font(ProntoType.font(12.7, .medium)).foregroundStyle(ProntoStyle.serviceLabel)
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(alignment: .top, spacing: 14) {
                                    ForEach(availableDurations(for: service), id: \.minutes) { option in
                                        durationCard(option.minutes, localPrice(service.id, minutes: option.minutes, fallback: option.price), option.originalPrice)
                                    }
                                }
                            }
                            .contentMargins(.horizontal, 17, for: .scrollContent)
                            .padding(.horizontal, -17)
                        }.padding(.top, service.id == 0 ? 1.3 : 0).padding(.bottom, isHourly && service.quantity > 0 ? 12 : isHourly ? 24 : service.id == 0 ? 22 : service.id == 2 ? 21.5 : service.id == 4 ? 4 : 21)
                        if isHourly && service.quantity > 0 {
                            VStack(alignment: .leading, spacing: 22) {
                                Text("Frequently added together").font(ProntoType.font(18, .bold)).foregroundStyle(ProntoStyle.serviceInk)
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(alignment: .top, spacing: 20) {
                                        ForEach([
                                            (9, "Kitchen preparation help (no cooking)"),
                                            (4, "Dusting service for furniture, corners, and fixtures"),
                                            (5, "Sweeping and mopping service for rooms, hall, and kitchen")
                                        ], id: \.0) { id, title in
                                            if let extra = services.first(where: { $0.id == id }) {
                                                recommendationCard(extra, title: title)
                                            }
                                        }
                                    }
                                }
                                .contentMargins(.horizontal, 20, for: .scrollContent)
                                .padding(.horizontal, -17)
                            }
                        }
                        if !detail.steps.isEmpty {
                        VStack(alignment: .leading, spacing: service.id == 0 ? 19.3 : 21) {
                            Text("How is the service done?").font(ProntoType.font(16.7, .bold)).foregroundStyle(ProntoStyle.serviceHeading)
                            ForEach(detail.steps, id: \.title) { step in
                                HStack(spacing: 12) {
                                    Image(step.artwork).resizable().scaledToFit()
                                        .frame(width: detail.stepWidth, height: isLiveTask ? 70 : 68)
                                        .frame(width: 106)
                                        .scaleEffect(isHourly ? 1.1 : service.id == 2 ? 1.1 : isLiveTask ? 1.08 : 1)
                                        .accessibilityHidden(true)
                                    VStack(alignment: .leading, spacing: 5) {
                                        Text(step.title).font(ProntoType.font(14, .semibold)).foregroundStyle(ProntoStyle.serviceHeading)
                                        Text(isHourly && step.title == "Work" && UIScreen.main.bounds.width >= 400
                                             ? "They work through your list in the time you\nbooked."
                                             : step.description)
                                            .font(ProntoType.font(12))
                                            .foregroundStyle(ProntoStyle.serviceBody)
                                            .fixedSize(horizontal: false, vertical: true)
                                            .accessibilityLabel(step.description)
                                    }
                                    .offset(y: isHourly && step.title == "Plan" ? -3 : 0)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                .padding(.bottom, service.id == 0 ? 9 : 4)
                            }
                        }
                        }
                        VStack(alignment: .leading, spacing: 13) {
                            Text("Included in service").font(ProntoType.font(usesCompactScope ? 16.7 : 18, .bold)).foregroundStyle(ProntoStyle.serviceInk)
                            ForEach(detail.included, id: \.self) { line in HStack(alignment: .top, spacing: isCarOrPlant ? 11 : usesCompactScope ? 10 : 12) { scopeMark("checkmark", compact: usesCompactScope, color: ProntoStyle.brandBlue); Text(line).font(ProntoType.font(isCarOrPlant ? 13 : usesCompactScope ? 12.3 : 14)).foregroundStyle(ProntoStyle.serviceBody) } }
                        }.padding(.top, 8)
                        VStack(alignment: .leading, spacing: 13) {
                            Text("Excluded").font(ProntoType.font(usesCompactScope ? 16.7 : 18, .bold)).foregroundStyle(ProntoStyle.serviceInk)
                            ForEach(detail.excluded, id: \.self) { line in HStack(alignment: .top, spacing: isCarOrPlant ? 11 : usesCompactScope ? 10 : 12) { scopeMark("xmark", compact: usesCompactScope, color: .red); Text(line).font(ProntoType.font(isCarOrPlant ? 13 : usesCompactScope ? 12.3 : 14)).foregroundStyle(ProntoStyle.serviceBody) } }
                        }.padding(.top, 8)
                        if !detail.faqs.isEmpty {
                            VStack(alignment: .leading, spacing: 13) {
                                Text("Frequently asked questions").font(ProntoType.font(16.7, .bold)).foregroundStyle(ProntoStyle.serviceInk).padding(.bottom, 6)
                                ForEach(detail.faqs.indices, id: \.self) { index in
                                    serviceFAQRow(detail.faqs[index], serviceID: service.id)
                                }
                            }
                            .padding(.top, 28)
                            .id("pronto-service-faq")
                        }
                        capturedProntoFooter
                            .padding(.top, service.id == 2 ? 10 : 0)
                            .padding(.horizontal, -17)
                            .id("pronto-service-footer")
                    }.padding(.horizontal, 17).padding(.top, isHourly ? 26 : 27).padding(.bottom, 116)
                }
            }
            .prontoUnblurredScrollTop()
            .ignoresSafeArea(edges: .top)
            .modifier(ServiceNavigationScrollModifier(overPhoto: $serviceNavigationOverPhoto, heroScrollOffset: $serviceHeroScrollOffset))
            .background(.white)
            .overlay(alignment: .top) {
                if #available(iOS 18.0, *), (3...11).contains(service.id) {
                    GeometryReader { geometry in
                        let width = geometry.size.width
                        let heroHeight = width * 1073 / 1206
                        let visibleHeight = min(120, max(0, heroHeight - serviceHeroScrollOffset))
                        Image(servicePhoto(for: service.id))
                            .resizable()
                            .frame(width: width, height: heroHeight)
                            .offset(y: -serviceHeroScrollOffset)
                            .frame(width: width, height: visibleHeight, alignment: .top)
                            .clipped()
                    }
                    .frame(height: 120)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                }
            }
            .overlay(alignment: .top) {
                    HStack {
                        Button { route = nil } label: {
                            Image(systemName: "arrow.left")
                                .font(ProntoType.font(19, .medium))
                                .foregroundStyle(Color(red: 0.09, green: 0.13, blue: 0.23))
                                .frame(width: 48, height: 48)
                                .background(.white.opacity(serviceNavigationOverPhoto ? 0.5 : 0), in: Circle())
                                .contentShape(Circle())
                        }.accessibilityLabel("Back")
                        Spacer()
                        ShareLink(item: "\(service.name) on Sevam, starting at ₹\(service.price)") {
                            ProntoShareGlyph()
                                .frame(width: 20, height: 20)
                                .foregroundStyle(Color(red: 0.09, green: 0.13, blue: 0.23))
                                .frame(width: 48, height: 48)
                                .background(.white.opacity(serviceNavigationOverPhoto ? 0.5 : 0), in: Circle())
                                .contentShape(Circle())
                        }.accessibilityLabel("Share")
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 14 + (ProntoHostingController.active?.view.safeAreaInsets.top ?? 0))
            }
            .onAppear {
                #if DEBUG
                if ProcessInfo.processInfo.arguments.contains("--preview-service-bottom") {
                    let previewDamageFAQ = service.id == 2 && ProcessInfo.processInfo.arguments.contains("--preview-service-damage-faq")
                    if previewDamageFAQ {
                        expandedServiceFAQs[service.id] = "Is there a damage policy?"
                    }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                        if previewDamageFAQ {
                            scrollProxy.scrollTo("pronto-service-faq", anchor: UnitPoint(x: 0, y: 0.43))
                        } else {
                            scrollProxy.scrollTo("pronto-service-footer", anchor: .bottom)
                        }
                    }
                }
                #endif
            }
            }
            .ignoresSafeArea(edges: .top)

            if cartCount > 0 {
                HStack(spacing: 12) {
                    serviceIcon(cartService ?? services[0], size: 19)
                    Text("\(cartCount) service\(cartCount == 1 ? "" : "s")").font(ProntoType.font(15, .bold)).foregroundStyle(ProntoStyle.serviceInk)
                    Image(systemName: "chevron.up").font(ProntoType.font(13, .semibold)).foregroundStyle(ProntoStyle.brandBlue)
                    Spacer()
                    Button("Go to cart") { goFromService(to: .cart) }
                        .font(ProntoType.font(16, .bold)).foregroundStyle(.white)
                        .frame(width: 154, height: 47).background(ProntoStyle.brandBlue, in: RoundedRectangle(cornerRadius: 10))
                }
                .padding(.horizontal, 22)
                .padding(.top, 13).padding(.bottom, 5)
                .background(Color(red: 0.97, green: 0.96, blue: 0.98))
            }
        }
    }

    private func serviceHeroCopy(for service: Service) -> String {
        switch service.id {
        case 3: "A fresh bathroom,\nfrom top to floor."
        case 4: "Dust off.\nFeel fresh."
        case 5: "Floors clean,\nroom by room."
        case 6: "Clean dishes,\nready to use."
        case 7: "A clean fridge,\nshelf by shelf."
        case 8: "A fresh kitchen,\nsurface by surface."
        case 9: "Ingredients ready\nfor your cooking."
        case 10: "A cleaner balcony,\nfrom floor to rail."
        case 11: "A clean fan,\nhandled safely."
        case 12: "Neatly pressed\nand folded clothes."
        case 13: "Fresh cabinets,\ninside and out."
        case 14: "A clean wardrobe,\nready for the day."
        case 15: "Clean tracks, mesh,\nand window sills."
        case 16: "Laundry started\nwith your detergent."
        case 17: "Get your home\nready for guests."
        case 18: "Reset your home\nafter the gathering."
        case 19: "Packing and unpacking,\nmade easier."
        default: service.name
        }
    }

    private func recommendationCard(_ service: Service, title: String) -> some View {
        let border = RoundedRectangle(cornerRadius: 10)
        return VStack(alignment: .leading, spacing: 8) {
            serviceThumbnail(service)
                .frame(width: 114, height: 114)
                .clipShape(RoundedRectangle(cornerRadius: 14))
                .accessibilityHidden(true)
                .overlay(alignment: .bottomTrailing) {
                    Group {
                        if service.quantity == 0 {
                            Button { adjust(service, 1) } label: {
                                Image(systemName: "plus").font(.system(size: 20, weight: .semibold))
                                    .frame(width: 52, height: 38)
                            }.accessibilityLabel("Add \(title)")
                        } else {
                            HStack(spacing: 6) {
                                Button { adjust(service, -1) } label: { Image(systemName: "minus").frame(width: 17, height: 38) }
                                    .accessibilityLabel("Decrease \(title)")
                                Text(service.quantity.formatted()).font(.system(size: 13, weight: .bold))
                                Button { adjust(service, 1) } label: { Image(systemName: "plus").frame(width: 17, height: 38) }
                                    .accessibilityLabel("Increase \(title)")
                            }.padding(.horizontal, 5)
                        }
                    }
                    .buttonStyle(.plain).foregroundStyle(ProntoStyle.brandBlue)
                    .background(ProntoStyle.brandWash, in: border)
                    .overlay(border.strokeBorder(ProntoStyle.brandBlue.opacity(0.70)))
                    .offset(x: 4, y: 3)
                }
            Text(title).font(.system(size: 14, weight: .bold)).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 5) {
                Text("₹\(service.price)").font(.system(size: 13, weight: .bold))
                if let original = service.oldPrice {
                    Text("₹\(original)").font(.system(size: 11, weight: .medium)).strikethrough().foregroundStyle(ProntoStyle.muted)
                }
            }
        }.frame(width: 114, alignment: .leading).foregroundStyle(ProntoStyle.ink)
    }

    private var verifiedFAQs: [(question: String, answer: String)] {
        [
            ("What is Sevam Verified?", "Sevam Verified is an optional upgrade that gives you our most experienced, top-rated Professionals. You also get a private, view-only recording of the service in the app, priority support, and a money-back guarantee if something goes wrong."),
            ("Who can see my recording?", "Only you, in the Sevam app. If you raise a concern or dispute, an authorised member of our Support team may view it, but only after taking your consent. Your Professional can’t view it at all."),
            ("Why do I need to give consent?", "The law requires your consent to record inside your home. So we ask for your consent each time you book Sevam Verified, and you confirm it twice: once before payment, and again when you share the start OTP with your Professional."),
            ("What if I have a dispute after the service?", "Open the booking to find the support options for your recording. With your consent, an authorised member of our Support team will review the recording. We’ll keep you updated until your case is resolved."),
            ("Can I book Sevam Verified as a recurring booking?", "No. Sevam Verified is available as an Instant or Scheduled booking only.")
        ]
    }

    private func hourlyDurationOptions(for serviceID: Int) -> [(minutes: Int, price: Int, originalPrice: Int?)] {
        if let catalog = localCatalog[serviceID] {
            return catalog.durations.map { ($0.minutes, $0.price, $0.originalPrice) }
        }
        guard let hourly = services.first(where: { $0.id == 1 }) else { return [] }
        return serviceDetail(for: hourly).durations
    }

    private var verifiedServicePage: some View {
        let benefits = [
            ("SevamCapturedVerifiedRecording", "Anonymized recording"),
            ("SevamCapturedVerifiedTraining", "Top professionals, exclusively trained"),
            ("SevamCapturedVerifiedSupport", "Priority customer support"),
            ("SevamCapturedVerifiedExpiry", "Auto-deleted after 48 hours of successful upload")
        ]
        let steps = [
            ("SevamCapturedVerifiedCart", "Add Sevam Verified to your booking"),
            ("SevamCapturedVerifiedAssigned", "Top-rated Sevam Professional is assigned for the booking."),
            ("CapturedVerifiedPrivate", "Recording’s anonymized & faces blurred, audio removed."),
            ("CapturedVerifiedVideo", "Recording shared with 48-hr auto-expiry post successful upload. Priority customer support when needed.")
        ]

        return ScrollViewReader { scrollProxy in
        ScrollView(showsIndicators: false) {
            VStack(spacing: 0) {
                Color(white: 54.0 / 255.0).frame(height: 62)
                verifiedHeroImage
                    .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: 24, bottomTrailingRadius: 24))
                    .accessibilityHidden(true)
                VStack(spacing: 2) {
                    Text("SEVAM").font(ProntoType.font(8, .bold)).tracking(1.1)
                    Image(systemName: "checkmark.seal.fill").font(.system(size: 27, weight: .semibold))
                    Text("VERIFIED").font(ProntoType.font(7, .bold)).tracking(0.7)
                }
                .foregroundStyle(ProntoStyle.brandNavy)
                .frame(width: 70, height: 70)
                .background(ProntoStyle.brandWash, in: Circle())
                .overlay(Circle().strokeBorder(.white, lineWidth: 3))
                .padding(.top, -35)
                .accessibilityHidden(true)

                Text("Experience the best of Sevam\nwith Sevam Verified")
                    .font(ProntoType.font(21.6, .bold)).multilineTextAlignment(.center)
                    .foregroundStyle(ProntoStyle.serviceHeading).lineSpacing(3.5)
                    .padding(.horizontal, 16).padding(.top, 15).padding(.bottom, 14.5)
                VStack(spacing: 19) {
                    Text("Select duration of service")
                        .font(ProntoType.font(15, .bold))
                        .offset(y: 3.5)
                        .id("verified-carousel-reference")
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 14) {
                            ForEach(hourlyDurationOptions(for: 20), id: \.minutes) { option in
                                let minutes = option.minutes
                                Button {
                                    verifiedMinutes = verifiedMinutes == minutes ? nil : minutes
                                } label: {
                                    VStack(spacing: 6) {
                                        Text("\(minutes) mins").font(ProntoType.font(15, .medium)).foregroundStyle(ProntoStyle.brandBlue)
                                        HStack(spacing: 5) {
                                            Text("₹\(localPrice(20, minutes: minutes, fallback: option.price))").font(ProntoType.font(11.5, .medium))
                                            if let original = option.originalPrice {
                                                Text("₹\(original)").font(ProntoType.font(10.5)).strikethrough().foregroundStyle(.gray)
                                            }
                                        }
                                    }
                                    .frame(width: 128, height: 72)
                                    .background(verifiedMinutes == minutes ? ProntoStyle.brandWash : .white, in: RoundedRectangle(cornerRadius: 17))
                                    .overlay(RoundedRectangle(cornerRadius: 17).strokeBorder(verifiedMinutes == minutes ? ProntoStyle.brandBlue : .black.opacity(0.13)))
                                }.buttonStyle(.plain)
                                    .accessibilityAddTraits(verifiedMinutes == minutes ? .isSelected : [])
                            }
                        }.padding(.horizontal, 18)
                    }
                    Button {
                        guard verifiedMinutes != nil else {
                            localNotice = LocalNotice(title: "Select duration of service", message: "Choose a duration to continue.")
                            return
                        }
                        verifiedConsentFromCart = false
                        verifiedConsentAccepted = false
                        showVerifiedConsent = true
                    } label: {
                        Text("Book Sevam Verified").font(ProntoType.font(16.5, .bold)).foregroundStyle(.white)
                            .frame(maxWidth: .infinity).frame(height: 47)
                            .background { VerifiedBookingButtonBackground() }
                    }.buttonStyle(.plain).padding(.horizontal, 18)
                }
                .padding(.bottom, 26)
                .overlay(UnevenRoundedRectangle(bottomLeadingRadius: 25, bottomTrailingRadius: 25).strokeBorder(.black.opacity(0.06)))

                VStack(alignment: .leading, spacing: 20) {
                    Text("Delegate your home, stress free").font(ProntoType.font(16.7, .bold))
                        .id("verified-feature-carousel-reference")
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(alignment: .top, spacing: 13) {
                            verifiedFeatureCard(
                                image: "SevamCapturedVerifiedPro",
                                title: "Top-rated Professionals",
                                description: "Every Verified Professional is extensively and exclusively trained to deliver high-quality service."
                            )
                            verifiedFeatureCard(
                                image: "SevamVerifiedRecordingFeature",
                                title: "Only work activity is recorded",
                                description: "The camera captures the professional’s hands and work area during the service."
                            )
                        }
                        .padding(.horizontal, 17)
                    }
                    .contentMargins(.zero, for: .scrollContent)
                    .padding(.horizontal, -17)
                    Text("Be 100% assured of the service").font(ProntoType.font(16.7, .bold)).padding(.top, 22)
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 16), GridItem(.flexible())], spacing: 16) {
                        ForEach(benefits, id: \.0) { asset, title in
                            VStack(alignment: .leading, spacing: 7) {
                                Image(asset).resizable().aspectRatio(265.0 / 114, contentMode: .fit).accessibilityHidden(true)
                                Text(title).font(ProntoType.font(14, .semibold)).lineLimit(2)
                                    .frame(maxWidth: .infinity, minHeight: 39, alignment: .topLeading)
                                    .padding(.horizontal, 12).padding(.bottom, 9)
                            }.clipShape(RoundedRectangle(cornerRadius: 18))
                                .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(.black.opacity(0.06)))
                        }
                    }
                    .padding(.horizontal, 3)
                    Text("How Sevam Verified works").font(ProntoType.font(16.7, .bold))
                        .frame(maxWidth: .infinity).padding(.top, 22)
                    ZStack {
                        VerifiedJourneyConnector()
                            .stroke(style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [3, 7]))
                            .foregroundStyle(Color(red: 0.86, green: 0.87, blue: 0.91))
                            .padding(.horizontal, 16)
                            .padding(.vertical, 12)
                            .accessibilityHidden(true)
                        VStack(spacing: 20) {
                            ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                                let isLeading = index.isMultiple(of: 2)
                                VStack(alignment: isLeading ? .leading : .trailing, spacing: -4) {
                                    Image(step.0).resizable().scaledToFit().frame(width: 87, height: 78).accessibilityHidden(true)
                                    Text(step.1).font(ProntoType.font(13, .medium))
                                        .frame(maxWidth: 158, alignment: .leading).padding(13)
                                        .background(Color(red: 0.95, green: 0.95, blue: 0.98), in: RoundedRectangle(cornerRadius: 14))
                                }.frame(maxWidth: .infinity, alignment: isLeading ? .leading : .trailing)
                            }
                        }.padding(.horizontal, 25)
                    }
                    Image("SevamCapturedVerifiedGuarantee").resizable().aspectRatio(contentMode: .fit)
                        .accessibilityLabel("48-hour money-back guarantee for technical failures and service quality issues.")
                    VStack(spacing: 4) {
                        Image("CapturedVerifiedLaurel").resizable().aspectRatio(contentMode: .fit).frame(width: 245)
                            .accessibilityLabel("4.86")
                        Text("User Rating").font(ProntoType.font(15, .bold))
                        Text("Loved by 50000+ families").font(ProntoType.font(13)).foregroundStyle(ProntoStyle.serviceBody)
                    }.frame(maxWidth: .infinity).padding(.top, 17).padding(.bottom, 42).id("verified-rating-reference")
                    Image("SevamCapturedVerifiedTrust").resizable().aspectRatio(contentMode: .fit).padding(.horizontal, -17)
                        .accessibilityLabel("Your Home is in Trusted Hands. 4.8 plus average ratings, over 120 hours of training, and background verification.")
                    Text("Frequently asked questions").font(ProntoType.font(16.7, .bold)).foregroundStyle(ProntoStyle.serviceHeading)
                        .id("verified-faq-reference")
                    VStack(spacing: 16) {
                    ForEach(verifiedFAQs, id: \.question) { faq in
                        let isExpanded = expandedVerifiedFAQs.contains(faq.question)
                        VStack(spacing: 0) {
                            Button {
                                withAnimation(.easeInOut(duration: 0.2)) {
                                    if isExpanded {
                                        expandedVerifiedFAQs.remove(faq.question)
                                    } else {
                                        expandedVerifiedFAQs.insert(faq.question)
                                    }
                                }
                            } label: {
                                HStack(spacing: 12) {
                                    Text(faq.question == "What if I have a dispute after the service?"
                                         ? "What if I have a dispute after the\nservice?" : faq.question)
                                        .font(ProntoType.font(15, .semibold))
                                        .accessibilityLabel(faq.question)
                                        .foregroundStyle(Color(red: 0.16, green: 0.20, blue: 0.29))
                                        .multilineTextAlignment(.leading)
                                    Spacer(minLength: 4)
                                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                                        .font(.system(size: 13, weight: .medium))
                                        .foregroundStyle(Color(red: 0.20, green: 0.24, blue: 0.32))
                                }
                                .padding(.horizontal, 14)
                                .padding(.vertical, 14)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)

                            if isExpanded {
                                Rectangle().fill(Color(red: 0.89, green: 0.90, blue: 0.94)).frame(height: 1)
                                Text(faq.answer)
                                    .font(ProntoType.font(13))
                                    .foregroundStyle(Color(red: 0.36, green: 0.39, blue: 0.47))
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .lineSpacing(5)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 15)
                            }
                        }
                        .background(Color(red: 0.96, green: 0.96, blue: 0.985), in: RoundedRectangle(cornerRadius: 21))
                        .overlay(RoundedRectangle(cornerRadius: 21).stroke(Color(red: 0.89, green: 0.90, blue: 0.95), lineWidth: 1))
                    }
                    }
                }
                .padding(.horizontal, 17).padding(.top, 20).padding(.bottom, 55)
            }
            .foregroundStyle(ProntoStyle.ink)
        }
        .background(.white)
        .overlay(alignment: .topLeading) {
            Button { route = nil } label: {
                ZStack {
                    Circle().fill(.white)
                    Circle().stroke(Color.black.opacity(0.06), lineWidth: 1)
                    Image(systemName: "arrow.left")
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(ProntoStyle.ink)
                }
                .frame(width: 44, height: 44)
            }.accessibilityLabel("Back").padding(.leading, 17).padding(.top, 75)
        }
        .ignoresSafeArea(edges: .top)
        .overlay { if showVerifiedConsent { verifiedConsentOverlay } }
        .onAppear {
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("--preview-verified-carousel") || ProcessInfo.processInfo.arguments.contains("--preview-verified-faq") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                    let target = ProcessInfo.processInfo.arguments.contains("--preview-verified-faq") ? "verified-faq-reference" : "verified-feature-carousel-reference"
                    let anchor = ProcessInfo.processInfo.arguments.contains("--preview-verified-faq")
                        ? UnitPoint(x: 0.5, y: 0.407)
                        : UnitPoint(x: 0.5, y: -0.16)
                    scrollProxy.scrollTo(target, anchor: anchor)
                }
            }
            #endif
        }
        }
        .environment(\.colorScheme, .light)
        .preferredColorScheme(.dark)
    }

    private var verifiedHeroImage: some View {
        VerifiedHeroMotion(portrait: verifiedPortraitHero)
    }

    private var verifiedPortraitHero: some View {
        GeometryReader { geometry in
            let scale = geometry.size.width / 620
            ZStack(alignment: .topLeading) {
                Image("SevamVerifiedHeroLive").resizable()
                    .frame(width: 652 * scale, height: 1440 * scale)
                    .position(x: (326 - 16) * scale, y: (720 - 134) * scale)
                // Replace the system island in the captured frame with the same room background.
                Image("SevamCapturedVerifiedHeroCurrent").resizable()
                    .frame(width: 620 * scale, height: 414 * scale)
                    .offset(y: -4 * scale)
                    .mask(alignment: .topLeading) {
                        Rectangle().frame(width: 220 * scale, height: 26 * scale)
                            .blur(radius: 1.5 * scale)
                            .position(x: 302 * scale, y: 9 * scale)
                    }
                Image("SevamVerifiedHeroRepair").resizable()
                    .frame(width: 620 * scale, height: 414 * scale)
                    .offset(y: 18 * scale)
                    .mask {
                        RadialGradient(
                            stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.96), .init(color: .clear, location: 1)],
                            center: UnitPoint(x: 60.0 / 620, y: 92.0 / 414),
                            startRadius: 0, endRadius: 35.5 * scale
                        )
                    }
            }.frame(width: geometry.size.width, height: geometry.size.height).clipped()
        }
        .aspectRatio(620.0 / 414, contentMode: .fit)
    }

    private var verifiedConsentOverlay: some View {
        ZStack(alignment: .bottom) {
            Color.black.opacity(0.52).ignoresSafeArea()
                .onTapGesture {
                    showVerifiedConsent = false
                    verifiedConsentFromCart = false
                }
            VStack(alignment: .leading, spacing: 0) {
                Capsule().fill(Color.gray.opacity(0.32)).frame(width: 36, height: 4)
                    .frame(maxWidth: .infinity).padding(.top, 10).padding(.bottom, 15)
                Text("Sevam Verified Terms and Conditions")
                    .font(.system(size: 17, weight: .bold)).foregroundStyle(ProntoStyle.ink)
                    .padding(.bottom, 14)
                HStack(alignment: .top, spacing: 8) {
                    Text("1.").font(.system(size: 13, weight: .regular))
                    Text("Your privacy comes first. Recordings are encrypted and anonymized instantly to remove personal information. Anonymized videos may be used to help us improve our services and train AI. To ensure complete satisfaction with the service, you will have 48 hours to view the anonymized recording.")
                        .font(.system(size: 13, weight: .regular)).lineSpacing(3)
                }
                    .foregroundStyle(Color(red: 0.31, green: 0.34, blue: 0.38))
                    .fixedSize(horizontal: false, vertical: true).padding(.bottom, 19)
                Button { verifiedConsentAccepted.toggle() } label: {
                    HStack(alignment: .center, spacing: 10) {
                        Text("I consent to this recording and confirm that everyone present at the service location has been informed and agrees to be recorded.")
                            .font(.system(size: 12, weight: .bold)).lineSpacing(2)
                            .foregroundStyle(ProntoStyle.ink).multilineTextAlignment(.leading)
                        Spacer(minLength: 0)
                        Image(systemName: verifiedConsentAccepted ? "checkmark.square.fill" : "square")
                            .font(.system(size: 21, weight: .regular))
                            .foregroundStyle(verifiedConsentAccepted ? ProntoStyle.brandBlue : Color.gray.opacity(0.22))
                    }.frame(maxWidth: .infinity, alignment: .leading).padding(12)
                        .background(.white, in: RoundedRectangle(cornerRadius: 13))
                        .overlay(RoundedRectangle(cornerRadius: 13).stroke(Color.black.opacity(0.035), lineWidth: 1))
                }.buttonStyle(.plain).padding(.bottom, 17)
                Button {
                    guard verifiedConsentAccepted else { return }
                    showVerifiedConsent = false
                    if verifiedConsentFromCart {
                        cartVerifiedAdded = true
                        verifiedConsentFromCart = false
                    } else {
                        guard let minutes = verifiedMinutes,
                              let index = services.firstIndex(where: { $0.id == 20 }) else { return }
                        services[index].quantity = 1
                        otherServiceDurations[20] = minutes
                        cartPrices[20] = localPrice(20, minutes: minutes, fallback: hourlyPrice(minutes))
                        cartMode = "Instant"
                        recurringBooking = false
                        goFromService(to: .cart)
                    }
                } label: {
                    Text("Confirm & Allow Recording")
                        .font(.system(size: 14, weight: .bold)).foregroundStyle(.white)
                        .frame(maxWidth: .infinity).frame(height: 42)
                        .background(verifiedConsentAccepted ? ProntoStyle.brandBlue : Color(red: 0.58, green: 0.72, blue: 0.94), in: RoundedRectangle(cornerRadius: 12))
                }.buttonStyle(.plain).disabled(!verifiedConsentAccepted)
                Button { showVerifiedTerms = true } label: {
                    (
                        Text("For details, refer to ")
                        + Text("terms and conditions").foregroundColor(ProntoStyle.brandBlue).underline()
                        + Text("\nof Sevam Verified bookings.")
                    )
                    .font(.system(size: 11, weight: .regular))
                    .foregroundColor(ProntoStyle.muted)
                    .multilineTextAlignment(.center)
                }
                    .frame(maxWidth: .infinity).padding(.top, 10)
                    .padding(.bottom, 18)
                    .accessibilityIdentifier("verified-terms-link")
            }
            .padding(.horizontal, 21)
            .frame(maxWidth: .infinity)
            .frame(height: UIScreen.main.bounds.height * 0.84, alignment: .topLeading)
            .background(.white, in: UnevenRoundedRectangle(topLeadingRadius: 23, topTrailingRadius: 23))
        }
        .ignoresSafeArea()
        .accessibilityAddTraits(.isModal)
        .fullScreenCover(isPresented: $showVerifiedTerms) {
            VStack(spacing: 0) {
                HStack(spacing: 18) {
                    Button { showVerifiedTerms = false } label: {
                        Image(systemName: "arrow.left").font(.system(size: 18, weight: .semibold))
                    }.accessibilityLabel("Back").accessibilityIdentifier("verified-terms-back")
                    Text("Terms of services").font(.system(size: 19, weight: .bold))
                    Spacer()
                }.padding(.horizontal, 22).padding(.top, 58).padding(.bottom, 15)
                SevamInformationPage(title: "Verified demo terms")
            }.background(.white).ignoresSafeArea(edges: .top)
        }
    }

    private var hourlyBanner: some View {
        Image("SevamStandaloneHourlyBanner")
            .resizable()
            .aspectRatio(1206.0 / 1073.0, contentMode: .fit)
            .accessibilityLabel("Hourly Service. One visit. Everything handled.")
            .overlay {
                GeometryReader { geometry in
                    Button { openSchedule(for: 1) } label: {
                        Color.clear.contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Book now")
                    .frame(width: geometry.size.width * 0.24, height: geometry.size.height * 0.085)
                    .position(x: geometry.size.width * 0.175, y: geometry.size.height * 0.825)
                }
            }
    }

    private func serviceFAQRow(_ faq: (question: String, answer: String), serviceID: Int) -> some View {
        let isExpanded = expandedServiceFAQs[serviceID] == faq.question
        let question = serviceID == 2 && faq.question == "How is this different from Bathroom Cleaning?" && UIScreen.main.bounds.width >= 400
            ? "How is this different from Bathroom\nCleaning?"
            : faq.question
        return VStack(spacing: 0) {
            Button {
                expandedServiceFAQs[serviceID] = isExpanded ? nil : faq.question
            } label: {
                HStack(alignment: .top, spacing: 12) {
                    Text(question)
                        .font(ProntoType.font(15, .semibold))
                        .lineSpacing(3)
                        .multilineTextAlignment(.leading)
                    Spacer(minLength: 8)
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(.system(size: 11, weight: .regular))
                        .padding(.top, 4)
                }
                .frame(maxWidth: .infinity, minHeight: 22, alignment: .leading)
                .padding(.horizontal, 14)
                .padding(.vertical, 14)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(faq.question)
            if isExpanded {
                Divider()
                Text(faq.answer)
                    .font(ProntoType.font(15))
                    .lineSpacing(3)
                    .foregroundStyle(ProntoStyle.serviceLabel)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
            }
        }
        .foregroundStyle(ProntoStyle.serviceInk)
        .background(isExpanded ? Color(red: 0.96, green: 0.965, blue: 0.965) : .white, in: RoundedRectangle(cornerRadius: 17))
        .overlay(RoundedRectangle(cornerRadius: 17).strokeBorder(Color.black.opacity(0.09)))
    }

    private func goFromService(to nextRoute: Route) {
        routeAfterService = nextRoute
        route = nil
    }

    private func scopeMark(_ symbol: String, compact: Bool, color: Color) -> some View {
        Image(systemName: symbol)
            .font(compact ? .system(size: 12, weight: .regular) : ProntoType.font(13, .bold))
            .foregroundStyle(color)
            .frame(width: compact ? 16 : nil)
            .padding(.top, 3)
            .accessibilityHidden(true)
    }

    private func durationCard(_ minutes: Int, _ price: Int, _ oldPrice: Int?) -> some View {
        let selectedMinutes = chosenService == 0 ? bundleMinutes : chosenService == 1 ? detailDuration :
            services.first(where: { $0.id == chosenService }).flatMap { cartMinutes($0) }
        let isSelected = selectedMinutes == minutes && services.contains { $0.id == chosenService && $0.quantity > 0 }
        let mint = Color(red: 0.91, green: 0.96, blue: 1)
        let addButtonMint = Color(red: 0.92, green: 0.96, blue: 1)
        let addButtonBorder = Color(red: 0.60, green: 0.79, blue: 1)
        let border = RoundedRectangle(cornerRadius: 16)
        return VStack(spacing: 9) {
            Text("\(minutes) mins").font(ProntoType.font(16.5, .bold)).foregroundStyle(ProntoStyle.serviceInk)
                .offset(x: chosenService == 0 ? 0.7 : 0, y: chosenService == 0 ? 1.3 : 0)
            HStack(spacing: 4) {
                Text("₹\(price)").font(ProntoType.font(13, .bold)).foregroundStyle(ProntoStyle.serviceInk)
                if let oldPrice {
                    Text("₹\(oldPrice)").font(ProntoType.font(12, .medium)).strikethrough().foregroundStyle(ProntoStyle.serviceLabel)
                }
            }
            .offset(x: chosenService == 0 ? 0.7 : 0, y: -0.7)
            Button {
                guard let index = services.firstIndex(where: { $0.id == chosenService }) else { return }
                services[index].quantity = isSelected ? 0 : 1
                cartPrices[chosenService] = isSelected ? nil : price
                switch chosenService {
                case 0: bundleMinutes = isSelected ? 90 : minutes
                case 1: detailDuration = isSelected ? 30 : minutes
                default: otherServiceDurations[chosenService] = isSelected ? nil : minutes
                }
            } label: {
                Text(isSelected ? "Added" : "Add").font(ProntoType.font(chosenService == 1 ? 14 : 15, .bold))
                    .foregroundStyle(isSelected ? .white : ProntoStyle.brandBlue)
                    .frame(width: 88, height: 38)
                    .background(isSelected ? ProntoStyle.brandBlue : addButtonMint, in: RoundedRectangle(cornerRadius: chosenService == 1 ? 12 : 13))
                    .overlay(RoundedRectangle(cornerRadius: chosenService == 1 ? 12 : 13).stroke(addButtonBorder, lineWidth: 1.4))
            }
            .accessibilityLabel(isSelected ? "Remove \(minutes) minutes" : "Add \(minutes) minutes")
                    .offset(y: chosenService == 1 ? 7 : chosenService == 0 ? 4.8 : 6)
        }
        .frame(width: 106, height: 120)
        .background(isSelected ? mint : .white, in: border)
        .overlay(border.stroke(isSelected ? ProntoStyle.brandBlue : .black.opacity(0.08)))
    }

    @ViewBuilder private var cartPage: some View {
        Group {
            if cartCount == 0 {
                emptyCartPage
            } else {
                filledCartPage
            }
        }
        .onChange(of: passEligibleService?.id) { _, serviceID in
            if serviceID == nil { cartPassAdded = false }
        }
        .onChange(of: hasHourlyService) { _, isEligible in
            if !isEligible { cartVerifiedAdded = false }
        }
        .overlay { if showVerifiedConsent { verifiedConsentOverlay } }
    }

    private func verifiedFeatureCard(image: String, title: String, description: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(image).resizable().aspectRatio(526.0 / 297, contentMode: .fill)
                .frame(width: UIScreen.main.bounds.width - 61, height: (UIScreen.main.bounds.width - 61) * 297 / 526)
                .clipShape(RoundedRectangle(cornerRadius: 18)).accessibilityHidden(true)
            Text(title).font(ProntoType.font(14, .semibold)).padding(.horizontal, 9)
            Text(description)
                .font(ProntoType.font(13)).foregroundStyle(ProntoStyle.serviceBody).padding(.horizontal, 9)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(width: UIScreen.main.bounds.width - 61, alignment: .leading)
    }

    private var cartHeader: some View {
        let address = selectedAddress.isEmpty ? "Gurugram, Haryana, India" : selectedAddress
        let location = address.split(separator: ",").first.map(String.init) ?? address
        return HStack(spacing: 18) {
            Button { route = nil } label: {
                Image(systemName: "arrow.left").font(.system(size: 16, weight: .medium))
                    .padding(4)
            }
                .accessibilityLabel("Back")
            VStack(alignment: .leading, spacing: 4) {
                Text(location).font(ProntoType.font(12, .medium)).lineLimit(1)
                Text(address)
                    .font(ProntoType.font(11.5)).foregroundStyle(ProntoStyle.muted).lineLimit(1)
            }
            Spacer()
            Button { cartSheet = .location } label: {
                Image(systemName: "chevron.down").font(.system(size: 14, weight: .semibold))
                    .padding(4)
            }
                .accessibilityLabel("Choose address")
        }
        .foregroundStyle(ProntoStyle.ink)
        .padding(.horizontal, 25).padding(.top, 72).padding(.bottom, 12)
        .background(.white)
    }

    private var cartCouponsButton: some View {
        Button { cartSheet = .coupons } label: {
            HStack(spacing: 12) {
                Image("CartCouponBadge").resizable().scaledToFit()
                    .frame(width: 19, height: 19).accessibilityHidden(true)
                Text("See all coupons").font(ProntoType.font(14, .semibold))
                Spacer()
                Image(systemName: "chevron.right").font(.system(size: 13, weight: .medium))
                    .accessibilityHidden(true)
            }
            .foregroundStyle(ProntoStyle.ink)
            .padding(.leading, 12).padding(.trailing, 19).frame(height: 47)
            .background(.white, in: RoundedRectangle(cornerRadius: 18))
        }.buttonStyle(.plain)
    }

    private var emptyCartPage: some View {
        VStack(spacing: 0) {
            cartHeader
            Divider()
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    Image("CapturedEmptyCart").resizable().aspectRatio(620.0 / 704, contentMode: .fit)
                        .padding(.top, 23).accessibilityHidden(true)
                    Text("Let’s start the cleaning?").font(.system(size: 21, weight: .bold))
                    Button("Let’s go") { tab = 0; route = nil }
                        .font(.system(size: 16, weight: .bold)).foregroundStyle(.white)
                        .frame(width: 111, height: 48)
                        .background(ProntoStyle.brandBlue, in: RoundedRectangle(cornerRadius: 13))
                }.padding(.bottom, 35)
            }
        }
        .foregroundStyle(ProntoStyle.ink).background(.white)
        .ignoresSafeArea(edges: .top)
        .sheet(item: $cartSheet) { _ in
            savedAddressesPage { cartSheet = nil }.presentationDragIndicator(.hidden)
        }
    }

    private var filledCartPage: some View {
        VStack(spacing: 0) {
            cartHeader
            ScrollView(showsIndicators: false) {
                VStack(spacing: 18) {
                    if cartMode == "Recurring" {
                        cartModePicker
                        recurringCartContent
                    } else {
                    VStack(spacing: 0) {
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text("Schedule your services")
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(ProntoStyle.muted)
                                Button { showCartSchedule = true } label: {
                                    Text(cartScheduleSlot.map { "\(cartScheduleDay), \($0)" } ?? "Choose a time")
                                        .font(ProntoType.font(13, .semibold))
                                        .foregroundStyle(ProntoStyle.ink)
                                        .underline(pattern: .dot)
                                }.buttonStyle(.plain)
                            }
                            Spacer()
                            Button { showCartSchedule = true } label: {
                                Text("Schedule").font(.system(size: 13, weight: .semibold)).foregroundStyle(.white)
                                    .frame(width: 81, height: 37)
                                    .background(ProntoStyle.brandBlue, in: RoundedRectangle(cornerRadius: 10))
                            }
                        }.padding(13)
                        if passEligibleService != nil { cartPassOffer }
                        else { Divider() }
                        ForEach(services.filter { $0.quantity > 0 }) { service in cartServiceRow(service) }
                        if cartPassAdded, passEligibleService != nil {
                            HStack(spacing: 12) {
                                Image("SevamCapturedCartPassApplied").resizable().scaledToFit().frame(width: 52)
                                    .accessibilityHidden(true)
                                Text("Sevam Pass applied · \(passMinutesUsed) mins used")
                                    .font(.system(size: 12, weight: .bold)).foregroundStyle(ProntoStyle.brandBlue)
                                Spacer(minLength: 0)
                            }
                            .padding(.horizontal, 12).frame(height: 35)
                            .background(LinearGradient(colors: [Color(red: 0.92, green: 0.96, blue: 1), Color(red: 1, green: 0.99, blue: 0.92)], startPoint: .leading, endPoint: .trailing), in: RoundedRectangle(cornerRadius: 12))
                            .padding(.horizontal, 7).padding(.bottom, 5)
                        }
                    }.background(.white).clipShape(RoundedRectangle(cornerRadius: 18))
                    Text("Time slot may change based on professional’s availability & service(s) booked.")
                        .font(.system(size: 12)).foregroundStyle(ProntoStyle.muted)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 36)
                        .padding(.top, -8)
                        .padding(.bottom, 8)
                    if hasHourlyService { cartVerifiedOffer.padding(.top, 6) }
                    if !cartPassAdded {
                        cartCouponsButton
                    }
                    VStack(spacing: 15) {
                        Image("SevamCapturedCartTip").resizable().aspectRatio(537.0 / 124, contentMode: .fit)
                            .clipShape(RoundedRectangle(cornerRadius: 15))
                            .accessibilityLabel("Say thanks with a tip. 100% of the tip goes to your professional.")
                        HStack(alignment: .top, spacing: 9) {
                            tipButton(20, artwork: "CartTipTea")
                            tipButton(30, artwork: "CartTipSnack", popular: true)
                            tipButton(50, artwork: "CartTipRide")
                            tipButton(nil)
                        }
                        if selectedTip != nil {
                            Toggle("Add this tip to my future bookings", isOn: Binding(
                                get: { preferredTip > 0 },
                                set: { enabled in
                                    preferredTip = enabled ? selectedTip ?? 0 : 0
                                    preferredTipIsCustom = enabled && customTipAmount != nil
                                }
                            )).font(.system(size: 13)).tint(ProntoStyle.brandBlue)
                            Button("Reset") {
                                preferredTip = 0
                                preferredTipIsCustom = false
                                selectTip(nil)
                            }.font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(.red).frame(maxWidth: .infinity, alignment: .trailing)
                        }
                        Text("5% GST applies on tips").font(.system(size: 12)).foregroundStyle(.gray)
                    }
                    .padding(9).padding(.bottom, 4)
                    .background(.white, in: RoundedRectangle(cornerRadius: 18))
                    .padding(.top, 4)
                    VStack(spacing: 0) {
                        HStack { Image(systemName: "phone.circle.fill").font(.system(size: 34)).foregroundStyle(.gray); VStack(alignment: .leading) { Text("Your contact").font(.system(size: 14, weight: .semibold)); Text(savedContactNumber.isEmpty ? "Add a phone number" : savedContactNumber).font(.system(size: 12)).foregroundStyle(.gray) }; Spacer(); Button("Update") { contactNumber = savedContactNumber; cartSheet = .contact }.font(.system(size: 12, weight: .semibold)).foregroundStyle(ProntoStyle.ink).padding(11).background(ProntoStyle.canvas, in: RoundedRectangle(cornerRadius: 12)) }.padding(12)
                        Divider().padding(.leading, 14)
                        Button { cartSheet = .about } label: {
                            HStack {
                                Image(systemName: "doc.text").font(.system(size: 20)).frame(width: 40, height: 40)
                                    .background(ProntoStyle.canvas, in: RoundedRectangle(cornerRadius: 11))
                                VStack(alignment: .leading) {
                                    Text("About your service").font(.system(size: 14, weight: .semibold))
                                    Text(cartScopeSummary).font(.system(size: 12)).foregroundStyle(.gray)
                                }
                                Spacer()
                                Image(systemName: "chevron.right")
                            }.foregroundStyle(ProntoStyle.ink).padding(12)
                        }
                    }.background(.white, in: RoundedRectangle(cornerRadius: 20))
                    cartBill
                    if !cartVerifiedAdded && !services.contains(where: { $0.id == 20 && $0.quantity > 0 }) {
                        Button {
                            cartMode = "Recurring"
                            recurringBooking = true
                            cartScheduleSurcharge = 0
                            if let time = cartScheduleSlot,
                               let start = ProntoDemoBooking.scheduledDate(day: cartScheduleDay, time: time) {
                                recurrenceStartDate = start
                            }
                        } label: {
                            HStack {
                                Label("Recurring booking", systemImage: "repeat")
                                Spacer()
                                Image(systemName: "chevron.right")
                            }
                            .font(ProntoType.font(14, .semibold)).foregroundStyle(ProntoStyle.ink)
                            .padding(15).background(.white, in: RoundedRectangle(cornerRadius: 15))
                        }.accessibilityLabel("Recurring booking")
                    }
                    #if DEBUG
                    if localBookingTestEnabled {
                        Button("Local booking test") { showLocalBookingTest = true }
                            .font(ProntoType.font(14, .semibold)).foregroundStyle(ProntoStyle.brandBlue)
                            .disabled(cartPassAdded || cartVerifiedAdded || localBookingItems.isEmpty)
                    }
                    #endif
                    }
                }.padding(.horizontal, 18).padding(.top, 24).padding(.bottom, 115)
            }.background(ProntoStyle.canvas)
            Button {
                if detailedAddresses.contains(where: { $0.fullAddress == selectedAddress }) {
                    showDemoCheckout = true
                } else if detailedAddresses.isEmpty {
                    addressDetailsLocation = currentAddressLocation
                    showAddressDetails = true
                } else {
                    cartSheet = .location
                }
            } label: {
                HStack {
                    Text(detailedAddresses.contains(where: { $0.fullAddress == selectedAddress })
                         ? "Continue" : cartMode == "Recurring" ? "Pay now" : "Add address and continue")
                    if cartMode == "Recurring" { Spacer(); Text("₹\(cartTotal * recurrenceVisits)") }
                }
                .font(.system(size: 16, weight: .bold)).foregroundStyle(.white).padding(.horizontal, 18)
                .frame(maxWidth: .infinity).frame(height: 52).background(ProntoStyle.brandBlue, in: RoundedRectangle(cornerRadius: 14))
            }
            .disabled(cartService == nil || (cartMode == "Recurring" && !validRecurrence) || (cartMode == "Scheduled" && demoCheckoutStart == nil))
            .opacity(cartService == nil || (cartMode == "Recurring" && !validRecurrence) || (cartMode == "Scheduled" && demoCheckoutStart == nil) ? 0.5 : 1)
            .padding(.horizontal, 17).padding(.top, 12).padding(.bottom, 13).background(.white)
        }
        .background(ProntoStyle.canvas)
        .tint(ProntoStyle.brandBlue)
        .ignoresSafeArea(edges: .top)
        .onAppear {
            if selectedTip == nil, (1...100_000).contains(preferredTip) {
                selectTip(preferredTip, custom: preferredTipIsCustom)
            }
        }
        .alert("Add a tip", isPresented: $showCustomTip) {
            TextField("Amount in ₹", text: $customTipDraft).keyboardType(.numberPad)
            Button("Cancel", role: .cancel) {}
            Button("Apply") {
                if let amount = Int(customTipDraft), (1...100_000).contains(amount) {
                    selectTip(amount, custom: true)
                }
            }.disabled(!(Int(customTipDraft).map { (1...100_000).contains($0) } ?? false))
        } message: {
            Text("Enter an amount for your professional.")
        }
        .sheet(item: $cartSheet, onDismiss: {
            if openAddressAfterSheet {
                openAddressAfterSheet = false
                showAddressDetails = true
            }
        }) { sheet in
            switch sheet {
            case .coupons:
                couponsPage.presentationDragIndicator(.hidden)
            case .contact:
                contactPage.presentationDragIndicator(.hidden)
            case .about:
                aboutPage.presentationDetents([.medium, .large])
            case .location:
                savedAddressesPage { cartSheet = nil }
                    .presentationDragIndicator(.hidden)
            }
        }
        .fullScreenCover(isPresented: $showAddressDetails, onDismiss: {
            if openLocationAfterAddress {
                openLocationAfterAddress = false
                cartSheet = .location
            }
        }) { addressDetailsPage }
        .fullScreenCover(isPresented: $showDemoCheckout, onDismiss: {
            if openBookingsAfterCheckout {
                openBookingsAfterCheckout = false
                route = nil
                bookingsReturnToProfile = false
                bookingFilter = "Upcoming"
                tab = 1
            }
        }) {
            if let gateway = liveGateway, gateway.paymentsEnabled {
                SevamGatewayCheckoutPage(gateway: gateway, request: gatewayCheckoutRequest,
                                         pendingID: $pendingGatewayCheckout, onDone: {
                    pendingGatewayCheckout = ""
                    finishCheckout()
                }) {
                    showDemoCheckout = false
                }
            } else if gatewayEnabled {
                ContentUnavailableView {
                    Label("Booking unavailable", systemImage: "network.slash")
                } description: {
                    Text(liveGateway == nil ? "The shared gateway address is invalid." : "Online payments are unavailable for this build.")
                } actions: {
                    Button("Back") { showDemoCheckout = false }
                }
            } else {
                demoCheckoutPage
            }
        }
        #if DEBUG
        .fullScreenCover(isPresented: $showLocalBookingTest) {
            if let api = ProntoLocalAPI(), api.supportsLocalBookingTests {
                LocalBookingTestView(api: api, items: localBookingItems) { showLocalBookingTest = false }
            }
        }
        #endif
        .sheet(isPresented: $showRecurrenceEditor) { recurrenceEditor.presentationDetents([.medium]).presentationDragIndicator(.visible) }
        .overlay {
            if showCartSchedule { cartScheduleOverlay }
            if showPassRemoval { passRemovalDialog }
        }
    }

    private var cartModePicker: some View {
        let verifiedSelected = cartVerifiedAdded || services.contains { $0.id == 20 && $0.quantity > 0 }
        return HStack(spacing: 2) {
            ForEach(["Instant", "Scheduled", "Recurring"], id: \.self) { mode in
                scheduleModeButton(mode, selected: cartMode == mode) {
                    guard !(mode == "Recurring" && verifiedSelected) else { return }
                    if mode == "Recurring", cartMode != "Recurring", let time = cartScheduleSlot,
                       let start = ProntoDemoBooking.scheduledDate(day: cartScheduleDay, time: time) {
                        recurrenceStartDate = start
                    }
                    cartMode = mode
                    recurringBooking = mode == "Recurring"
                    cartScheduleSurcharge = mode == "Scheduled" && cartScheduleSlot == "10:30 am" ? 10 : 0
                    if mode == "Scheduled", cartScheduleSlot == nil { showCartSchedule = true }
                }
                .opacity(mode == "Recurring" && verifiedSelected ? 0.45 : 1)
                .disabled(mode == "Recurring" && verifiedSelected)
            }
        }
        .padding(4)
        .background(.white, in: Capsule())
        .overlay(Capsule().stroke(Color.black.opacity(0.06)))
    }

    private var recurringCartContent: some View {
        VStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Review booking").font(.system(size: 17, weight: .bold))
                        Text("(services.filter { $0.quantity > 0 }.count) services per visit").font(.system(size: 12)).foregroundStyle(ProntoStyle.muted)
                    }
                    Spacer()
                    Text("Recurring").font(.system(size: 11, weight: .bold)).foregroundStyle(ProntoStyle.brandBlue)
                        .padding(.horizontal, 10).padding(.vertical, 6).background(ProntoStyle.brandWash, in: Capsule())
                }
                ForEach(services.filter { $0.quantity > 0 }) { service in
                    HStack(spacing: 10) {
                        serviceIcon(service, size: 48)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(service.name).font(.system(size: 14, weight: .semibold))
                            Text(cartMinutes(service).map { "\($0) min" } ?? "1 visit").font(.system(size: 12)).foregroundStyle(ProntoStyle.muted)
                        }.frame(maxWidth: .infinity, alignment: .leading)
                        Text("₹\(cartLinePrice(service) * recurrenceVisits)").font(.system(size: 14, weight: .bold))
                        Button {
                            if let index = services.firstIndex(where: { $0.id == service.id }) {
                                services[index].quantity = 0
                                cartPrices[service.id] = nil
                                otherServiceDurations[service.id] = nil
                            }
                        } label: {
                            Image(systemName: "trash").font(.system(size: 14)).foregroundStyle(ProntoStyle.muted).padding(7)
                        }.accessibilityLabel("Remove \(service.name)")
                    }.padding(12).background(ProntoStyle.canvas, in: RoundedRectangle(cornerRadius: 13))
                }
                recurringCartDetails
            }.padding(15).background(.white, in: RoundedRectangle(cornerRadius: 18))

            Button { tab = 0; route = nil } label: {
                HStack { Image(systemName: "plus.circle.fill"); Text("Missed something? Add more services."); Spacer(); Image(systemName: "chevron.right") }
                    .font(.system(size: 14, weight: .semibold)).foregroundStyle(ProntoStyle.ink)
                    .padding(15).background(.white, in: RoundedRectangle(cornerRadius: 15))
            }
            Button { cartSheet = .coupons } label: {
                HStack { Image(systemName: "percent"); Text("View all coupons"); Spacer(); Image(systemName: "chevron.right") }
                    .font(.system(size: 14, weight: .semibold)).foregroundStyle(ProntoStyle.ink)
                    .padding(15).background(.white, in: RoundedRectangle(cornerRadius: 15))
            }
            VStack(alignment: .leading, spacing: 8) {
                Text("Bill details").font(.system(size: 16, weight: .bold))
                billRow("\(cartService?.name ?? "Service") · \(recurrenceVisits) visits", "₹\(cartTotal * recurrenceVisits)")
                Divider()
                billRow("To pay", "₹\(cartTotal * recurrenceVisits)", bold: true)
            }.padding(15).background(.white, in: RoundedRectangle(cornerRadius: 18))
        }
    }

    private var recurrenceEditor: some View {
        NavigationStack {
            Form {
                Section("Schedule") {
                    Picker("Frequency", selection: $recurrenceFrequency) {
                        Text("Every day").tag("Daily")
                        Text("Weekly").tag("Weekly")
                        Text("Custom days").tag("Custom")
                    }
                    DatePicker("Starts", selection: $recurrenceStartDate, in: Date.now..., displayedComponents: .date)
                    DatePicker("Time", selection: $recurrenceStartDate, displayedComponents: .hourAndMinute)
                    Picker("Duration", selection: $recurrenceDurationDays) {
                        ForEach([7, 14, 30, 60, 90], id: \.self) { days in Text("\(days) days").tag(days) }
                    }
                    if recurrenceFrequency == "Custom" {
                        ForEach(["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"], id: \.self) { day in
                            Toggle(day, isOn: Binding(get: { recurrenceDays.contains(day) }, set: { enabled in
                                if enabled { recurrenceDays.insert(day) } else { recurrenceDays.remove(day) }
                            })).tint(ProntoStyle.brandBlue)
                        }
                    }
                }
            }
            .navigationTitle("Recurring booking")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) {
                Button("Done") { showRecurrenceEditor = false }.disabled(!validRecurrence)
            } }
        }
        .environment(\.calendar, ProntoScheduleCalendar.india)
        .environment(\.timeZone, ProntoScheduleCalendar.india.timeZone)
        .tint(ProntoStyle.brandBlue)
    }

    private var cartPassOffer: some View {
        HStack(spacing: 9) {
            Image(cartPassAdded ? "SevamCapturedCartPassSelected" : "SevamCapturedCartPass").resizable().scaledToFit()
                .frame(width: 55, height: 50).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text("Sevam Pass").font(.system(size: 14, weight: .bold))
                Text("• 3 visits x 60 mins").font(.system(size: 12, weight: .medium))
                (Text("• Just ") + Text("₹82/visit").foregroundStyle(ProntoStyle.brandBlue)).font(.system(size: 12, weight: .medium))
            }.frame(maxWidth: .infinity, alignment: .leading)
            cartPrice("₹248.86", previous: "₹787.5")
            Button {
                if cartPassAdded { showPassRemoval = true }
                else { cartPassAdded = true }
            } label: {
                HStack(spacing: 5) {
                    Text(cartPassAdded ? "Added" : "Add")
                    if cartPassAdded { Image(systemName: "xmark").font(.system(size: 11, weight: .semibold)) }
                }
                .font(.system(size: 14, weight: .semibold)).foregroundStyle(.white)
                .frame(width: 90, height: 35)
                .background(ProntoStyle.brandBlue, in: RoundedRectangle(cornerRadius: 9))
            }.accessibilityLabel(cartPassAdded ? "Remove Sevam Pass" : "Add Sevam Pass")
        }
        .padding(.horizontal, 13).frame(minHeight: 81)
        .background(cartPassAdded ? .white : Color(red: 0.90, green: 0.94, blue: 1))
        .overlay(alignment: .bottom) { if cartPassAdded { Divider() } }
    }

    private var cartVerifiedOffer: some View {
        VStack(spacing: 0) {
            Image("SevamCapturedCartVerified").resizable().aspectRatio(565.0 / 144, contentMode: .fit)
                .accessibilityLabel("Try Sevam Verified. Encrypted service recordings, top-rated pros and priority support.")
            HStack(spacing: 9) {
                Text("Upgrade to Sevam Verified home-cleaning").font(.system(size: 14, weight: .bold))
                    .frame(maxWidth: .infinity, alignment: .leading)
                cartPrice("₹0", previous: "₹200").padding(.trailing, 4)
                Button {
                    if cartVerifiedAdded {
                        cartVerifiedAdded = false
                    } else {
                        verifiedConsentFromCart = true
                        verifiedConsentAccepted = false
                        showVerifiedConsent = true
                    }
                } label: {
                    HStack(spacing: 5) {
                        Text(cartVerifiedAdded ? "Added" : "Upgrade")
                        if cartVerifiedAdded { Image(systemName: "trash").foregroundStyle(.red.opacity(0.7)) }
                    }
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(cartVerifiedAdded ? ProntoStyle.brandBlue : .white)
                    .frame(width: cartVerifiedAdded ? 87 : 79, height: 37)
                    .background(cartVerifiedAdded ? ProntoStyle.brandWash : ProntoStyle.brandBlue, in: RoundedRectangle(cornerRadius: 10))
                    .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(ProntoStyle.brandBlue.opacity(0.35)))
                }.accessibilityLabel(cartVerifiedAdded ? "Remove Verified upgrade" : "Upgrade to Sevam Verified")
            }.padding(13)
        }.background(.white).clipShape(RoundedRectangle(cornerRadius: 17))
    }

    private var passRemovalDialog: some View {
        ZStack {
            Color.black.opacity(0.62).ignoresSafeArea()
                .onTapGesture { showPassRemoval = false }
            VStack(spacing: 10) {
                Image("CapturedPassWarning").resizable().scaledToFit().frame(width: 68, height: 67)
                    .accessibilityHidden(true)
                Text("You will miss out on\n₹538 savings")
                    .font(.system(size: 21, weight: .bold)).multilineTextAlignment(.center)
                Text("How do you want to proceed?").font(.system(size: 14)).foregroundStyle(ProntoStyle.muted)
                HStack(spacing: 12) {
                    Button("Remove") { cartPassAdded = false; showPassRemoval = false }
                        .foregroundStyle(.red).frame(maxWidth: .infinity).frame(height: 44)
                        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.black.opacity(0.08)))
                    Button("Continue") { showPassRemoval = false }
                        .foregroundStyle(.white).frame(maxWidth: .infinity).frame(height: 44)
                        .background(ProntoStyle.brandBlue, in: RoundedRectangle(cornerRadius: 12))
                }.font(.system(size: 16, weight: .bold)).padding(.top, 10)
            }
            .padding(14).padding(.vertical, 5).frame(maxWidth: 270)
            .background(.white, in: RoundedRectangle(cornerRadius: 25))
            .accessibilityAddTraits(.isModal)
        }
    }

    private var cartBill: some View {
        return VStack(alignment: .leading, spacing: 10) {
            Text("Bill details").font(.system(size: 17, weight: .bold))
            billRow("Item total", "₹\(cartTotal)")
            if passPrice > 0 { billRow("Sevam Pass", "₹248.86") }
            if cartVerifiedAdded { billRow("Sevam Verified upgrade", "₹0") }
            if cartScheduleSurcharge > 0 { billRow("Time slot surcharge", "₹\(cartScheduleSurcharge)") }
            if let selectedTip {
                billRow("Tip", demoAmount(selectedTip * 100))
                billRow("GST on tip", demoAmount(tipGSTPaise))
            }
            Divider()
            billRow("To pay", demoAmount(demoCheckoutTotal), bold: true)
        }.padding(17).background(.white, in: RoundedRectangle(cornerRadius: 20))
    }

    private var gatewayCheckoutRequest: SevamGateway.CheckoutRequest? {
        guard gatewayCatalogReady, cartService != nil, !localBookingItems.isEmpty,
              localBookingItems.allSatisfy({ item in
                  localCatalog[item.serviceID]?.durations.contains(where: { $0.minutes == item.minutes }) == true
              }) else { return nil }
        let dates: [Date]
        let mode: SevamGateway.CheckoutRequest.Mode
        if cartMode == "Recurring" {
            guard validRecurrence else { return nil }
            mode = .recurring
            dates = recurringDates
        } else if cartMode == "Scheduled" {
            guard let start = demoCheckoutStart else { return nil }
            mode = .scheduled
            dates = [start]
        } else {
            mode = .instant
            dates = []
        }
        let formatter = ISO8601DateFormatter()
        let coupon = couponCode.trimmingCharacters(in: .whitespacesAndNewlines)
        return .init(clientRequestID: "", mode: mode, startsAt: dates.map { formatter.string(from: $0) },
                     address: selectedAddress, items: localBookingItems,
                     passRequested: cartPassAdded, verifiedRequested: cartVerifiedAdded,
                     tipPaise: (selectedTip ?? 0) * 100, couponCode: coupon.isEmpty ? nil : coupon)
    }

    private var demoCheckoutStart: Date? {
        if cartMode == "Recurring" { return validRecurrence ? recurringDates.first : nil }
        if cartMode == "Scheduled" {
            guard let time = cartScheduleSlot else { return nil }
            return ProntoDemoBooking.scheduledDate(day: cartScheduleDay, time: time)
        }
        return Date.now.addingTimeInterval(15 * 60)
    }

    private var tipGSTPaise: Int { (selectedTip ?? 0) * 5 }

    private var demoCheckoutTotal: Int {
        if cartMode == "Recurring" { return cartTotal * recurrenceVisits * 100 }
        return (cartTotal + (selectedTip ?? 0) + cartScheduleSurcharge) * 100
            + tipGSTPaise
            + NSDecimalNumber(decimal: passPrice * 100).intValue
    }

    @MainActor private func refreshGatewayBookings() async {
        guard let gateway = liveGateway else { return }
        guard gateway.hasSession else {
            liveBookings = []
            liveBookingError = nil
            return
        }
        do {
            liveBookings = try await gateway.bookings()
            liveBookingError = nil
        } catch {
            liveBookings = []
            liveBookingError = error.localizedDescription
        }
    }

    private var liveBookingHistory: some View {
        ScrollView {
            if let gateway = liveGateway {
                if gateway.hasSession {
                    if let liveBookingError {
                        Text(liveBookingError).foregroundStyle(ProntoStyle.muted)
                        Button("Retry") { Task { await refreshGatewayBookings() } }
                    } else {
                        let bookings = liveBookings.filter {
                            ($0.status == .confirmed && $0.startAt >= .now) == (bookingFilter == "Upcoming")
                        }.sorted { $0.startAt < $1.startAt }
                        if bookings.isEmpty {
                            Text("No bookings found").foregroundStyle(ProntoStyle.muted)
                        }
                        ForEach(bookings, id: \.id) { booking in
                            Button { selectedLiveBooking = booking } label: {
                                VStack(alignment: .leading, spacing: 8) {
                                    Text(booking.items.map(\.name).joined(separator: ", ")).font(ProntoType.font(16, .semibold))
                                    Text(demoDate(booking.startAt)).font(ProntoType.font(13))
                                    Text(booking.status.rawValue.capitalized).font(ProntoType.font(13))
                                }.frame(maxWidth: .infinity, alignment: .leading).padding(14)
                                    .background(ProntoStyle.canvas, in: RoundedRectangle(cornerRadius: 14))
                            }.buttonStyle(.plain)
                        }
                    }
                } else {
                    Button("Sign in to view bookings") { showGatewaySignIn = true }
                }
            } else {
                Text("Booking history is unavailable.").foregroundStyle(ProntoStyle.muted)
            }
        }.padding(17).refreshable { await refreshGatewayBookings() }
    }

    private func liveBookingDetails(_ booking: SevamGateway.Booking) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 15) {
                Text("Booking details").font(ProntoType.font(21, .bold))
                Text(demoDate(booking.startAt))
                Text(booking.address)
                Text(demoAmount(booking.totalPaise))
                if let issue = liveBookingError { Text(issue).foregroundStyle(.red) }
                if booking.status == .confirmed, let gateway = liveGateway {
                    SevamGatewayTracking(gateway: gateway, bookingID: booking.id)
                }
                if booking.status == .confirmed, booking.startAt >= .now, let gateway = liveGateway {
                    Button("Cancel booking", role: .destructive) { confirmLiveCancellation = true }
                        .disabled(cancellingBooking)
                        .confirmationDialog("Cancel this booking?", isPresented: $confirmLiveCancellation, titleVisibility: .visible) {
                            Button("Cancel booking", role: .destructive) {
                                Task { await cancelLiveBooking(booking, gateway: gateway) }
                            }
                            Button("Keep booking", role: .cancel) {}
                        }
                }
                Button("Done") { selectedLiveBooking = nil }
            }.frame(maxWidth: .infinity, alignment: .leading).padding(22)
        }
    }

    @MainActor private func cancelLiveBooking(_ booking: SevamGateway.Booking, gateway: SevamGateway) async {
        guard !cancellingBooking else { return }
        cancellingBooking = true
        defer { cancellingBooking = false }
        do {
            _ = try await gateway.cancelBooking(id: booking.id)
            selectedLiveBooking = nil
            await refreshGatewayBookings()
        } catch {
            liveBookingError = error.localizedDescription
        }
    }

    private var demoCheckoutPage: some View {
        VStack(spacing: 0) {
            HStack {
                Button { showDemoCheckout = false } label: {
                    Image(systemName: "arrow.left").font(.system(size: 20, weight: .medium))
                }.accessibilityLabel("Back").disabled(checkoutSubmitting)
                Text("Checkout").font(ProntoType.font(18, .bold))
                Spacer()
            }.padding(.horizontal, 20).padding(.vertical, 18).background(.white)
            ScrollView {
                VStack(alignment: .leading, spacing: 17) {
                    Text("Booking summary").font(ProntoType.font(21, .bold))
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(services.filter { $0.quantity > 0 }) { service in
                            HStack {
                                Text(service.name).font(ProntoType.font(15, .semibold))
                                Spacer()
                                Text("\(cartMinutes(service) ?? 30) mins × \(service.quantity)")
                                    .font(ProntoType.font(12)).foregroundStyle(ProntoStyle.muted)
                            }
                        }
                        if cartPassAdded && cartMode != "Recurring" { Text("Sevam Pass").font(ProntoType.font(14)) }
                        if cartVerifiedAdded { Text("Sevam Verified upgrade").font(ProntoType.font(14)) }
                        if cartMode == "Recurring" {
                            Text("\(recurrenceFrequency) · \(recurrenceVisits) visits").font(ProntoType.font(14))
                        }
                        Divider()
                        if let start = demoCheckoutStart {
                            Text(demoDate(start)).font(ProntoType.font(14, .medium))
                        } else {
                            Text("This time is no longer available. Go back and choose another time.")
                                .font(ProntoType.font(13)).foregroundStyle(.red)
                        }
                        Text(selectedAddress).font(ProntoType.font(14)).foregroundStyle(ProntoStyle.muted)
                    }.padding(17).frame(maxWidth: .infinity, alignment: .leading)
                        .background(.white, in: RoundedRectangle(cornerRadius: 18))
                    HStack {
                        Text("Total").font(ProntoType.font(16, .bold))
                        Spacer()
                        Text(demoAmount(demoCheckoutTotal)).font(ProntoType.font(17, .bold))
                    }.padding(17).background(.white, in: RoundedRectangle(cornerRadius: 18))
                    Text(localCheckoutRequested
                         ? "Local development checkout. No payment is taken and no professional is dispatched."
                         : "Demo checkout. Saving creates a booking on this device only. No payment is taken and no professional is dispatched.")
                        .font(ProntoType.font(13)).foregroundStyle(ProntoStyle.muted)
                    if let issue = localCheckoutIssue ?? checkoutError {
                        Text(issue).font(ProntoType.font(13)).foregroundStyle(.red)
                    }
                }.padding(18)
            }.background(ProntoStyle.canvas)
            Button {
                if localCheckoutRequested { Task { await saveLocalBackendBooking() } }
                else { saveDemoBooking() }
            } label: {
                Group {
                    if checkoutSubmitting { ProgressView().tint(.white) }
                    else { Text(localCheckoutRequested ? "Save local booking" : "Save demo booking") }
                }.font(ProntoType.font(16, .bold))
                    .foregroundStyle(.white).frame(maxWidth: .infinity).frame(height: 52)
                    .background(ProntoStyle.brandBlue, in: RoundedRectangle(cornerRadius: 14))
            }
            .disabled(demoCheckoutStart == nil || cartService == nil || localCheckoutIssue != nil || checkoutSubmitting)
            .padding(17).background(.white)
        }.foregroundStyle(ProntoStyle.ink).background(.white)
        .interactiveDismissDisabled(checkoutSubmitting)
    }

    @MainActor private func saveLocalBackendBooking() async {
        guard !checkoutSubmitting, localCheckoutIssue == nil,
              let api = ProntoLocalAPI(), api.supportsLocalBookingTests,
              let start = demoCheckoutStart,
              detailedAddresses.contains(where: { $0.fullAddress == selectedAddress }) else { return }
        let items = localBookingItems
        guard !items.isEmpty else { return }
        let dates = cartMode == "Recurring" ? recurringDates : [start]
        let formatter = ISO8601DateFormatter()
        formatter.timeZone = ProntoScheduleCalendar.india.timeZone
        let timestamps = dates.map(formatter.string(from:))
        guard !timestamps.isEmpty else { return }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let payload = ProntoLocalAPI.BookingSeriesRequest(clientRequestID: "", startsAt: timestamps,
            address: selectedAddress, items: items)
        guard let data = try? encoder.encode(payload) else { return }
        let fingerprint = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        if pendingLocalCheckoutFingerprint != fingerprint || pendingLocalCheckoutKey.isEmpty {
            pendingLocalCheckoutKey = UUID().uuidString
            pendingLocalCheckoutFingerprint = fingerprint
        }
        let key = pendingLocalCheckoutKey
        checkoutSubmitting = true
        checkoutError = nil
        defer { checkoutSubmitting = false }
        do {
            let receipts: [ProntoLocalAPI.BookingReceipt]
            if timestamps.count == 1 {
                receipts = [try await api.createLocalBooking(.init(clientRequestID: key, startAt: timestamps[0],
                    address: selectedAddress, items: items))]
            } else {
                receipts = try await api.createLocalBookingSeries(.init(clientRequestID: key, startsAt: timestamps,
                    address: selectedAddress, items: items))
            }
            let selectedItems = services.filter { $0.quantity > 0 }.compactMap { service -> ProntoDemoBooking.Item? in
                guard let minutes = cartMinutes(service) else { return nil }
                return .init(serviceID: service.id, name: service.name, minutes: minutes, quantity: service.quantity)
            }
            var bookings = demoBookings
            for (date, receipt) in zip(dates, receipts) where !bookings.contains(where: {
                $0.localBackendID == receipt.id && $0.localBackendRequestID == key
            }) {
                bookings.append(ProntoDemoBooking(id: UUID(), startsAt: date, address: selectedAddress,
                    items: selectedItems, totalPaise: receipt.total * 100, visits: 1, recurrence: nil,
                    includesPass: false, verifiedUpgrade: false,
                    status: receipt.status == "cancelled" ? .cancelled : .scheduled,
                    localBackendID: receipt.id, localBackendRequestID: key))
            }
            saveDemoBookings(bookings)
            pendingLocalCheckoutKey = ""
            pendingLocalCheckoutFingerprint = ""
            finishCheckout()
        } catch {
            checkoutError = error.localizedDescription
        }
    }

    private func saveDemoBooking() {
        guard let start = demoCheckoutStart,
              detailedAddresses.contains(where: { $0.fullAddress == selectedAddress }) else { return }
        let items = services.filter { $0.quantity > 0 }.compactMap { service -> ProntoDemoBooking.Item? in
            guard let minutes = cartMinutes(service) else { return nil }
            return .init(serviceID: service.id, name: service.name, minutes: minutes, quantity: service.quantity)
        }
        guard !items.isEmpty else { return }
        let recurring = cartMode == "Recurring"
        let booking = ProntoDemoBooking(id: UUID(), startsAt: start, address: selectedAddress,
            items: items, totalPaise: demoCheckoutTotal, visits: recurring ? recurrenceVisits : 1,
            recurrence: recurring ? recurrenceFrequency : nil, includesPass: cartPassAdded && !recurring,
            verifiedUpgrade: cartVerifiedAdded, recurrenceDates: recurring ? recurringDates : nil)
        saveDemoBookings(demoBookings + [booking])
        finishCheckout()
    }

    private func finishCheckout() {
        for index in services.indices { services[index].quantity = 0 }
        cartPrices.removeAll()
        otherServiceDurations.removeAll()
        bundleMinutes = 90
        detailDuration = 30
        cartPassAdded = false
        cartVerifiedAdded = false
        cartScheduleSlot = nil
        cartScheduleSurcharge = 0
        selectedTip = nil
        customTipAmount = nil
        cartMode = "Instant"
        recurringBooking = false
        openBookingsAfterCheckout = true
        showDemoCheckout = false
    }

    private func cartPrice(_ current: String, previous: String?) -> some View {
        VStack(alignment: .trailing, spacing: 5) {
            if let previous { Text(previous).font(.system(size: 11, weight: .medium)).strikethrough().foregroundStyle(ProntoStyle.muted) }
            Text(current).font(.system(size: 13, weight: .bold)).foregroundStyle(ProntoStyle.ink)
        }.fixedSize()
    }

    private var recurringCartDetails: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack {
                Text("Days selected:").foregroundStyle(.gray)
                Spacer()
                Text(recurrenceFrequency == "Daily" ? "Everyday" : recurrenceFrequency == "Custom"
                     ? ProntoScheduleCalendar.weekdays.filter { recurrenceDays.contains($0) }.joined(separator: ", ")
                     : ProntoScheduleCalendar.weekdayName(for: recurrenceStartDate)).fontWeight(.semibold)
            }
            HStack { Text("Starts at:").foregroundStyle(.gray); Spacer(); Text(recurringDateLabel(recurrenceStartDate, format: "h:mm a")).fontWeight(.semibold) }
            HStack { Text("Duration:").foregroundStyle(.gray); Spacer(); Text("\(cartService.flatMap { cartMinutes($0) } ?? scheduleMinutes) min").fontWeight(.semibold) }
            HStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 4) { Text("Starts").font(.system(size: 11)).foregroundStyle(.gray); Text(recurringDateLabel(recurrenceStartDate, format: "MMM d")).font(.system(size: 13, weight: .semibold)) }.frame(maxWidth: .infinity, alignment: .leading)
                Rectangle().fill(Color.black.opacity(0.08)).frame(width: 1, height: 32)
                VStack(alignment: .leading, spacing: 4) { Text("Ends").font(.system(size: 11)).foregroundStyle(.gray); Text(ProntoScheduleCalendar.india.date(byAdding: .day, value: recurrenceDurationDays - 1, to: recurrenceStartDate).map { recurringDateLabel($0, format: "MMM d") } ?? "—").font(.system(size: 13, weight: .semibold)) }.frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 12)
                Rectangle().fill(Color.black.opacity(0.08)).frame(width: 1, height: 32)
                VStack(alignment: .leading, spacing: 4) { Text("Visits").font(.system(size: 11)).foregroundStyle(.gray); Text("\(recurrenceVisits)").font(.system(size: 13, weight: .semibold)) }.frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 12)
            Button("Edit") { showRecurrenceEditor = true }.font(.system(size: 13, weight: .bold)).foregroundStyle(ProntoStyle.brandBlue).padding(.leading, 8)
            }.padding(12).background(ProntoStyle.canvas, in: RoundedRectangle(cornerRadius: 12))
            Label("We’ll assign the best available partner for each visit.", systemImage: "info.circle").font(.system(size: 11)).foregroundStyle(.gray)
        }.font(.system(size: 13))
    }

    private func recurringDateLabel(_ date: Date, format: String) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_IN")
        formatter.timeZone = ProntoScheduleCalendar.india.timeZone
        formatter.dateFormat = format
        return formatter.string(from: date)
    }

    private var cartScheduleOverlay: some View {
        let duration = services.filter { $0.quantity > 0 }.reduce(0) { total, service in
            total + (cartMinutes(service) ?? 0) * service.quantity
        }
        let loadAvailability: ((String) async throws -> [String: [String]])? = (gatewayEnabled || localCheckoutRequested) ? { day in
            guard let date = ProntoScheduleCalendar.dateString(for: day) else {
                throw URLError(.badURL)
            }
            let result = try await gatewayAvailability(date: date, minutes: duration)
            let slots = result.starts.compactMap(ProntoScheduleCalendar.slotLabel)
            return Dictionary(grouping: slots, by: \.period).mapValues { $0.map(\.label) }
        } : nil
        return GeometryReader { proxy in
            ZStack(alignment: .bottom) {
                Button { showCartSchedule = false } label: { Color.black.opacity(0.71) }
                    .buttonStyle(.plain).accessibilityLabel("Dismiss schedule picker")
                CartSchedulePicker(savedDay: cartScheduleDay, savedTime: cartScheduleSlot, loadAvailability: loadAvailability) { day, time in
                    cartScheduleDay = day
                    cartScheduleSlot = time
                    cartScheduleSurcharge = !gatewayEnabled && time == "10:30 am" ? 10 : 0
                    cartMode = "Scheduled"
                    recurringBooking = false
                    showCartSchedule = false
                } onDismiss: {
                    showCartSchedule = false
                }
                .frame(height: proxy.size.height * 0.65)
                .clipShape(UnevenRoundedRectangle(topLeadingRadius: 24, topTrailingRadius: 24))
                .accessibilityAddTraits(.isModal)
            }
        }.ignoresSafeArea()
    }

    private var cartSchedulePreview: some View {
        cartPage.onAppear {
            showCartSchedule = true
        }
    }

    private func cartMinutes(_ service: Service) -> Int? {
        switch service.id {
        case 0: bundleMinutes
        case 1: detailDuration
        case 2: otherServiceDurations[2] ?? 60
        case 21, 22: otherServiceDurations[service.id] ?? 30
        case 20: otherServiceDurations[20] ?? 30
        case 3...19:
            otherServiceDurations[service.id] ?? (service.id == 7 ? 60 : [13, 14].contains(service.id) ? 180 : 30)
        default: nil
        }
    }

    private func changeCartDuration(_ service: Service, direction: Int) {
        guard let minutes = cartMinutes(service) else {
            adjust(service, direction)
            return
        }
        let options = service.id == 20
            ? hourlyDurationOptions(for: service.id)
            : serviceDetail(for: service).durations
        guard let index = options.firstIndex(where: { $0.minutes == minutes }) else { return }
        let nextIndex = index + direction
        guard nextIndex < options.count else { return }
        if nextIndex < 0 {
            adjust(service, -1)
            if service.quantity == 1 {
                cartPrices[service.id] = nil
                otherServiceDurations[service.id] = nil
                if service.id == 0 { bundleMinutes = 90 }
                if service.id == 1 { detailDuration = 30 }
            }
            return
        }
        let option = options[nextIndex]
        let updatedMinutes = option.minutes
        switch service.id {
        case 0:
            bundleMinutes = updatedMinutes
        case 1:
            detailDuration = updatedMinutes
        case 2...22:
            otherServiceDurations[service.id] = updatedMinutes
        default: break
        }
        cartPrices[service.id] = localPrice(service.id, minutes: updatedMinutes, fallback: option.price)
    }

    private func quantityControl(_ service: Service, review: Bool = false) -> some View {
        let minutes = cartMinutes(service)
        return HStack(spacing: 2) {
            Button { changeCartDuration(service, direction: -1) } label: {
                Image(systemName: "minus").frame(width: 24, height: 40)
            }.accessibilityLabel("Decrease \(service.name)")
            VStack(spacing: 2) {
                Text((minutes ?? service.quantity).formatted()).font(.system(size: review ? 16 : 14, weight: .bold))
                    .foregroundStyle(review ? ProntoStyle.brandBlue : ProntoStyle.ink)
                if minutes != nil && !review { Text("mins").font(.system(size: 10, weight: .medium)).foregroundStyle(ProntoStyle.muted) }
            }.frame(maxWidth: .infinity)
            Button { changeCartDuration(service, direction: 1) } label: {
                Image(systemName: "plus").frame(width: 24, height: 40)
            }.accessibilityLabel("Increase \(service.name)")
        }
        .buttonStyle(.plain).font(.system(size: 14, weight: .medium)).foregroundStyle(ProntoStyle.brandBlue)
        .padding(.horizontal, 3).frame(width: review ? 104 : 90, height: review ? 44 : 41)
        .background(ProntoStyle.brandWash, in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(ProntoStyle.brandBlue.opacity(0.46)))
        .overlay(alignment: .bottom) {
            if review && minutes != nil {
                Text("Minutes").font(ProntoType.font(9)).foregroundStyle(ProntoStyle.serviceLabel)
                    .padding(.horizontal, 3).background(.white).offset(y: 6)
                    .allowsHitTesting(false)
            }
        }
    }

    private func hourlyPrice(_ minutes: Int) -> Int {
        switch minutes {
        case 30: 59
        case 60: 99
        case 90: 149
        case 120: 199
        case 150: 249
        default: 299
        }
    }
    private func cartServiceRow(_ service: Service) -> some View {
        let originalPrice = catalogOldPrice(service)
        return HStack(spacing: 10) {
            serviceIcon(service, size: 52)
            Text(service.name).font(.system(size: 14, weight: .medium)).foregroundStyle(ProntoStyle.ink).lineLimit(2).frame(maxWidth: .infinity, alignment: .leading)
            cartPrice("₹\(cartLinePrice(service))", previous: originalPrice.map { "₹\($0)" })
            quantityControl(service)
        }.padding(13)
    }

    private func selectTip(_ amount: Int?, custom: Bool = false) {
        selectedTip = amount
        customTipAmount = custom ? amount : nil
        if preferredTip > 0 {
            preferredTip = amount ?? 0
            preferredTipIsCustom = custom
        }
    }

    private func tipButton(_ amount: Int?, artwork: String? = nil, popular: Bool = false) -> some View {
        let title = amount.map { demoAmount($0 * 100) } ?? "Other"
        let selected = amount == nil ? customTipAmount != nil : customTipAmount == nil && selectedTip == amount
        return Button {
            if let amount {
                selectTip(amount)
            } else {
                customTipDraft = customTipAmount.map(String.init) ?? ""
                showCustomTip = true
            }
        } label: {
            VStack(spacing: 0) {
                HStack(spacing: 3) {
                    if let artwork {
                        Image(artwork).resizable().scaledToFit()
                            .frame(width: 20, height: 20).accessibilityHidden(true)
                    }
                    Text(title).font(ProntoType.font(13, .semibold))
                        .foregroundStyle(selected ? ProntoStyle.brandBlue : ProntoStyle.ink)
                }
                    .frame(maxWidth: .infinity).frame(height: 40)
                    .background(.white, in: RoundedRectangle(cornerRadius: 13))
                    .overlay(RoundedRectangle(cornerRadius: 13)
                        .strokeBorder(selected ? ProntoStyle.brandBlue : Color.black.opacity(0.08)))
                if popular {
                    Text("POPULAR").font(ProntoType.font(9, .bold))
                        .tracking(1).foregroundStyle(Color(red: 0.1, green: 0.58, blue: 0.79))
                        .frame(height: 15)
                }
            }
            .background(popular ? Color(red: 0.90, green: 0.96, blue: 0.99) : .clear,
                        in: RoundedRectangle(cornerRadius: 13))
        }.accessibilityLabel(title)
    }
    private func billRow(_ label: String, _ value: String, bold: Bool = false) -> some View { HStack { Text(label); Spacer(); Text(value) }.font(.system(size: 14, weight: bold ? .bold : .regular)).padding(.vertical, 5) }

    private var profilePage: some View {
        NavigationStack(path: $profilePath) {
            profileOverview
                .navigationDestination(for: Route.self) { destination in
                    profileDestination(destination).toolbar(.hidden, for: .navigationBar)
                }
                .toolbar(.hidden, for: .navigationBar)
        }
        .onDisappear { profilePath = [] }
        .tint(ProntoStyle.ink)
    }

    @ViewBuilder private func profileDestination(_ destination: Route) -> some View {
        switch destination {
        case .profileDetails: profileDetailsPage
        case .support: helpPage
        case .helpTopic: helpTopicPage
        case .supportChat: supportChatPage()
        case .legal: legalPage
        case .webPage: webPage
        case .pass: passPage
        case .location: savedAddressesPage { closeProfileDestination() }
        default: EmptyView()
        }
    }

    private func openProfileDestination(_ destination: Route) {
        if route == .profile {
            profilePath.append(destination)
        } else {
            route = destination
        }
    }

    private func closeProfileDestination(fallback: Route? = nil) {
        if route == .profile {
            if !profilePath.isEmpty { profilePath.removeLast() }
        } else {
            route = fallback
        }
    }

    private var profileOverview: some View {
        let profile = savedProfile
        return ScrollView(showsIndicators: false) {
            VStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 30) {
                        Button { profilePath = []; route = nil } label: {
                            Image(systemName: "arrow.left").font(.system(size: 19, weight: .medium))
                        }.accessibilityLabel("Back")
                        Text("Profile").font(ProntoType.font(17.5, .bold))
                        Spacer()
                    }.padding(.horizontal, 38).padding(.top, 92)
                    HStack(spacing: 17) {
                        Image("SevamCapturedProfileAvatar").interpolation(.high).resizable().frame(width: 80, height: 80)
                            .clipShape(Circle()).accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 8) {
                            Text(profile.displayName)
                                .font(ProntoType.font(26, .bold)).lineLimit(1).minimumScaleFactor(0.7)
                            Text(profile.mobile.isEmpty ? "+91 ••••••••••" : "+91 \(profile.mobile)")
                                .font(ProntoType.font(13, .medium)).foregroundStyle(.white.opacity(0.55))
                                .lineLimit(1).minimumScaleFactor(0.8)
                            Button { openProfileDestination(.profileDetails) } label: {
                                HStack(spacing: 8) {
                                    Text("Edit profile")
                                    Image(systemName: "chevron.right").font(.system(size: 10, weight: .bold))
                                }.font(ProntoType.font(13.5, .medium)).foregroundStyle(Color(red: 0.67, green: 0.82, blue: 1))
                            }
                        }
                        Spacer(minLength: 0)
                    }.padding(.horizontal, 22).padding(.top, 35)
                    Spacer(minLength: 0)
                }
                .frame(height: 265).foregroundStyle(.white)
                .background(Color(red: 0.07, green: 0.15, blue: 0.34))
                VStack(spacing: 0) {
                    Button { openProfileDestination(.pass) } label: {
                        HStack(spacing: 8) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("SEVAM PASS").font(ProntoType.font(9, .bold)).tracking(1.4)
                                Text("Get 3 visits for ₹237 only").font(ProntoType.font(14, .bold))
                            }
                            Spacer(minLength: 0)
                            Image("SevamCapturedPassHero").resizable().scaledToFit()
                                .frame(width: 94, height: 58)
                                .accessibilityHidden(true)
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .frame(minHeight: 66)
                        .background(ProntoStyle.brandNavy, in: RoundedRectangle(cornerRadius: 13))
                        .accessibilityLabel("Sevam Pass. Get 3 visits for ₹237 only.")
                    }.buttonStyle(.plain).padding(.top, 17)
                    HStack(spacing: 11) {
                        profileTile("My\nBookings", "CapturedProfileBookings") {
                            bookingsReturnToProfile = true; route = nil; tab = 1
                        }
                        profileTile("Sevam\nMoney", "CapturedProfileMoney") { route = nil; walletFromShortcut = true; tab = 2 }
                        profileTile("Help &\nSupport", "CapturedProfileSupport") { openProfileDestination(.support) }
                    }.padding(.top, 17).padding(.bottom, 14)
                    VStack(spacing: 0) {
                        profileRow("Saved addresses", "CapturedProfileAddresses") { openProfileDestination(.location) }
                        Divider()
                        profileRow("About us", "CapturedProfileAbout") {
                            webPageTitle = "About us"
                            openProfileDestination(.webPage)
                        }
                        Divider()
                        profileRow("Legal & Privacy", "CapturedProfileLegal") { openProfileDestination(.legal) }
                        Divider()
                        profileRow("Log out", "CapturedProfileLogout") {
                            if let gateway = liveGateway {
                                Task {
                                    await gateway.signOut()
                                    pendingGatewayCheckout = ""
                                    UserDefaults.standard.removeObject(forKey: "sevam.gatewayCheckoutAttempt")
                                    liveBookings = []
                                    closeProfileDestination(fallback: nil)
                                }
                            } else {
                                localNotice = LocalNotice(title: "Sign out", message: "Sign out is unavailable in demo mode.")
                            }
                        }
                    }.background(.white, in: RoundedRectangle(cornerRadius: 18))
                    Text("APP VERSION: \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "") (\(Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? ""))").font(ProntoType.font(10.8, .medium))
                        .foregroundStyle(Color(red: 0.43, green: 0.47, blue: 0.54)).padding(.top, 32).padding(.bottom, 50)
                }.padding(.horizontal, 17)
            }
        }.background(ProntoStyle.canvas).ignoresSafeArea(edges: .top)
            .alert(item: $localNotice) { notice in
                Alert(title: Text(notice.title), message: Text(notice.message), dismissButton: .default(Text("OK")))
            }
    }

    private func profileTile(_ title: String, _ artwork: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 16) {
                Image(artwork).interpolation(.high).resizable().scaledToFit().frame(width: 27, height: 27).accessibilityHidden(true)
                Text(title).font(ProntoType.font(13.8, .medium)).multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }.padding(13).frame(maxWidth: .infinity, alignment: .leading).frame(height: 100)
                .background(.white, in: RoundedRectangle(cornerRadius: 18))
                .overlay(alignment: .topTrailing) {
                    if artwork == "CapturedProfileMoney" {
                        Text("₹0").font(.system(size: 12, weight: .bold)).foregroundStyle(ProntoStyle.brandBlue)
                            .padding(.horizontal, 7).padding(.vertical, 3).background(ProntoStyle.brandWash, in: Capsule())
                            .padding(12)
                    }
                }
        }.buttonStyle(.plain).foregroundStyle(ProntoStyle.ink)
            .accessibilityIdentifier("profile-tile-\(artwork)")
    }

    private func profileRow(_ title: String, _ artwork: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 22) {
                Image(artwork).interpolation(.high).resizable().scaledToFit().frame(width: 20, height: 20).accessibilityHidden(true)
                Text(title).font(ProntoType.font(14.5))
                Spacer()
                Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold))
            }.padding(.horizontal, 24).frame(height: 61)
        }.buttonStyle(.plain).foregroundStyle(ProntoStyle.ink)
    }

    private var profileDetailsPage: some View {
        VStack(spacing: 0) {
            HStack(spacing: 28) { Button { closeProfileDestination(fallback: .profile) } label: { Image(systemName: "arrow.left").font(.system(size: 18, weight: .semibold)) }.accessibilityLabel("Back"); Text("Profile details").font(.system(size: 20, weight: .bold)); Spacer() }.padding(.horizontal, 36).padding(.top, 92).padding(.bottom, 34).background(.white)
            ScrollView(showsIndicators: false) {
                VStack(spacing: 0) {
                    VStack(spacing: 18) {
                        Image("CapturedProfileEditAvatar").interpolation(.high).resizable().scaledToFit().frame(width: 165, height: 165)
                            .padding(.top, 12).padding(.bottom, 8).accessibilityHidden(true)
                        profileInput("First Name", text: $profileDraft.firstName)
                        profileInput("Last Name", text: $profileDraft.lastName)
                        profileInput("Mobile", text: $profileDraft.mobile, keyboard: .phonePad)
                        profileInput("Email", text: $profileDraft.email, keyboard: .emailAddress)
                    }.padding(16).padding(.bottom, 12).background(.white, in: RoundedRectangle(cornerRadius: 22)).padding(.horizontal, 16).padding(.top, 16)
                }.frame(maxWidth: .infinity).padding(.bottom, 24)
            }.background(ProntoStyle.canvas)
            Button {
                do {
                    profileData = try JSONEncoder().encode(profileDraft)
                    showProfileUpdated = true
                } catch {
                    localNotice = LocalNotice(title: "Couldn’t save profile", message: "Please try again.")
                }
            } label: { Text("Update profile").font(.system(size: 17, weight: .bold)).foregroundStyle(.white).frame(maxWidth: .infinity).padding(.vertical, 17).background(ProntoStyle.brandBlue, in: RoundedRectangle(cornerRadius: 13)) }.padding(.horizontal, 20).padding(.vertical, 15).background(.white)
        }.background(.white).ignoresSafeArea(edges: .top)
            .onAppear { profileDraft = savedProfile }
            .alert("Profile updated", isPresented: $showProfileUpdated) { Button("OK", role: .cancel) {} }
            .alert(item: $localNotice) { notice in
                Alert(title: Text(notice.title), message: Text(notice.message), dismissButton: .default(Text("OK")))
            }
    }

    private var legalPage: some View {
        VStack(spacing: 0) {
            HStack(spacing: 20) { Button { closeProfileDestination(fallback: .profile) } label: { Image(systemName: "arrow.left").font(.system(size: 18, weight: .semibold)) }; Text("Legal & Privacy").font(.system(size: 20, weight: .bold)); Spacer() }.foregroundStyle(.white).padding(.horizontal, 22).padding(.top, 79).padding(.bottom, 18).background(Color(red: 0.07, green: 0.15, blue: 0.34))
            VStack(spacing: 0) {
                legalRow("Terms of services", "CapturedLegalTerms") { webPageTitle = "Terms of services"; openProfileDestination(.webPage) }
                Divider()
                legalRow("Privacy policy", "CapturedLegalPrivacy") { webPageTitle = "Privacy policy"; openProfileDestination(.webPage) }
                Divider()
                legalRow("Request account deletion", "CapturedLegalDelete") { showDeleteAccountNotice = true }
            }.background(.white, in: RoundedRectangle(cornerRadius: 20)).padding(.horizontal, 13).padding(.top, 13)
            Spacer()
        }.background(ProntoStyle.canvas).ignoresSafeArea(edges: .top).alert("Request account deletion", isPresented: $showDeleteAccountNotice) { Button("OK", role: .cancel) {} } message: { Text("Account deletion is unavailable in this local recreation.") }
    }

    private func legalRow(_ title: String, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { HStack(spacing: 20) { Image(symbol).interpolation(.high).resizable().scaledToFit().frame(width: 20, height: 20).accessibilityHidden(true); Text(title).font(.system(size: 15, weight: .medium)).foregroundStyle(ProntoStyle.ink); Spacer(); Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(.gray) }.padding(.horizontal, 26).frame(height: 61) }.buttonStyle(.plain)
    }

    private var webPage: some View {
        VStack(spacing: 0) {
            HStack { Button { closeProfileDestination(fallback: .legal) } label: { Image(systemName: "arrow.left").font(.system(size: 18, weight: .semibold)) }; Text(webPageTitle).font(.system(size: 19, weight: .bold)); Spacer() }.padding(.horizontal, 22).padding(.top, 58).padding(.bottom, 15).background(.white)
            SevamInformationPage(title: webPageTitle).background(.white)
        }.background(.white).ignoresSafeArea(edges: .top)
    }

    private var contactPage: some View {
        VStack(spacing: 0) {
            HStack { Button { cartSheet = nil } label: { Image(systemName: "arrow.left").font(.system(size: 18, weight: .semibold)) }; Text("Your contact").font(.system(size: 20, weight: .bold)); Spacer() }.padding(.horizontal, 22).padding(.top, 58).padding(.bottom, 20)
            VStack(alignment: .leading, spacing: 12) { Text("Mobile number").font(.system(size: 15, weight: .semibold)); TextField("Enter mobile number", text: $contactNumber).keyboardType(.phonePad).padding(15).background(ProntoStyle.canvas, in: RoundedRectangle(cornerRadius: 13)) }.padding(20).background(.white, in: RoundedRectangle(cornerRadius: 20)).padding(18)
            Spacer()
            Button { savedContactNumber = contactNumber; cartSheet = nil } label: { Text("Update").font(.system(size: 16, weight: .bold)).foregroundStyle(.white).frame(maxWidth: .infinity).padding(.vertical, 16).background(ProntoStyle.brandBlue, in: RoundedRectangle(cornerRadius: 13)) }.padding(20)
        }.background(ProntoStyle.canvas).ignoresSafeArea(edges: .top)
    }

    private func profileInput(_ title: String, text: Binding<String>, keyboard: UIKeyboardType = .default) -> some View {
        TextField(title, text: text)
            .font(.system(size: 15, weight: .medium)).keyboardType(keyboard)
            .textInputAutocapitalization(keyboard == .emailAddress ? .never : .words)
            .autocorrectionDisabled()
            .padding(.horizontal, 13).frame(height: 49)
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.black.opacity(0.16)))
            .overlay(alignment: .topLeading) {
                Text(title).font(.system(size: 14, weight: .medium))
                    .padding(.horizontal, 5).background(.white).offset(x: 11, y: -8)
            }
            .foregroundStyle(ProntoStyle.ink)
            .accessibilityLabel(title)
    }

    private var helpPage: some View {
        VStack(spacing: 0) {
            HStack { Button { closeProfileDestination(fallback: .profile) } label: { Image(systemName: "arrow.left").font(.system(size: 18, weight: .medium)) }.accessibilityLabel("Back"); Text("Help & support").font(.system(size: 20, weight: .bold)); Spacer() }.padding(.horizontal, 22).padding(.top, 58).padding(.bottom, 18)
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 7) { Text("My refunds").font(.system(size: 19, weight: .bold)); Text("You don’t have any refunds").font(.system(size: 14)).foregroundStyle(Color(red: 0.43, green: 0.47, blue: 0.57)) }.frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 24)
                    Rectangle().fill(ProntoStyle.canvas).frame(height: 5).padding(.horizontal, -22)
                    Text("Browse all help topics").font(.system(size: 19, weight: .bold)).padding(.top, 5)
                    helpCategoryCard("Booking", "Manage bookings, cancellations, and schedules")
                    helpCategoryCard("Account", "Profile, login, and account settings")
                    helpCategoryCard("Payments", "Billing, refunds, and transactions")
                    helpCategoryCard("Service quality", "Feedback, issues, and service standards")
                    helpCategoryCard("Safety", "Security and safety-related concerns")
                }.padding(.horizontal, 22)
            }
            VStack(alignment: .leading, spacing: 11) { Text("Reach out to customer support").font(.system(size: 14)).foregroundStyle(.gray); Button { showHelpChat = true } label: { Text("Chat with us").font(.system(size: 16, weight: .bold)).foregroundStyle(.white).frame(maxWidth: .infinity).padding(.vertical, 16).background(ProntoStyle.brandBlue, in: RoundedRectangle(cornerRadius: 12)) } }.padding(.horizontal, 22).padding(.top, 12).padding(.bottom, 24).background(.white)
        }.background(.white).ignoresSafeArea(edges: .top).fullScreenCover(isPresented: $showHelpChat) { supportChatPage(onClose: { showHelpChat = false }) }
    }

    private func supportChatPage(onClose: (() -> Void)? = nil) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Button { if let onClose { onClose() } else { closeProfileDestination() } } label: { Image(systemName: "chevron.down").font(.system(size: 19, weight: .medium)).foregroundStyle(Color(red: 0.25, green: 0.29, blue: 0.35)) }
                VStack(alignment: .leading, spacing: 2) {
                    Text("Sevam Support").font(.system(size: 15, weight: .semibold)).foregroundStyle(Color(red: 0.16, green: 0.20, blue: 0.27))
                    Text("Your personal virtual assistant").font(.system(size: 13)).foregroundStyle(Color(red: 0.48, green: 0.51, blue: 0.57))
                }
                Spacer()
                Menu {
                    if supportConversationOpen {
                        Button("Close conversation") {
                            supportConversationOpen = false
                            supportComposerFocused = false
                            supportDraft = ""
                        }
                    } else {
                        Button("Start new conversation") {
                            supportMessages = [SupportChatMessage(text: "This is a local help preview. Messages stay on this device and cannot reach live support. What would you like help with?", isUser: false, time: currentSupportTime)]
                            supportDraft = ""
                            supportConversationOpen = true
                        }
                    }
                } label: {
                    Image(systemName: "ellipsis").font(.system(size: 20, weight: .bold))
                        .foregroundStyle(Color(red: 0.25, green: 0.29, blue: 0.35))
                }.accessibilityLabel("Support options")
            }.padding(.horizontal, 20).padding(.top, 56).padding(.bottom, 12).background(.white)
            Rectangle().fill(Color.black.opacity(0.07)).frame(height: 1)
            ScrollViewReader { proxy in
            ScrollView(showsIndicators: false) {
                VStack(spacing: 12) {
                    Text("Today").font(.system(size: 13, weight: .medium)).foregroundStyle(Color(red: 0.52, green: 0.55, blue: 0.60)).padding(.top, 9).padding(.bottom, 2)
                    supportBubble("Hi! Welcome to Sevam - your instant home help, sorted! 🏠 I’m Pihu, your virtual assistant.", time: supportTime, width: 260)
                    supportBubble("How can I help you today?", time: supportTime, width: 220)
                    ForEach(supportMessages) { message in
                        if message.isUser {
                            VStack(alignment: .trailing, spacing: 4) {
                                Text(message.text).font(.system(size: 15)).foregroundStyle(ProntoStyle.ink)
                                Text(message.time).font(.system(size: 11)).foregroundStyle(ProntoStyle.muted)
                            }
                            .padding(13)
                            .frame(maxWidth: 260, alignment: .trailing)
                            .background(ProntoStyle.canvas, in: RoundedRectangle(cornerRadius: 12))
                            .frame(maxWidth: .infinity, alignment: .trailing)
                            .padding(.horizontal, 18)
                        } else {
                            supportBubble(message.text, time: message.time, width: 260)
                        }
                    }
                    if !supportConversationOpen {
                    HStack(spacing: 5) {
                        Text("✅").font(.system(size: 13))
                        Text("This conversation has been closed").font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Color(red: 0.42, green: 0.36, blue: 0.18))
                    }
                    .frame(maxWidth: .infinity, minHeight: 40)
                    .padding(.horizontal, 12)
                    .background(Color(red: 1.0, green: 0.97, blue: 0.85), in: RoundedRectangle(cornerRadius: 13))
                    .padding(.horizontal, 12)
                    }
                    Color.clear.frame(height: 1).id("support-bottom")
                }.padding(.bottom, 12)
            }.frame(maxWidth: .infinity, maxHeight: .infinity).background(.white)
            .onChange(of: supportMessages.count) { _, _ in
                withAnimation { proxy.scrollTo("support-bottom", anchor: .bottom) }
            }
            }
            VStack(spacing: 18) {
                HStack(spacing: 8) {
                    TextField("Type your message here...", text: $supportDraft)
                        .font(.system(size: 15)).focused($supportComposerFocused)
                        .disabled(!supportConversationOpen)
                        .submitLabel(.send).onSubmit { sendSupportMessage() }
                        .padding(.horizontal, 14).frame(height: 42).background(.white, in: Capsule())
                    Button { sendSupportMessage() } label: {
                        Image(systemName: "paperplane.fill").font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(.white).frame(width: 42, height: 42)
                            .background(supportConversationOpen && !supportDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? ProntoStyle.brandBlue : Color(red: 0.56, green: 0.59, blue: 0.66), in: Circle())
                    }.disabled(!supportConversationOpen || supportDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        .accessibilityLabel("Send message")
                }.padding(.horizontal, 14).padding(.top, 12)
                HStack(spacing: 6) { Text("n").font(.system(size: 12, weight: .black)).foregroundStyle(.white).frame(width: 16, height: 16).background(.black, in: RoundedRectangle(cornerRadius: 2)); Text("powered by nugget").font(.system(size: 12, weight: .medium)).foregroundStyle(Color(red: 0.49, green: 0.52, blue: 0.58)) }.padding(.bottom, 25)
            }.background(Color(red: 0.95, green: 0.95, blue: 0.97))
        }.background(.white).ignoresSafeArea(edges: .top)
    }

    private var currentSupportTime: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_IN")
        formatter.timeZone = ProntoScheduleCalendar.india.timeZone
        formatter.dateFormat = "h:mm a"
        return formatter.string(from: .now)
    }

    private func sendSupportMessage() {
        let message = supportDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard supportConversationOpen, !message.isEmpty else { return }
        supportMessages.append(SupportChatMessage(text: message, isUser: true, time: currentSupportTime))
        supportDraft = ""
        let query = message.lowercased()
        let reply: String
        if query.contains("cancel") || query.contains("reschedule") {
            reply = "Open Bookings and select your demo booking. You can cancel an upcoming local booking from its details."
        } else if query.contains("address") || query.contains("location") {
            reply = "Open Profile, then Saved addresses to add or edit an address on this device."
        } else if query.contains("price") || query.contains("cost") {
            reply = "Select a service and duration to see its example price. The cart shows the local estimate before checkout."
        } else {
            reply = "Live support is not connected in this build. You can browse Help & support for booking, account, payment, service quality and safety topics."
        }
        supportMessages.append(SupportChatMessage(text: reply, isUser: false, time: currentSupportTime))
    }

    private var supportTime: String {
        "6:11 PM"
    }

    private func supportBubble(_ message: String, time: String, width: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Pihu").font(.system(size: 13, weight: .bold)).foregroundStyle(Color(red: 0.10, green: 0.27, blue: 0.59))
            Text(message).font(.system(size: 15)).foregroundStyle(Color(red: 0.10, green: 0.12, blue: 0.14)).fixedSize(horizontal: false, vertical: true)
            Text(time).font(.system(size: 11, weight: .medium)).foregroundStyle(Color(red: 0.40, green: 0.45, blue: 0.49)).frame(maxWidth: .infinity, alignment: .trailing)
        }.padding(.horizontal, 13).padding(.vertical, 10).frame(width: width, alignment: .leading).background(Color(red: 0.89, green: 0.94, blue: 1), in: RoundedRectangle(cornerRadius: 12)).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 18)
    }

    private func helpCategoryCard(_ title: String, _ subtitle: String) -> some View {
        Button { helpCategory = title; expandedHelpQuestions = []; openProfileDestination(.helpTopic) } label: {
            HStack { VStack(alignment: .leading, spacing: 4) { Text(title).font(.system(size: 15, weight: .semibold)).foregroundStyle(ProntoStyle.ink); Text(subtitle).font(.system(size: 13)).foregroundStyle(Color(red: 0.60, green: 0.64, blue: 0.72)).lineLimit(1) }; Spacer(); Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(.gray) }.padding(.horizontal, 16).padding(.vertical, 17).background(.white, in: RoundedRectangle(cornerRadius: 17)).overlay(RoundedRectangle(cornerRadius: 17).stroke(Color.black.opacity(0.08)))
        }.buttonStyle(.plain)
    }

    private var helpTopicPage: some View {
        let questions: [String] = helpQuestions[helpCategory] ?? []
        return VStack(spacing: 0) {
            HStack { Button { closeProfileDestination(fallback: .support) } label: { Image(systemName: "arrow.left").font(.system(size: 18, weight: .medium)) }.accessibilityLabel("Back"); Text(helpCategory).font(.system(size: 20, weight: .bold)); Spacer() }.padding(.horizontal, 22).padding(.top, 58).padding(.bottom, 18)
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Help related to \(helpCategory.lowercased())").font(.system(size: 21, weight: .bold)).padding(.bottom, 5)
                    ForEach(questions, id: \.self) { question in
                        VStack(alignment: .leading, spacing: 0) {
                            Button { if expandedHelpQuestions.contains(question) { expandedHelpQuestions.remove(question) } else { expandedHelpQuestions.insert(question) } } label: { HStack(alignment: .center) { Text(question).font(.system(size: 14.5, weight: .semibold)).multilineTextAlignment(.leading); Spacer(); Image(systemName: expandedHelpQuestions.contains(question) ? "minus" : "plus").font(.system(size: 18, weight: .medium)) }.foregroundStyle(ProntoStyle.ink).padding(16) }
                            if expandedHelpQuestions.contains(question) { Text(helpAnswer(for: question)).font(.system(size: 14)).foregroundStyle(Color(red: 0.37, green: 0.40, blue: 0.48)).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 16).padding(.bottom, 17) }
                        }.background(Color(red: 246.0 / 255, green: 247.0 / 255, blue: 252.0 / 255), in: RoundedRectangle(cornerRadius: 20))
                    }
                    Button { showHelpChat = true } label: {
                        HStack(spacing: 13) {
                            Image("SevamCapturedHelpAnswer").resizable().scaledToFit()
                                .frame(width: 49, height: 49).clipShape(RoundedRectangle(cornerRadius: 12))
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Can’t find your answer?").font(.system(size: 15, weight: .bold)).foregroundStyle(ProntoStyle.ink)
                                Text("Our support team is here to help").font(.system(size: 13)).foregroundStyle(.gray)
                            }
                            Spacer(minLength: 0)
                            Image(systemName: "arrow.right").font(.system(size: 14, weight: .bold))
                                .foregroundStyle(.white).frame(width: 34, height: 34)
                                .background(ProntoStyle.brandBlue, in: Circle())
                        }
                        .padding(13)
                        .background(Color(red: 0.95, green: 0.97, blue: 1), in: RoundedRectangle(cornerRadius: 17))
                        .overlay(RoundedRectangle(cornerRadius: 17).stroke(ProntoStyle.brandBlue.opacity(0.55)))
                    }.buttonStyle(.plain).padding(.top, 6)
                }.padding(.horizontal, 20).padding(.top, 18)
            }
            Spacer(minLength: 0)
        }.background(.white).ignoresSafeArea(edges: .top).fullScreenCover(isPresented: $showHelpChat) { supportChatPage(onClose: { showHelpChat = false }) }
    }

    private var helpQuestions: [String: [String]] {
        [
            "Booking": ["Can I book a recurring service?", "Do I need to provide all the cleaning equipment?", "How do I reschedule or cancel a booking?", "What if there is a service issue?", "How is service price calculated?"],
            "Account": ["How do I update a saved address?", "How do I add a new address?", "How do I contact support?"],
            "Payments": ["My payment failed but the money left my account", "How do I use a coupon or offer?", "Will I get a refund if I cancel?"],
            "Service quality": ["Is there a damage policy for service?", "How do I rate my partner?"],
            "Safety": ["How can I trust your service?", "Are Sevam partners verified?", "What does Sevam actually share with partners about me?", "I feel unsafe during a booking - what do I do?"]
        ]
    }

    private func helpAnswer(for question: String) -> String {
        if question == "Can I book a recurring service?" { return "Yes! You can opt for recurring services by selecting 'Recurring Booking' on your home screen. You can choose the service to recur daily, weekly or customized to a schedule of your choice." }
        if question == "My payment failed but the money left my account" { return "Usually a timing gap between your bank and our system — the amount almost always comes back on its own within 5–7 business days. If it’s been longer and the booking never went through, contact support with your transaction reference." }
        if question == "Do I need to provide all the cleaning equipment?" { return "Yes, our professionals will be using your cleaning materials. Please keep the basics like a broom, map and detergent handy" }
        if question == "How do I reschedule or cancel a booking?" { return "Find the booking you want to move, tap \"Manage booking,\" then \"Reschedule.\" Pick your new slot and you’re done. Free if you do it more than 6 hours before the original start time.\n\nTo cancel your booking, open the booking and tap \"Cancel booking.\" Cancel more than 6 hours out and you’ll get a full refund, no back and forth needed. Cancel within 6 hours and a fee may apply - it’ll always be shown before you confirm so you can decide. If your partner is already on their way, message us so we can let them know in time." }
        if question == "What if there is a service issue?" { return "If the service is not delivered or does not meet basic expectations :\nReport to us within 24 hours and we will review and offer a re-service, credit or refund where applicable. We do not charge for services that are not rendered." }
        if question == "How is service price calculated?" { return "Sevam pricing works in real time, not on a fixed rate card. What you pay depends on:\nHow long you book for, Where you are and when you’re booking, What services are required by you, How many partners are available near you at that moment." }
        if question == "How do I update a saved address?" { return "You can find your saved addresses in the Profile section. Select the address and tap on edit to update your new address. Profile →\nHeads up: this won’t change the address on any bookings you’ve already confirmed. If you need to update an active booking’s location, reach out to us." }
        if question == "How do I add a new address?" { return "Open Saved addresses from your Profile and choose New address. Enable location access to find your current location, or search for the address." }
        return "Open your booking details or account settings to review the available options. If you need more help, contact our support team from this screen."
    }

    private var couponsPage: some View {
        VStack(spacing: 0) {
            HStack {
                Button { cartSheet = nil } label: {
                    Image(systemName: "arrow.left").font(.system(size: 18, weight: .semibold))
                }.accessibilityLabel("Back").accessibilityIdentifier("coupon-back")
                Text("Apply coupon").font(.system(size: 20, weight: .bold))
                Spacer()
            }.padding(.horizontal, 22).padding(.top, 58).padding(.bottom, 24)
            HStack(spacing: 10) { TextField("Type coupon code here", text: $couponCode).font(.system(size: 15)); Button("Apply") { showNoCouponNotice = true }.font(.system(size: 14, weight: .bold)).foregroundStyle(couponCode.isEmpty ? .gray : ProntoStyle.brandBlue).disabled(couponCode.isEmpty) }.padding(16).background(ProntoStyle.canvas, in: RoundedRectangle(cornerRadius: 14)).padding(.horizontal, 20)
            Text("Available coupons").font(.system(size: 17, weight: .bold)).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 22).padding(.top, 30)
            Spacer()
            VStack(spacing: 12) { Image(systemName: "ticket").font(.system(size: 42, weight: .light)).foregroundStyle(.gray.opacity(0.65)); Text("No coupons available").font(.system(size: 16, weight: .semibold)); Text("Currently there are no active coupons available for your order.").font(.system(size: 14)).foregroundStyle(.gray).multilineTextAlignment(.center) }.padding(.horizontal, 30)
            Spacer()
        }.background(.white).ignoresSafeArea(edges: .top).alert("No coupons available", isPresented: $showNoCouponNotice) { Button("OK", role: .cancel) {} } message: { Text("Currently there are no active coupons available for your order.") }
    }
    private func couponCard(_ code: String, _ detail: String, _ action: String, green: Bool) -> some View { HStack { VStack(alignment: .leading, spacing: 5) { Text(code).font(.system(size: 16, weight: .bold)); Text(detail).font(.system(size: 13)).foregroundStyle(.gray) }; Spacer(); Button(action) {}.font(.system(size: 13, weight: .bold)).foregroundStyle(ProntoStyle.brandBlue) }.padding(16).background(.white, in: RoundedRectangle(cornerRadius: 17)).overlay(RoundedRectangle(cornerRadius: 17).stroke(green ? ProntoStyle.brandBlue.opacity(0.28) : Color.black.opacity(0.06))) }
    private var cartScopeServices: [Service] {
        services.filter { $0.quantity > 0 }
    }

    private func scopeForCartService(_ service: Service) -> ServiceDetail {
        serviceDetail(for: service.id == 20 ? services.first { $0.id == 1 } ?? service : service)
    }

    private var cartScopeSummary: String {
        let scopes = cartScopeServices.map(scopeForCartService)
        let included = scopes.reduce(0) { $0 + $1.included.count }
        let excluded = scopes.reduce(0) { $0 + $1.excluded.count }
        return "\(included) inclusions, \(excluded) exclusions"
    }

    private var aboutPage: some View {
        let selected = cartScopeServices
        let displayed = selected.isEmpty ? Array(services.prefix(1)) : selected
        return ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Capsule().fill(Color.gray.opacity(0.35)).frame(width: 38, height: 5)
                    .frame(maxWidth: .infinity).padding(.top, 8).accessibilityHidden(true)
                Text("About your service").font(.system(size: 23, weight: .bold))
                Text("Our professionals will adhere to the following scope of your selected services")
                    .font(.system(size: 15)).foregroundStyle(.gray)
                ForEach(displayed) { service in
                    let scope = scopeForCartService(service)
                    VStack(alignment: .leading, spacing: 20) {
                        HStack {
                            serviceIcon(service, size: 54)
                            Text(service.name).font(.system(size: 15, weight: .semibold))
                                .accessibilityAddTraits(.isHeader)
                        }.padding(12).overlay(RoundedRectangle(cornerRadius: 12).stroke(.gray))
                        if !scope.included.isEmpty { scopeSection("Included in service", scope.included, included: true) }
                        if !scope.excluded.isEmpty { scopeSection("Excluded", scope.excluded, included: false) }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("cart-scope-\(service.id)")
                }
            }.padding(.horizontal, 24).padding(.bottom, 24)
        }.background(.white)
    }

    private func scopeSection(_ title: String, _ items: [String], included: Bool) -> some View { VStack(alignment: .leading, spacing: 16) { Text(title).font(.system(size: 16, weight: .bold)); ForEach(items, id: \.self) { item in HStack(alignment: .top, spacing: 12) { Image(systemName: included ? "checkmark" : "xmark").font(.system(size: 14, weight: .bold)).foregroundStyle(included ? ProntoStyle.brandBlue : .red).padding(.top, 3); Text(item).font(.system(size: 15)).foregroundStyle(.gray) } } }.padding(.top, 12) }

    @ViewBuilder private var locationOnboarding: some View {
        if onboardingManual {
            savedAddressesPage {
                onboardingManual = false
                locationSearch = ""
                pendingLocation = nil
            }
        } else {
        GeometryReader { geometry in
            VStack(alignment: .leading, spacing: 0) {
                    Spacer(minLength: 12).frame(height: max(12, geometry.size.height * 0.083))
                    Text("What’s your location?").font(ProntoType.font(26.6, .bold))
                        .foregroundStyle(.black)
                    Text("We need your location to show you our serviceable\nhubs.")
                        .font(ProntoType.font(14.65)).foregroundStyle(Color(white: 0.59))
                        .lineSpacing(1)
                        .lineLimit(2).minimumScaleFactor(0.85)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 9.5)
                    OnboardingCityArt()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .padding(.horizontal, -18)
                        .padding(.top, 10)
                        .accessibilityHidden(true)
                    Button { locationManager.request() } label: {
                        HStack(spacing: 10) {
                            ZStack {
                                Rectangle().frame(width: 18, height: 1.8)
                                Rectangle().frame(width: 1.8, height: 18)
                                Circle().frame(width: 14, height: 14)
                                Circle().fill(ProntoStyle.brandBlue).frame(width: 6, height: 6)
                            }.frame(width: 19, height: 19)
                            Text("Use current location").font(ProntoType.font(16.7, .bold))
                        }.foregroundStyle(.white).frame(maxWidth: .infinity).frame(height: 54)
                            .background(ProntoStyle.onboardingBlue, in: RoundedRectangle(cornerRadius: 12))
                    }.padding(.horizontal, 2)
                    Button { onboardingManual = true } label: {
                        Text("Enter location manually").font(ProntoType.font(16.6, .bold))
                            .foregroundStyle(ProntoStyle.onboardingBlue).frame(maxWidth: .infinity).frame(height: 62)
                    }.padding(.top, 3)
            }
            .padding(.horizontal, 18).padding(.bottom, -5)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(.white).foregroundStyle(ProntoStyle.ink)
        .onChange(of: locationManager.resolvedAddress) { _, address in
            if let address { completeLocation(address) }
        }
        .onChange(of: locationManager.denied) { _, denied in
            if denied { showLocationPermission = true }
        }
        .overlay { if showLocationPermission { locationPermissionOverlay } }
        }
    }

    private func completeLocation(_ address: String) {
        let isFirstLocation = !locationCompleted
        selectedAddress = address.trimmingCharacters(in: .whitespacesAndNewlines)
        locationCompleted = true
        onboardingManual = false
        showLocationPermission = false
        if isFirstLocation { showPassOffer = true }
        updateStatusBar()
    }

    private var locationPage: some View {
        savedAddressesPage { route = nil }
    }

    @ViewBuilder private func savedAddressesPage(onBack: @escaping () -> Void) -> some View {
        if let location = pendingLocation {
            confirmLocationPage(location, onBack: {
                pendingLocation = nil
                searchingMapLocation = false
                locationSearch = ""
            }, onConfirm: {
                pendingLocation = nil
                searchingMapLocation = false
                locationSearch = ""
                if onboardingManual && !locationCompleted {
                    completeLocation(location.fullAddress)
                } else if cartSheet == .location {
                    addressDetailsLocation = location
                    openAddressAfterSheet = true
                    cartSheet = nil
                } else {
                    var saved = savedLocations
                    if !saved.contains(location) { saved.append(location) }
                    savedLocationsData = (try? String(data: JSONEncoder().encode(saved), encoding: .utf8)) ?? "[]"
                    selectedAddress = location.fullAddress
                    onBack()
                }
            })
        } else {
        VStack(spacing: 0) {
            HStack(spacing: 22) {
                Button(action: onBack) { Image(systemName: "arrow.left").font(.system(size: 20, weight: .medium)) }
                    .accessibilityLabel("Back")
                Text("Saved addresses").font(.system(size: 18, weight: .bold))
                Spacer()
            }.padding(.horizontal, 20).padding(.top, 69).padding(.bottom, 18).background(.white)
            GeometryReader { geometry in
                ZStack(alignment: .top) {
                    VStack(spacing: 14) {
                        locationSearchField("Search for your location apartment")
                        if !locationSearch.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            locationResultList
                        } else {
                        Button { requestSavedLocation() } label: {
                            HStack(spacing: 16) {
                                Image("SevamCapturedAddressAdd").resizable().scaledToFit().frame(width: 23, height: 24).accessibilityHidden(true)
                                Text("New address").font(.system(size: 16, weight: .bold))
                                Spacer()
                                Image(systemName: "chevron.right").font(.system(size: 16)).foregroundStyle(ProntoStyle.brandBlue)
                            }.padding(.horizontal, 15).frame(height: 51)
                                .background(.white, in: RoundedRectangle(cornerRadius: 17))
                                .overlay(RoundedRectangle(cornerRadius: 17).strokeBorder(Color.black.opacity(0.07)))
                        }.buttonStyle(.plain)
                        Text("SAVED ADDRESSES").font(.system(size: 9, weight: .bold)).tracking(1.2)
                            .foregroundStyle(Color(red: 0.34, green: 0.38, blue: 0.45)).padding(.top, 13)
                        ForEach(detailedAddresses) { address in
                            Button {
                                selectedAddress = address.fullAddress
                                savedContactNumber = address.phone
                                onBack()
                            } label: {
                                VStack(alignment: .leading, spacing: 5) {
                                    Text(address.label).font(ProntoType.font(15, .semibold))
                                    Text(address.fullAddress).font(ProntoType.font(13))
                                        .foregroundStyle(ProntoStyle.muted)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(14).background(.white, in: RoundedRectangle(cornerRadius: 15))
                            }.buttonStyle(.plain)
                        }
                        if !savedLocations.isEmpty {
                            ForEach(savedLocations) { location in
                                Button { selectLocation(location) } label: { locationResultRow(location) }
                                    .buttonStyle(.plain)
                            }
                        }
                        }
                    }.padding(.horizontal, 13).padding(.top, 13)
                    if locationSearch.isEmpty && savedLocations.isEmpty && detailedAddresses.isEmpty {
                        Text("No saved addresses yet").font(.system(size: 14, weight: .medium)).foregroundStyle(Color(white: 0.58))
                            .position(x: geometry.size.width / 2, y: geometry.size.height * 0.60)
                    }
                }
            }
        }
        .foregroundStyle(ProntoStyle.ink).background(ProntoStyle.canvas).ignoresSafeArea(edges: .top)
        .overlay { if showLocationPermission { locationPermissionOverlay } }
        .task(id: locationSearch) { await searchLocations(locationSearch) }
        .onReceive(locationManager.$resolvedLocation) { location in
            guard requestingSavedLocation, let location else { return }
            requestingSavedLocation = false
            selectCurrentLocation(location)
        }
        }
    }

    private var savedLocations: [ProntoLocation] {
        (try? JSONDecoder().decode([ProntoLocation].self, from: Data(savedLocationsData.utf8))) ?? []
    }

    private var detailedAddresses: [ProntoAddressDetails] {
        (try? JSONDecoder().decode([ProntoAddressDetails].self, from: Data(addressDetailsData.utf8))) ?? []
    }

    private var currentAddressLocation: ProntoLocation {
        if let match = (savedLocations + ProntoLocation.cities).first(where: {
            selectedAddress.localizedCaseInsensitiveContains($0.title)
        }) { return match }
        return ProntoLocation.cities.first(where: { $0.title == "Gurugram" })!
    }

    private var addressDetailsPage: some View {
        AddressDetailsForm(location: addressDetailsLocation ?? currentAddressLocation,
            initialPhone: savedContactNumber, onBack: { showAddressDetails = false },
            onChangeLocation: {
                openLocationAfterAddress = true
                showAddressDetails = false
            },
            onSave: { address in
                var addresses = detailedAddresses
                addresses.append(address)
                if let data = try? JSONEncoder().encode(addresses),
                   let encoded = String(data: data, encoding: .utf8) {
                    addressDetailsData = encoded
                }
                selectedAddress = address.fullAddress
                savedContactNumber = address.phone
                showAddressDetails = false
            })
    }

    private func locationSearchField(_ placeholder: String) -> some View {
        HStack(spacing: 13) {
            Image("SevamCapturedAddressSearch").resizable().scaledToFit()
                .frame(width: 27, height: 28).accessibilityHidden(true)
            TextField(placeholder, text: $locationSearch)
                .font(.system(size: 15, weight: .medium))
                .autocorrectionDisabled()
                .focused($locationSearchFocused)
            if !locationSearch.isEmpty {
                Button { locationSearch = "" } label: {
                    Image(systemName: "delete.left").font(.system(size: 19, weight: .medium))
                        .foregroundStyle(ProntoStyle.ink)
                }.accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, 13).frame(height: 51)
        .background(.white, in: RoundedRectangle(cornerRadius: 17))
        .overlay(RoundedRectangle(cornerRadius: 17).strokeBorder(Color.black.opacity(0.07)))
    }

    private func locationResultRow(_ location: ProntoLocation) -> some View {
        HStack(spacing: 14) {
            LocationPinGlyph().stroke(ProntoStyle.ink, style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
                .frame(width: 16, height: 19)
                .frame(width: 47, height: 47)
                .background(ProntoStyle.canvas, in: RoundedRectangle(cornerRadius: 9))
            VStack(alignment: .leading, spacing: 3) {
                Text(location.title).font(.system(size: 16, weight: .bold)).foregroundStyle(ProntoStyle.ink)
                Text(location.subtitle).font(.system(size: 14, weight: .medium)).foregroundStyle(ProntoStyle.muted)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 13).padding(.vertical, 17).frame(maxWidth: .infinity, alignment: .leading)
        .background(.white, in: RoundedRectangle(cornerRadius: 17))
    }

    private var locationResultList: some View {
        ScrollView {
            LazyVStack(spacing: 9) {
                ForEach(locationResults) { location in
                    Button { selectLocation(location) } label: { locationResultRow(location) }
                        .buttonStyle(.plain)
                }
            }
        }
        .padding(.top, 15)
        .frame(maxHeight: .infinity)
    }

    @MainActor private func searchLocations(_ query: String) async {
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { locationResults = []; return }
        if gatewayEnabled {
            guard let gateway = liveGateway, query.count >= 2 else {
                locationResults = []
                return
            }
            do {
                try await Task.sleep(for: .milliseconds(300))
                let places = try await gateway.searchPlaces(query: query)
                guard !Task.isCancelled, locationSearch.trimmingCharacters(in: .whitespacesAndNewlines) == query else { return }
                locationResults = places.map {
                    ProntoLocation(title: $0.title, subtitle: $0.subtitle,
                                   latitude: $0.coordinate.latitude, longitude: $0.coordinate.longitude)
                }
            } catch {
                guard !Task.isCancelled, locationSearch.trimmingCharacters(in: .whitespacesAndNewlines) == query else { return }
                locationResults = []
            }
            return
        }
        let cities = ProntoLocation.cities.filter {
            query.count == 1 ? $0.title.lowercased().hasPrefix(query.lowercased()) : $0.title.localizedCaseInsensitiveContains(query)
        }
        locationResults = cities
        guard query.count >= 2 else { return }
        do {
            try await Task.sleep(for: .milliseconds(300))
            let request = MKLocalSearch.Request()
            request.naturalLanguageQuery = query
            request.region = MKCoordinateRegion(
                center: CLLocationCoordinate2D(latitude: 22.5, longitude: 79),
                span: MKCoordinateSpan(latitudeDelta: 30, longitudeDelta: 30)
            )
            let response = try await MKLocalSearch(request: request).start()
            guard !Task.isCancelled, locationSearch.trimmingCharacters(in: .whitespacesAndNewlines) == query else { return }
            var results = cities
            for item in response.mapItems {
                let placemark = item.placemark
                let title = item.name ?? placemark.name ?? query
                let subtitle = [placemark.locality, placemark.administrativeArea, placemark.country]
                    .compactMap { $0 }.filter { $0 != title }.joined(separator: ", ")
                let location = ProntoLocation(title: title, subtitle: subtitle,
                                              latitude: placemark.coordinate.latitude,
                                              longitude: placemark.coordinate.longitude)
                if !results.contains(where: { $0.id == location.id }) { results.append(location) }
            }
            locationResults = results
        } catch {
            if !Task.isCancelled { locationResults = cities }
        }
    }

    private func selectLocation(_ location: ProntoLocation) {
        locationSearchFocused = false
        locationCamera = .region(MKCoordinateRegion(center: location.coordinate,
            span: MKCoordinateSpan(latitudeDelta: 0.008, longitudeDelta: 0.008)))
        pendingLocation = location
        searchingMapLocation = false
        locationSearch = ""
    }

    private func requestSavedLocation() {
        requestingSavedLocation = true
        if locationManager.isAuthorized {
            locationManager.resolvedLocation = nil
            locationManager.request()
        } else {
            showLocationPermission = true
        }
    }

    private func selectCurrentLocation(_ location: CLLocation) {
        let coordinate = location.coordinate
        selectLocation(ProntoLocation(title: "Current location", subtitle: "",
            latitude: coordinate.latitude, longitude: coordinate.longitude))
        CLGeocoder().reverseGeocodeLocation(location) { places, _ in
            guard let place = places?.first else { return }
            Task { @MainActor in
                guard let current = pendingLocation,
                      current.title == "Current location",
                      abs(current.latitude - coordinate.latitude) < 0.0001,
                      abs(current.longitude - coordinate.longitude) < 0.0001 else { return }
                pendingLocation?.title = place.name ?? place.locality ?? "Current location"
                pendingLocation?.subtitle = [place.locality, place.administrativeArea, place.country]
                    .compactMap { $0 }.joined(separator: ", ")
            }
        }
    }

    private func confirmLocationPage(_ location: ProntoLocation, onBack: @escaping () -> Void,
                                     onConfirm: @escaping () -> Void) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 22) {
                Button(action: onBack) { Image(systemName: "arrow.left").font(.system(size: 20, weight: .medium)) }
                    .accessibilityLabel("Back")
                Text("Confirm your location").font(.system(size: 18, weight: .bold))
                Spacer()
            }
            .foregroundStyle(ProntoStyle.ink)
            .padding(.horizontal, 20).padding(.top, 69).padding(.bottom, 18)
            .background(.white)
            ZStack {
                Map(position: $locationCamera, interactionModes: [.pan, .zoom])
                    .mapStyle(.standard(elevation: .flat, emphasis: .muted, pointsOfInterest: .excludingAll))
                    .onMapCameraChange(frequency: .onEnd) { context in
                        guard let current = pendingLocation else { return }
                        let center = context.region.center
                        let origin = CLLocation(latitude: current.latitude, longitude: current.longitude)
                        let moved = CLLocation(latitude: center.latitude, longitude: center.longitude)
                        guard origin.distance(from: moved) > 100 else { return }
                        pendingLocation?.latitude = center.latitude
                        pendingLocation?.longitude = center.longitude
                        CLGeocoder().reverseGeocodeLocation(moved) { places, _ in
                            guard let place = places?.first else { return }
                            Task { @MainActor in
                                guard let current = pendingLocation,
                                      abs(current.latitude - center.latitude) < 0.0001,
                                      abs(current.longitude - center.longitude) < 0.0001 else { return }
                                pendingLocation?.title = place.name ?? place.locality ?? current.title
                                pendingLocation?.subtitle = [place.locality, place.administrativeArea, place.country]
                                    .compactMap { $0 }.joined(separator: ", ")
                            }
                        }
                    }
                VStack(spacing: 0) {
                    Text("Professional will arrive here\n\(location.title)")
                        .font(.system(size: 14, weight: .semibold))
                        .multilineTextAlignment(.center).foregroundStyle(.white)
                        .padding(.horizontal, 14).padding(.vertical, 12)
                        .background(Color(red: 0.13, green: 0.13, blue: 0.13), in: RoundedRectangle(cornerRadius: 10))
                    ZStack {
                        LocationPinGlyph().fill(ProntoStyle.brandBlue)
                        Circle().fill(.white).frame(width: 7, height: 7).offset(y: -4)
                    }.frame(width: 22, height: 29)
                }
                .allowsHitTesting(false)
                VStack {
                    if searchingMapLocation {
                        VStack(spacing: 4) {
                            HStack(spacing: 8) {
                                locationSearchField("Search saved address or a new location")
                                Button("Cancel") {
                                    locationSearchFocused = false
                                    locationSearch = ""
                                    searchingMapLocation = false
                                }.font(.system(size: 14, weight: .semibold)).foregroundStyle(ProntoStyle.brandBlue)
                            }
                            .onAppear { locationSearchFocused = true }
                            if !locationSearch.isEmpty { locationResultList }
                        }
                        .padding(12)
                        .background(ProntoStyle.canvas, in: RoundedRectangle(cornerRadius: 17))
                    } else {
                        Button {
                            searchingMapLocation = true
                            locationSearchFocused = true
                        } label: {
                            HStack(spacing: 13) {
                                Image("SevamCapturedAddressSearch").resizable().scaledToFit().frame(width: 27, height: 28)
                                Text("Search saved address or a new location")
                                    .font(.system(size: 15, weight: .medium)).foregroundStyle(ProntoStyle.muted)
                                Spacer(minLength: 0)
                            }
                            .padding(.horizontal, 13).frame(height: 51)
                            .background(.white, in: RoundedRectangle(cornerRadius: 17))
                        }
                        .padding(13)
                    }
                    Spacer()
                    Button { requestSavedLocation() } label: {
                        Label("Current location", systemImage: "location.circle")
                            .font(.system(size: 14, weight: .bold)).foregroundStyle(ProntoStyle.brandBlue)
                            .padding(.horizontal, 14).padding(.vertical, 9)
                            .background(.white, in: Capsule())
                            .overlay(Capsule().stroke(ProntoStyle.brandBlue))
                    }.padding(.bottom, 16)
                }
            }
            VStack(alignment: .leading, spacing: 14) {
                Text("Map location").font(.system(size: 15, weight: .bold)).foregroundStyle(ProntoStyle.muted)
                HStack(spacing: 13) {
                    Image(systemName: "location.circle.fill").font(.system(size: 23))
                        .foregroundStyle(.cyan).frame(width: 48, height: 48)
                        .background(Color.cyan.opacity(0.1), in: RoundedRectangle(cornerRadius: 9))
                    VStack(alignment: .leading, spacing: 3) {
                        Text(location.title).font(.system(size: 16, weight: .bold))
                        Text(location.fullAddress).font(.system(size: 14, weight: .medium)).foregroundStyle(ProntoStyle.muted)
                    }
                    Spacer(minLength: 0)
                }
                .padding(13).frame(maxWidth: .infinity, alignment: .leading)
                .background(.white, in: RoundedRectangle(cornerRadius: 15))
                .overlay(RoundedRectangle(cornerRadius: 15).stroke(Color.black.opacity(0.09)))
                Button(action: onConfirm) {
                    Text("Confirm and add details").font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.white).frame(maxWidth: .infinity).frame(height: 54)
                        .background(ProntoStyle.brandBlue, in: RoundedRectangle(cornerRadius: 13))
                }
            }
            .padding(17).background(.white)
        }
        .foregroundStyle(ProntoStyle.ink).background(.white).ignoresSafeArea(edges: .top)
        .overlay { if showLocationPermission { locationPermissionOverlay } }
        .task(id: locationSearch) { await searchLocations(locationSearch) }
        .onReceive(locationManager.$resolvedLocation) { location in
            guard requestingSavedLocation, let location else { return }
            requestingSavedLocation = false
            selectCurrentLocation(location)
        }
    }

    private var locationPermissionOverlay: some View {
        ZStack {
            Color.black.opacity(0.32).ignoresSafeArea()
            VStack(alignment: .leading, spacing: 13) {
                Text("Enable Location").font(.system(size: 21, weight: .bold))
                Text("Please enable location permission in settings").font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Color(red: 0.36, green: 0.40, blue: 0.48))
                HStack(spacing: 9) {
                    Button("Cancel") {
                        showLocationPermission = false
                        requestingSavedLocation = false
                    }
                        .frame(maxWidth: .infinity).frame(height: 42)
                        .overlay(RoundedRectangle(cornerRadius: 13).strokeBorder(ProntoStyle.brandBlue))
                    Button("Open Settings") {
                        showLocationPermission = false
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    }
                    .foregroundStyle(.white).frame(maxWidth: .infinity).frame(height: 42)
                    .background(ProntoStyle.brandBlue, in: RoundedRectangle(cornerRadius: 13))
                }.font(.system(size: 15, weight: .medium)).foregroundStyle(ProntoStyle.brandBlue).padding(.top, 5)
            }
            .padding(17).frame(maxWidth: 350)
            .background(.white, in: RoundedRectangle(cornerRadius: 17))
            .padding(.horizontal, 26)
            .accessibilityAddTraits(.isModal)
        }
    }

    private var passFAQs: [(question: String, answer: String)] {
        [
            ("What is a Sevam Pass?", "A Sevam Pass lets you pre-pay for multiple home service visits at a lower price. Use your visits anytime within 30 days of purchase."),
            ("How do I use my pass?", "Simply book your service as usual. Your available pass visit is automatically applied at checkout-no coupon or extra steps needed."),
            ("Can I use my visits whenever I want?", "Yes. Use your visits whenever you need them, across multiple bookings, until your pass expires. Book instantly or schedule in advance."),
            ("What services can I use my pass for?", "Your pass can be used on all eligible hourly Sevam services included in the pass. You’ll see eligible services before booking."),
            ("What happens if I don’t use all my visits?", "Your visits remain available until your pass expires (30 days from purchase). We’ll remind you before your pass expires so you don’t miss out. Please note, you can use a new pass only if you’ve completed all visits on the current pass."),
            ("What if I cancel or reschedule a booking?", "If you cancel within the allowed cancellation window, your visit is credited back to your pass. Rescheduled bookings continue to use the same visit."),
            ("Can I share my Sevam Pass?", "Your pass is linked to your Sevam account and can be used for bookings made through your account for your home."),
            ("How flexible is my pass?", "Very! Use your visits whenever you need them—today or later, all at once or spread across multiple bookings within your pass validity."),
            ("How can I buy the pass?", "You can buy the pass through your preferred payment method. Please note, Sevam money/wallet cannot be used to purchase a Pass.")
        ]
    }

    private var passOfferOverlay: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            ZStack(alignment: .bottom) {
                Color.black.opacity(0.67).ignoresSafeArea()
                    .onTapGesture { showPassOffer = false }
                VStack(spacing: 0) {
                    ZStack(alignment: .topTrailing) {
                        ZStack(alignment: .bottom) {
                            RadialGradient(
                                colors: [Color(red: 0.88, green: 0.79, blue: 0.48).opacity(0.68), .clear],
                                center: .init(x: 0.47, y: 0.30),
                                startRadius: 10, endRadius: width * 0.51
                            )
                            .mask(LinearGradient(colors: [.clear, .black, .black], startPoint: .top, endPoint: .bottom))
                            Image("SevamCapturedPassHero")
                                .resizable().aspectRatio(620.0 / 293, contentMode: .fit)
                                .frame(width: width)
                        }
                        .frame(width: width, height: width * 293 / 620)
                        .clipped()
                            .accessibilityHidden(true)
                            .padding(.top, 55)
                        Button { showPassOffer = false } label: {
                            Image(systemName: "xmark").font(.system(size: 13, weight: .bold))
                                .foregroundStyle(Color(white: 0.28))
                                .frame(width: 27, height: 27)
                                .background(Color(white: 0.82), in: Circle())
                        }
                        .accessibilityLabel("Close Sevam Pass offer")
                        .padding(.trailing, 13)
                    }
                    HStack(spacing: 4) {
                        Text("3 Visits for").font(ProntoType.font(20, .semibold)).foregroundStyle(.white)
                        Text("₹750").font(ProntoType.font(13, .medium)).strikethrough()
                            .foregroundStyle(Color.white.opacity(0.45))
                        Text("₹237").font(ProntoType.font(20, .semibold)).foregroundStyle(.white)
                    }
                    .frame(maxWidth: .infinity).frame(height: 57)
                    .background(Color(red: 0.12, green: 0.22, blue: 0.43))
                    .overlay(alignment: .top) {
                        GeometryReader { stripe in
                            Path { path in
                                path.move(to: CGPoint(x: 0, y: 7))
                                path.addLine(to: CGPoint(x: stripe.size.width, y: 0))
                                path.addLine(to: CGPoint(x: stripe.size.width, y: 5))
                                path.addLine(to: CGPoint(x: 0, y: 10))
                                path.closeSubpath()
                            }
                            .fill(Color(red: 0.63, green: 0.80, blue: 1))
                        }
                        .frame(height: 10)
                        .offset(y: -5)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                    }
                    .overlay(alignment: .bottom) {
                        GeometryReader { stripe in
                            Path { path in
                                path.move(to: CGPoint(x: 0, y: 5))
                                path.addLine(to: CGPoint(x: stripe.size.width, y: 0))
                                path.addLine(to: CGPoint(x: stripe.size.width, y: 3))
                                path.addLine(to: CGPoint(x: 0, y: 9))
                                path.closeSubpath()
                            }
                            .fill(Color(red: 0.56, green: 0.80, blue: 1))
                        }
                        .frame(height: 9)
                        .accessibilityHidden(true)
                    }
                    VStack(spacing: 24) {
                        Text("30 days validity").font(ProntoType.font(13, .medium))
                            .foregroundStyle(Color.white.opacity(0.55))
                        Button {
                            showPassOffer = false
                            route = .pass
                        } label: {
                            Text("Buy Pass Now").font(ProntoType.font(17, .semibold))
                                .foregroundStyle(Color(red: 0.17, green: 0.22, blue: 0.31))
                                .frame(maxWidth: .infinity).frame(height: 52)
                                .background(.white, in: RoundedRectangle(cornerRadius: 16))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 21).padding(.top, 22)
                    .padding(.bottom, max(36, geometry.safeAreaInsets.bottom))
                    .frame(maxWidth: .infinity)
                    .background(
                        ZStack {
                            Color(red: 0.09, green: 0.16, blue: 0.32)
                            RadialGradient(
                                colors: [Color(red: 0.21, green: 0.38, blue: 0.64).opacity(0.8), .clear],
                                center: .bottom, startRadius: 0, endRadius: 190
                            )
                            Canvas { context, size in
                                var lines = Path()
                                for x in stride(from: -size.height, through: size.width + size.height, by: 14) {
                                    lines.move(to: CGPoint(x: x, y: 0))
                                    lines.addLine(to: CGPoint(x: x + size.height, y: size.height))
                                    lines.move(to: CGPoint(x: x, y: 0))
                                    lines.addLine(to: CGPoint(x: x - size.height, y: size.height))
                                }
                                context.stroke(lines, with: .color(.white.opacity(0.06)), lineWidth: 0.6)
                            }
                            .mask(LinearGradient(colors: [.clear, .clear, .black], startPoint: .top, endPoint: .bottom))
                        }
                    )
                }
            }
            .frame(width: width, height: geometry.size.height, alignment: .bottom)
        }
        .ignoresSafeArea(edges: .bottom)
        .accessibilityElement(children: .contain)
    }

    private var passPage: some View {
        VStack(spacing: 0) {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 0) {
                    ZStack(alignment: .bottom) {
                        Color(red: 0.06, green: 0.23, blue: 0.55)
                        RadialGradient(
                            colors: [Color(red: 0.72, green: 0.76, blue: 0.43).opacity(0.7), .clear],
                            center: .center, startRadius: 8, endRadius: 180
                        )
                        Image("SevamCapturedPassHero").resizable().aspectRatio(620.0 / 293, contentMode: .fit)
                    }
                    .aspectRatio(620.0 / 413, contentMode: .fit)
                        .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: 24, bottomTrailingRadius: 24))
                        .accessibilityLabel("Sevam Pass. Hourly Service Pass.")
                    VStack(spacing: 10) {
                        Text("SEVAM PASS").font(.system(size: 11, weight: .bold)).tracking(4).foregroundStyle(ProntoStyle.brandBlue)
                        Text("Hourly Service").font(.system(size: 36, weight: .bold))
                        VStack(spacing: 5) {
                            Text("3 visits").font(.system(size: 16, weight: .bold))
                            HStack(spacing: 5) {
                                Text("₹237").font(.system(size: 13, weight: .bold))
                                Text("₹750").font(.system(size: 11)).strikethrough().foregroundStyle(ProntoStyle.muted)
                            }
                        }
                        .frame(maxWidth: .infinity).frame(height: 61)
                        .background(Color(red: 0.89, green: 0.95, blue: 1), in: RoundedRectangle(cornerRadius: 17))
                        .overlay(RoundedRectangle(cornerRadius: 17).strokeBorder(Color.black.opacity(0.05)))
                        .padding(.top, 10)
                    }
                    .padding(.horizontal, 27).padding(.top, 23).padding(.bottom, 26)
                    .overlay(UnevenRoundedRectangle(bottomLeadingRadius: 17, bottomTrailingRadius: 17).strokeBorder(Color.black.opacity(0.07)))

                    HStack(spacing: 9) {
                        Image(systemName: "sparkle").foregroundStyle(ProntoStyle.brandBlue)
                        Text("BENEFITS").tracking(4).foregroundStyle(ProntoStyle.muted)
                        Image(systemName: "sparkle").foregroundStyle(ProntoStyle.brandBlue)
                    }.font(.system(size: 13, weight: .semibold)).padding(.top, 23).padding(.bottom, 17)
                    VStack(spacing: 0) {
                        passBenefit("SevamCapturedPassSavings", "Save on every booking", "Lower effective price than booking separately")
                        Divider().padding(.horizontal, 14)
                        passBenefit("SevamCapturedPassFlexible", "Flexible Bookings", "Use your Pass for 30 or 60-min bookings")
                        Divider().padding(.horizontal, 14)
                        passBenefit("SevamCapturedPassValidity", "30 days to use", "Book when you need it, not all at once")
                    }
                    .background(.white, in: RoundedRectangle(cornerRadius: 20))
                    .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(Color.black.opacity(0.06)))
                    .padding(.horizontal, 13)

                    VStack(alignment: .leading, spacing: 15) {
                        Text("How pass works?").font(.system(size: 18, weight: .bold))
                        ForEach([
                            ("checkmark.circle", "Automatically applies during booking"),
                            ("timer", "Minutes get used based on your booking duration"),
                            ("cart", "Use across multiple bookings"),
                            ("banknote", "Pass expires after 30 days")
                        ], id: \.0) { icon, title in
                            HStack(alignment: .top, spacing: 13) {
                                Image(systemName: icon).font(.system(size: 21, weight: .light)).frame(width: 21)
                                Text(title).font(.system(size: 15, weight: .medium)).fixedSize(horizontal: false, vertical: true)
                            }.foregroundStyle(ProntoStyle.muted)
                        }
                    }.frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 17).padding(.top, 24)
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Frequently asked questions").font(.system(size: 18, weight: .bold)).foregroundStyle(ProntoStyle.ink).padding(.bottom, 6)
                        ForEach(passFAQs, id: \.question) { question, answer in
                            VStack(spacing: 0) {
                                Button {
                                    expandedPassFAQ = expandedPassFAQ == question ? nil : question
                                } label: {
                                    HStack {
                                        Text(question).font(.system(size: 16, weight: .bold)).multilineTextAlignment(.leading)
                                        Spacer(minLength: 12)
                                        Image(systemName: expandedPassFAQ == question ? "chevron.up" : "chevron.down")
                                            .font(.system(size: 13, weight: .semibold))
                                    }.padding(14).frame(minHeight: 50)
                                }.buttonStyle(.plain)
                                if expandedPassFAQ == question {
                                    Divider()
                                    Text(answer).font(.system(size: 14, weight: .medium)).lineSpacing(6)
                                        .frame(maxWidth: .infinity, alignment: .leading).padding(14)
                                }
                            }
                            .foregroundStyle(Color(red: 0.22, green: 0.27, blue: 0.35))
                            .background(ProntoStyle.canvas, in: RoundedRectangle(cornerRadius: 18))
                            .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(Color.black.opacity(0.04)))
                        }
                    }.padding(.horizontal, 17).padding(.top, 70).padding(.bottom, 17)
                    Image("SevamCapturedPassTrust").resizable().aspectRatio(620.0 / 321, contentMode: .fit)
                        .accessibilityLabel("Trusted by 15 lakh homes. 4.8 plus average ratings, over 120 hours of training and background verification.")
                        .padding(.bottom, 108)
                }
            }.background(.white)
            HStack(spacing: 20) {
                Button { showPassBill = true } label: {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 7) {
                            Text("Total amount").font(.system(size: 14, weight: .medium))
                            Image(systemName: "chevron.down").font(.system(size: 11, weight: .bold))
                        }
                        Text("₹248.86").font(.system(size: 21, weight: .bold))
                    }
                }.buttonStyle(.plain).frame(maxWidth: .infinity, alignment: .leading)
                Button {
                    localNotice = LocalNotice(title: "Payment unavailable", message: "Payments are not connected in this local recreation.")
                } label: {
                    Text("Pay ₹248.86").font(.system(size: 19, weight: .bold)).foregroundStyle(.white)
                        .frame(maxWidth: .infinity).frame(height: 48)
                        .background(ProntoStyle.brandBlue, in: RoundedRectangle(cornerRadius: 13))
                }
            }.padding(.horizontal, 17).padding(.vertical, 13).background(.white)
        }
        .foregroundStyle(ProntoStyle.ink).background(.white)
        .overlay(alignment: .topLeading) {
            Button { closeProfileDestination() } label: {
                Image(systemName: "chevron.left").font(.system(size: 22, weight: .medium))
                    .foregroundStyle(.white).frame(width: 44, height: 44)
                    .background(Color(red: 0.12, green: 0.26, blue: 0.57), in: Circle())
            }.accessibilityLabel("Back").padding(.leading, 17).padding(.top, 79)
        }
        .ignoresSafeArea(edges: .top)
        .overlay { if showPassBill { passBillOverlay } }
        .alert(item: $localNotice) { notice in
            Alert(title: Text(notice.title), message: Text(notice.message), dismissButton: .default(Text("OK")))
        }
    }

    private var passBillOverlay: some View {
        ZStack(alignment: .bottom) {
            Color.black.opacity(0.48).ignoresSafeArea().onTapGesture { showPassBill = false }
            VStack(spacing: 27) {
                Capsule().fill(Color(white: 0.78)).frame(width: 52, height: 4).padding(.top, 7)
                VStack(spacing: 0) {
                    HStack(spacing: 17) {
                        Image(systemName: "receipt").frame(width: 39, height: 39)
                            .background(ProntoStyle.canvas, in: RoundedRectangle(cornerRadius: 12))
                        Text("Bill details").font(.system(size: 19, weight: .bold))
                        Spacer()
                    }.padding(16)
                    Divider()
                    VStack(spacing: 2) {
                        billRow("Item total", "₹237")
                        billRow("GST & Service Fees", "₹11.86")
                        billRow("Bill Total", "₹248.86", bold: true).padding(.top, 12)
                    }.padding(17)
                }
                .background(.white, in: RoundedRectangle(cornerRadius: 17))
                .overlay(RoundedRectangle(cornerRadius: 17).strokeBorder(Color.black.opacity(0.07)))
                .padding(.horizontal, 17).padding(.bottom, 36)
            }
            .background(ProntoStyle.canvas, in: UnevenRoundedRectangle(topLeadingRadius: 16, topTrailingRadius: 16))
            .accessibilityAddTraits(.isModal)
            .accessibilityAction(.escape) { showPassBill = false }
        }.ignoresSafeArea()
    }

    private func passBenefit(_ artwork: String, _ title: String, _ detail: String) -> some View {
        HStack(spacing: 15) {
            Image(artwork).resizable().scaledToFit().frame(width: 48, height: 48).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 6) {
                Text(title).font(.system(size: 18, weight: .bold))
                Text(detail).font(.system(size: 14, weight: .medium)).foregroundStyle(ProntoStyle.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }.frame(maxWidth: .infinity, alignment: .leading)
        }.padding(16).frame(minHeight: 84)
    }

    private func adjust(_ service: Service, _ delta: Int) { guard let index = services.firstIndex(where: { $0.id == service.id }) else { return }; services[index].quantity = max(0, services[index].quantity + delta) }
}

private enum CartSheet: String, Identifiable {
    case coupons
    case contact
    case about
    case location

    var id: Self { self }
}

private enum Route: String, Identifiable {
    case schedule, cart, profile, profileDetails, support, supportChat, helpTopic, legal, webPage, location, pass, service
    var id: String { rawValue }
}

private struct ProntoShareGlyph: Shape {
    func path(in rect: CGRect) -> Path {
        let left = CGPoint(x: rect.width * 0.20, y: rect.height * 0.50)
        let top = CGPoint(x: rect.width * 0.78, y: rect.height * 0.17)
        let bottom = CGPoint(x: rect.width * 0.78, y: rect.height * 0.83)
        let radius = rect.width * 0.13
        var path = Path()
        path.move(to: top)
        path.addLine(to: left)
        path.addLine(to: bottom)
        for point in [left, top, bottom] {
            path.addEllipse(in: CGRect(x: point.x - radius, y: point.y - radius,
                                       width: radius * 2, height: radius * 2))
        }
        return path.strokedPath(StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round))
    }
}

@MainActor private final class OnboardingLocationManager: NSObject, ObservableObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    @Published var resolvedAddress: String?
    @Published var resolvedLocation: CLLocation?
    @Published var denied = false
    var isAuthorized: Bool {
        manager.authorizationStatus == .authorizedAlways || manager.authorizationStatus == .authorizedWhenInUse
    }
    override init() {
        super.init()
        manager.delegate = self
    }
    func request() {
        denied = false
        switch manager.authorizationStatus {
        case .authorizedAlways, .authorizedWhenInUse: manager.requestLocation()
        case .notDetermined: manager.requestWhenInUseAuthorization()
        default: denied = true
        }
    }
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor [weak self] in
            guard let self else { return }
            switch status {
            case .authorizedAlways, .authorizedWhenInUse: self.manager.requestLocation()
            case .denied, .restricted: self.denied = true
            default: break
            }
        }
    }
    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        Task { @MainActor [weak self] in self?.handleLocation(location) }
    }
    private func handleLocation(_ location: CLLocation) {
        resolvedLocation = location
        CLGeocoder().reverseGeocodeLocation(location) { [weak self] places, _ in
            let place = places?.first
            let address = [place?.subLocality, place?.locality, place?.administrativeArea]
                .compactMap { $0 }.joined(separator: ", ")
            Task { @MainActor in
                if address.isEmpty { self?.denied = true }
                else { self?.resolvedAddress = address }
            }
        }
    }
    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor [weak self] in self?.denied = true }
    }
}

private struct OnboardingCityArt: View {
    var body: some View {
        Image("OnboardingCityReference")
            .resizable()
            .interpolation(.high)
            .scaleEffect(x: 1, y: 0.9645, anchor: .top)
            .offset(y: -2)
    }
}

#if DEBUG
private struct LocalBookingTestView: View {
    let api: ProntoLocalAPI
    let items: [ProntoLocalAPI.BookingItem]
    let onClose: () -> Void
    @State private var dayIndex = 1
    @State private var address = "Development test address"
    @State private var starts: [String] = []
    @State private var selectedStart: String?
    @State private var loading = false
    @State private var submitting = false
    @State private var error: String?
    @State private var receipt: ProntoLocalAPI.BookingReceipt?
    @State private var history: [ProntoLocalAPI.BookingReceipt] = []
    @State private var lastRequest: ProntoLocalAPI.BookingRequest?
    @State private var dailyVisits = 1
    @State private var lastSeries: ProntoLocalAPI.BookingSeriesRequest?
    @State private var seriesReceipts: [ProntoLocalAPI.BookingReceipt] = []

    private var duration: Int { items.reduce(0) { $0 + $1.minutes * $1.quantity } }
    private var days: [String] { ProntoScheduleCalendar.dayLabels() }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text("Development only. This creates a local pending record and does not book a professional or take payment.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                if let receipt {
                    Section("Local receipt") {
                        LabeledContent("Reference", value: String(receipt.id))
                        LabeledContent("Status", value: receipt.status == "cancelled" ? "Cancelled" : "Local pending")
                        LabeledContent("Total", value: "₹\(receipt.total)")
                        LabeledContent("Duration", value: "\(receipt.durationMinutes) mins")
                        if seriesReceipts.count > 1 {
                            ForEach(seriesReceipts.indices, id: \.self) { index in
                                let visit = seriesReceipts[index]
                                Button {
                                    self.receipt = visit
                                } label: {
                                    LabeledContent("Visit \(index + 1) · #\(visit.id)",
                                        value: visit.status == "cancelled" ? "Cancelled" : "Local pending")
                                }
                            }
                            let pending = seriesReceipts.filter { $0.status == "local_pending" }
                            LabeledContent("Pending total", value: "₹\(pending.reduce(0) { $0 + $1.total })")
                        }
                        if receipt.status == "local_pending" {
                            Button("Cancel local booking", role: .destructive) {
                                Task { await cancel(id: receipt.id) }
                            }
                        }
                        Button("Create another test booking") {
                            self.receipt = nil
                            lastRequest = nil
                            lastSeries = nil
                            seriesReceipts = []
                            Task { await loadSlots() }
                        }
                    }
                } else {
                    Section("Services") {
                        LabeledContent("Duration", value: "\(duration) mins")
                        TextField("Fictional test address", text: $address)
                    }
                    Section("Schedule") {
                        Picker("Day", selection: $dayIndex) {
                            ForEach(days.indices, id: \.self) { index in Text(days[index]).tag(index) }
                        }
                        .accessibilityIdentifier("local-visit-day")
                        Stepper("Daily visits: \(dailyVisits)", value: $dailyVisits, in: 1...(days.count - dayIndex))
                            .accessibilityIdentifier("local-visit-count")
                        if loading {
                            ProgressView()
                        } else if starts.isEmpty {
                            Text("No local slots available. Select another day.").foregroundStyle(.secondary)
                        } else {
                            Picker("Time", selection: $selectedStart) {
                                Text("Choose a time").tag(nil as String?)
                                ForEach(starts, id: \.self) { start in
                                    Text(ProntoScheduleCalendar.slotLabel(start)?.label ?? start).tag(Optional(start))
                                }
                            }
                            .accessibilityIdentifier("local-visit-time")
                        }
                    }
                    Section {
                        Button {
                            Task { await submit() }
                        } label: {
                            if submitting { ProgressView() } else { Text("Create local booking") }
                        }.disabled(selectedStart == nil || address.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || submitting)
                    }
                }
                Section("Local booking history") {
                    if history.isEmpty {
                        Text("No local bookings").foregroundStyle(.secondary)
                    } else {
                        ForEach(history, id: \.id) { entry in
                            Button {
                                if !seriesReceipts.contains(where: { $0.id == entry.id }) {
                                    seriesReceipts = []
                                }
                                receipt = entry
                            } label: {
                                LabeledContent("Booking \(entry.id)", value: entry.status == "cancelled" ? "Cancelled" : "Local pending")
                            }
                        }
                    }
                }
                if let error {
                    Section { Text(error).foregroundStyle(.red) }
                }
            }
            .disabled(submitting)
            .navigationTitle("Local booking test")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", action: onClose).disabled(submitting)
                }
            }
            .onChange(of: dayIndex) { _, newDay in
                dailyVisits = min(dailyVisits, days.count - newDay)
            }
            .task(id: [dayIndex, dailyVisits]) { await loadSlots() }
            .task { await loadHistory() }
        }
        .interactiveDismissDisabled(submitting)
    }

    @MainActor private func loadHistory() async {
        do {
            history = try await api.localBookingHistory()
        } catch {
            self.error = error.localizedDescription
        }
    }

    @MainActor private func cancel(id: UInt64) async {
        guard !submitting else { return }
        submitting = true
        error = nil
        defer { submitting = false }
        do {
            receipt = try await api.cancelLocalBooking(id: id)
            if let index = seriesReceipts.firstIndex(where: { $0.id == id }), let receipt {
                seriesReceipts[index] = receipt
            }
            await loadHistory()
            await loadSlots()
        } catch {
            self.error = error.localizedDescription
        }
    }

    @MainActor private func loadSlots() async {
        selectedStart = nil
        starts = []
        error = nil
        guard duration > 0, duration <= 1440, dayIndex + dailyVisits <= days.count else {
            error = "The cart duration is outside the local test limit."
            return
        }
        loading = true
        do {
            let now = Date.now
            let labels = ProntoScheduleCalendar.dayLabels(from: now)
            var sharedStarts: [String] = []
            for offset in dayIndex..<(dayIndex + dailyVisits) {
                guard let date = ProntoScheduleCalendar.dateString(for: labels[offset], from: now) else {
                    throw URLError(.badURL)
                }
                let result = try await api.availability(date: date, durationMinutes: duration)
                try Task.checkCancellation()
                if offset == dayIndex {
                    sharedStarts = result.starts
                } else {
                    let times = Set(result.starts.compactMap { ProntoScheduleCalendar.slotLabel($0)?.label })
                    sharedStarts.removeAll { !times.contains(ProntoScheduleCalendar.slotLabel($0)?.label ?? "") }
                }
                if sharedStarts.isEmpty { break }
            }
            starts = sharedStarts
            loading = false
        } catch {
            guard !Task.isCancelled else { return }
            loading = false
            self.error = error.localizedDescription
        }
    }

    @MainActor private func submit() async {
        guard !submitting, let selectedStart else { return }
        let cleanAddress = address.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanAddress.isEmpty else { return }
        submitting = true
        error = nil
        defer { submitting = false }
        do {
            if dailyVisits > 1 {
                let formatter = ISO8601DateFormatter()
                formatter.timeZone = ProntoScheduleCalendar.india.timeZone
                guard let first = formatter.date(from: selectedStart) else { throw URLError(.badServerResponse) }
                let dates = ProntoScheduleCalendar.recurringDates(start: first, durationDays: dailyVisits,
                    frequency: "Daily", weekdays: []).map(formatter.string(from:))
                let previous = lastSeries
                let reuse = previous?.startsAt == dates && previous?.address == cleanAddress && previous?.items == items
                let request = ProntoLocalAPI.BookingSeriesRequest(
                    clientRequestID: (reuse ? previous?.clientRequestID : nil) ?? UUID().uuidString,
                    startsAt: dates, address: cleanAddress, items: items)
                lastSeries = request
                seriesReceipts = try await api.createLocalBookingSeries(request)
                receipt = seriesReceipts.first
            } else {
                let previous = lastRequest
                let reuse = previous?.startAt == selectedStart && previous?.address == cleanAddress && previous?.items == items
                let request = ProntoLocalAPI.BookingRequest(
                    clientRequestID: (reuse ? previous?.clientRequestID : nil) ?? UUID().uuidString,
                    startAt: selectedStart, address: cleanAddress, items: items)
                lastRequest = request
                receipt = try await api.createLocalBooking(request)
            }
            await loadHistory()
        } catch {
            self.error = error.localizedDescription
        }
    }
}
#endif

private struct AddressDetailsForm: View {
    let location: ProntoLocation
    let onBack: () -> Void
    let onChangeLocation: () -> Void
    let onSave: (ProntoAddressDetails) -> Void
    @State private var flat = ""
    @State private var complete = ""
    @State private var street = ""
    @State private var label = "Home"
    @State private var forSomeoneElse = false
    @State private var receiverName = ""
    @State private var phone: String
    @State private var validationMessage: String?
    @FocusState private var focused: Field?
    private enum Field: Hashable { case flat, complete, street, name, phone }

    init(location: ProntoLocation, initialPhone: String, onBack: @escaping () -> Void,
         onChangeLocation: @escaping () -> Void, onSave: @escaping (ProntoAddressDetails) -> Void) {
        self.location = location
        self.onBack = onBack
        self.onChangeLocation = onChangeLocation
        self.onSave = onSave
        _phone = State(initialValue: initialPhone)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 15) {
                Button(action: onBack) { Image(systemName: "arrow.left").font(.system(size: 20, weight: .medium)) }
                    .accessibilityLabel("Back")
                Text("Add address details").font(ProntoType.font(16, .semibold))
                Spacer()
            }
            .padding(.horizontal, 16).padding(.top, 69).padding(.bottom, 18)
            .background(.white)
            ScrollView {
                VStack(alignment: .leading, spacing: 17) {
                    Text("Your address").font(ProntoType.font(15, .semibold))
                        .foregroundStyle(ProntoStyle.muted).padding(.leading, 7).padding(.bottom, -8)
                    VStack(alignment: .leading, spacing: 16) {
                        addressField("Flat/House No.*", text: $flat, field: .flat)
                        VStack(alignment: .leading, spacing: 5) {
                            addressField("Enter complete address*", text: $complete, field: .complete)
                            Text("Example: 505, Building 1, 5th floor, Prestige Acropolis")
                                .font(ProntoType.font(10)).foregroundStyle(ProntoStyle.muted)
                                .padding(.leading, 4)
                        }
                        addressField("Street (recommended)", text: $street, field: .street)
                        mapCard
                        labelCard
                    }
                    .padding(.horizontal, 13).padding(.vertical, 16)
                    .background(.white, in: RoundedRectangle(cornerRadius: 18))
                    .padding(.bottom, 8)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Receiver details").font(ProntoType.font(15, .semibold))
                        Text("Our professional will reach out to the receiver on this number.")
                            .font(ProntoType.font(11))
                    }.foregroundStyle(ProntoStyle.muted).padding(.leading, 7)
                    receiverCard
                    if let validationMessage {
                        Text(validationMessage).font(ProntoType.font(12, .medium)).foregroundStyle(.red)
                    }
                }
                .padding(.horizontal, 17).padding(.top, 15).padding(.bottom, 20)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Color(red: 245.0 / 255, green: 246.0 / 255, blue: 251.0 / 255))
            Button(action: save) {
                Text("Save address").font(ProntoType.font(16, .bold)).foregroundStyle(.white)
                    .frame(maxWidth: .infinity).frame(height: 52)
                    .background(isComplete ? ProntoStyle.brandBlue : Color(red: 0.14, green: 0.40, blue: 0.83),
                                in: RoundedRectangle(cornerRadius: 13))
            }
            .padding(.horizontal, 17).padding(.top, 12).background(.white)
        }
        .foregroundStyle(ProntoStyle.ink).background(.white).ignoresSafeArea(edges: .top)
    }

    private func addressField(_ title: String, text: Binding<String>, field: Field) -> some View {
        TextField("", text: text, prompt: Text(title).foregroundStyle(Color(white: 0.46)))
            .font(ProntoType.font(15))
            .focused($focused, equals: field)
            .keyboardType(field == .phone ? .phonePad : .default)
            .textContentType(field == .phone ? .telephoneNumber : field == .name ? .name : nil)
            .padding(.horizontal, 17).frame(height: 52)
            .background(.white, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(
                focused == field ? ProntoStyle.brandBlue : Color.black.opacity(0.08)))
    }

    private var mapCard: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Map location").font(ProntoType.font(10)).foregroundStyle(ProntoStyle.muted)
                    Text(location.fullAddress).font(ProntoType.font(13, .semibold))
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Image("SevamAddressMapBadge").resizable().scaledToFit().clipShape(Circle())
                    .frame(width: 48, height: 48).accessibilityHidden(true)
            }.padding(12)
            Divider()
            Button("Change location", action: onChangeLocation)
                .font(ProntoType.font(14, .semibold)).foregroundStyle(ProntoStyle.brandBlue)
                .frame(maxWidth: .infinity).frame(height: 43)
        }
        .overlay(RoundedRectangle(cornerRadius: 13).strokeBorder(Color.black.opacity(0.08)))
    }

    private var labelCard: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text("Save address as").font(ProntoType.font(10)).foregroundStyle(ProntoStyle.muted)
            HStack(spacing: 8) {
                ForEach([("Home", "house"), ("Parents", "person.2"), ("Other", "mappin.and.ellipse")], id: \.0) { title, icon in
                    Button { label = title } label: {
                        Label(title, systemImage: icon).font(ProntoType.font(12, .semibold))
                            .foregroundStyle(label == title ? ProntoStyle.brandBlue : ProntoStyle.ink)
                            .frame(maxWidth: .infinity).frame(height: 35)
                            .background(label == title ? ProntoStyle.brandWash : .white, in: RoundedRectangle(cornerRadius: 9))
                            .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(
                                label == title ? ProntoStyle.brandBlue : Color.black.opacity(0.08)))
                    }.buttonStyle(.plain).accessibilityAddTraits(label == title ? .isSelected : [])
                }
            }
        }.padding(12).overlay(RoundedRectangle(cornerRadius: 13).strokeBorder(Color.black.opacity(0.08)))
    }

    private var receiverCard: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack(spacing: 3) {
                ForEach([false, true], id: \.self) { other in
                    Button { forSomeoneElse = other } label: {
                        Text(other ? "For someone else" : "For myself")
                            .font(ProntoType.font(13, .semibold))
                            .foregroundStyle(forSomeoneElse == other ? .white : ProntoStyle.ink)
                            .frame(maxWidth: .infinity).frame(height: 32)
                            .background(forSomeoneElse == other ? ProntoStyle.brandBlue : .clear, in: Capsule())
                    }.buttonStyle(.plain).accessibilityAddTraits(forSomeoneElse == other ? .isSelected : [])
                }
            }.padding(4).background(Color.black.opacity(0.035), in: Capsule())
            if forSomeoneElse { addressField("Receiver’s name*", text: $receiverName, field: .name) }
            Text("Receiver’s phone number*").font(ProntoType.font(11, .medium))
            addressField("Phone number", text: $phone, field: .phone)
        }.padding(13).background(.white, in: RoundedRectangle(cornerRadius: 18))
    }

    private func save() {
        let digits = phone.filter(\.isNumber)
        guard !flat.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !complete.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            validationMessage = "Enter your flat or house number and complete address."
            return
        }
        guard digits.count == 10, !forSomeoneElse || !receiverName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            validationMessage = "Enter the receiver’s name and a 10-digit phone number."
            return
        }
        focused = nil
        onSave(ProntoAddressDetails(location: location, flat: flat, complete: complete, street: street,
            label: label, receiverName: forSomeoneElse ? receiverName : "", phone: digits))
    }

    private var isComplete: Bool {
        !flat.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !complete.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        phone.filter(\.isNumber).count == 10 &&
        (!forSomeoneElse || !receiverName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
    }
}

private struct CartSchedulePicker: View {
    @State private var day: String
    @State private var time: String?
    @State private var period: String
    @State private var loadedDay: String?
    @State private var failedDay: String?
    @State private var availableByPeriod: [String: [String]] = [:]
    @State private var pickedPeriod = false
    let loadAvailability: ((String) async throws -> [String: [String]])?
    let onConfirm: (String, String) -> Void
    let onDismiss: () -> Void

    init(savedDay: String, savedTime: String?, loadAvailability: ((String) async throws -> [String: [String]])?, onConfirm: @escaping (String, String) -> Void, onDismiss: @escaping () -> Void) {
        let days = ProntoScheduleCalendar.dayLabels()
        let periods = ["Morning", "Afternoon", "Evening"]
        let savedOffset = days.firstIndex(of: savedDay)
        let savedPeriod = savedTime.flatMap { time in
            periods.first { period in
                savedOffset.map { ProntoScheduleCalendar.cartSlots(dayOffset: $0, period: period).contains(time) } ?? false
            }
        }
        let firstOffset = days.indices.first { offset in
            periods.contains { !ProntoScheduleCalendar.cartSlots(dayOffset: offset, period: $0).isEmpty }
        } ?? 0
        let offset = savedPeriod == nil ? firstOffset : (savedOffset ?? firstOffset)
        let initialPeriod = savedPeriod ?? periods.first {
            !ProntoScheduleCalendar.cartSlots(dayOffset: offset, period: $0).isEmpty
        } ?? "Morning"
        _day = State(initialValue: loadAvailability == nil ? days[offset] : savedTime == nil ? days[0] : days[savedOffset ?? 0])
        _period = State(initialValue: initialPeriod)
        _time = State(initialValue: loadAvailability == nil && savedPeriod == nil ? nil : savedTime)
        self.loadAvailability = loadAvailability
        self.onConfirm = onConfirm
        self.onDismiss = onDismiss
    }

    private var days: [String] {
        ProntoScheduleCalendar.dayLabels()
    }

    private var slots: [String] {
        if loadAvailability != nil { return loadedDay == day ? availableByPeriod[period] ?? [] : [] }
        return ProntoScheduleCalendar.cartSlots(dayOffset: days.firstIndex(of: day) ?? 0, period: period)
    }

    private var canConfirm: Bool {
        time.map { slots.contains($0) } ?? false
    }

    @MainActor private func refreshAvailability() async {
        guard let loadAvailability else { return }
        let requestedDay = day
        loadedDay = nil
        failedDay = nil
        do {
            let result = try await loadAvailability(requestedDay)
            guard !Task.isCancelled, requestedDay == day else { return }
            availableByPeriod = result
            loadedDay = requestedDay
            if let time, let savedPeriod = ["Morning", "Afternoon", "Evening"].first(where: { result[$0]?.contains(time) == true }) {
                period = savedPeriod
            } else {
                time = nil
                if !pickedPeriod, let firstPeriod = ["Morning", "Afternoon", "Evening"].first(where: { result[$0]?.isEmpty == false }) {
                    period = firstPeriod
                }
            }
        } catch {
            guard !Task.isCancelled, requestedDay == day else { return }
            failedDay = requestedDay
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            Capsule().fill(Color(white: 0.80)).frame(width: 52, height: 4)
                .padding(.top, 7).padding(.bottom, 28).frame(maxWidth: .infinity)
                .contentShape(Rectangle())
                .gesture(DragGesture().onEnded { if $0.translation.height > 34 { onDismiss() } })
                .accessibilityHidden(true)
            Text("Schedule for later").font(.system(size: 16, weight: .semibold))
                .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 17)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 13) {
                    ForEach(days, id: \.self) { choice in
                        Button {
                            guard day != choice else { return }
                            day = choice
                            time = nil
                            pickedPeriod = false
                            let offset = days.firstIndex(of: choice) ?? 0
                            period = ["Morning", "Afternoon", "Evening"].first {
                                !ProntoScheduleCalendar.cartSlots(dayOffset: offset, period: $0).isEmpty
                            } ?? "Morning"
                        } label: {
                            Text(choice).font(.system(size: 14, weight: day == choice ? .bold : .medium))
                                .padding(.horizontal, 10).frame(minWidth: 86).frame(height: 35)
                                .background(day == choice ? ProntoStyle.brandWash : .white, in: RoundedRectangle(cornerRadius: 8))
                                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(day == choice ? ProntoStyle.brandBlue.opacity(0.5) : Color.black.opacity(0.10)))
                        }.buttonStyle(.plain).accessibilityAddTraits(day == choice ? .isSelected : [])
                    }
                }.padding(.horizontal, 17).padding(.vertical, 1)
            }.padding(.top, 14).padding(.bottom, 12)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 13) {
                        Text("Service start time").font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(ProntoStyle.muted).padding(.horizontal, 8)
                        periodPicker
                        if failedDay == day {
                            VStack(spacing: 8) {
                                Text("Couldn’t load available times.")
                                Button("Try again") { Task { await refreshAvailability() } }
                                    .foregroundStyle(ProntoStyle.brandBlue)
                            }
                            .frame(maxWidth: .infinity, minHeight: 58)
                        } else if loadAvailability != nil && loadedDay != day {
                            ProgressView().tint(ProntoStyle.brandBlue)
                                .frame(maxWidth: .infinity, minHeight: 58)
                                .accessibilityLabel("Loading available times")
                        } else if !slots.isEmpty {
                            slotGrid
                        } else {
                            soldOut
                        }
                    }
                    .padding(10).padding(.vertical, 3)
                    .background(.white, in: RoundedRectangle(cornerRadius: 18))
                    .shadow(color: Color.black.opacity(0.06), radius: 18, y: 9)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("NOTE").font(.system(size: 9, weight: .bold)).tracking(1.2)
                        Text("Professionals arrive within 30 minutes of the selected slot.").font(.system(size: 12))
                    }.foregroundStyle(ProntoStyle.muted).padding(.horizontal, 17)
                }.padding(13)
            }.background(ProntoStyle.canvas)

            Button {
                if canConfirm, let time { onConfirm(day, time) }
            } label: {
                Text("Confirm time").font(.system(size: 18, weight: .bold)).foregroundStyle(.white)
                    .frame(maxWidth: .infinity).frame(height: 56)
                    .background(canConfirm ? ProntoStyle.brandBlue : Color(white: 0.79), in: RoundedRectangle(cornerRadius: 13))
            }.disabled(!canConfirm)
                .padding(.horizontal, 13).padding(.top, 13).padding(.bottom, 46)
        }.foregroundStyle(ProntoStyle.ink).background(.white)
            .task(id: day) { await refreshAvailability() }
            .accessibilityAction(.escape, onDismiss)
    }

    private var periodPicker: some View {
        HStack(spacing: 0) {
            ForEach([("Morning", "sunrise"), ("Afternoon", "sun.max"), ("Evening", "moon")], id: \.0) { name, icon in
                Button { pickedPeriod = true; period = name; time = nil } label: {
                    Label(name, systemImage: icon).font(.system(size: 12, weight: .semibold))
                        .lineLimit(1).minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity).frame(height: 29)
                        .foregroundStyle(period == name ? .white : ProntoStyle.ink)
                        .background(period == name ? ProntoStyle.brandBlue : .clear, in: Capsule())
                }.buttonStyle(.plain).accessibilityAddTraits(period == name ? .isSelected : [])
            }
        }.padding(4).overlay(Capsule().strokeBorder(Color.black.opacity(0.08)))
    }

    private var slotGrid: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 9), count: 4), spacing: 9) {
            ForEach(slots, id: \.self) { choice in
                Button { time = choice } label: {
                    Text(choice).font(.system(size: 12, weight: .semibold)).frame(maxWidth: .infinity).frame(height: 38)
                        .background(time == choice ? ProntoStyle.brandWash : .white, in: RoundedRectangle(cornerRadius: 9))
                        .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(time == choice ? ProntoStyle.brandBlue.opacity(0.5) : Color.black.opacity(0.09)))
                        .overlay(alignment: .bottom) {
                            if choice == "10:30 am" {
                                Text("+₹10").font(.system(size: 10, weight: .bold)).foregroundStyle(.orange)
                                    .padding(.horizontal, 3).background(.white).offset(y: 5).accessibilityHidden(true)
                            }
                        }
                }.buttonStyle(.plain).accessibilityLabel(choice == "10:30 am" ? "\(choice), ₹10 surcharge" : choice)
                    .accessibilityAddTraits(time == choice ? .isSelected : [])
            }
        }
        .padding(10).padding(.bottom, 3)
        .overlay(RoundedRectangle(cornerRadius: 17).strokeBorder(Color.black.opacity(0.08)))
    }

    private var soldOut: some View {
        VStack(spacing: 8) {
            Image("CapturedScheduleSoldOut").resizable().scaledToFit().frame(width: 73, height: 63)
                .padding(.bottom, 15).accessibilityHidden(true)
            Text(day == "Today" ? "NO SLOTS AVAILABLE TODAY" : "FULLY BOOKED")
                .font(.system(size: 11, weight: .bold)).tracking(2.3).foregroundStyle(ProntoStyle.muted)
            Text(day == "Today" ? "More slots may open later today. Please check back." : "More slots open between 7–11 AM on the same day. Instant slots become available throughout the day.")
                .font(.system(size: 15, weight: .medium)).fixedSize(horizontal: false, vertical: true)
        }.multilineTextAlignment(.center).padding(.horizontal, 22).padding(.vertical, 23)
            .frame(maxWidth: .infinity)
    }
}

private struct WalletHeaderButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.foregroundStyle(.white).frame(width: 44, height: 44)
            .background(.black.opacity(configuration.isPressed ? 0.42 : 0.28), in: Circle())
    }
}

private struct LocalNotice: Identifiable {
    let id = UUID()
    let title: String
    let message: String
}

private struct HomeScrollOffsetKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

private struct ServicePhotoBehindNavigationKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

private struct ServiceNavigationScrollModifier: ViewModifier {
    @Binding var overPhoto: Bool
    @Binding var heroScrollOffset: CGFloat

    private func photoEndAtNavigation(width: CGFloat) -> CGFloat {
        width * (1073.0 / 1206.0) - (ProntoHostingController.active?.view.safeAreaInsets.top ?? 0) - 38
    }

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content.onScrollGeometryChange(for: CGFloat.self) { geometry in
                min(600, max(0, geometry.contentOffset.y + geometry.contentInsets.top))
            } action: { _, offset in
                heroScrollOffset = offset
            }.onScrollGeometryChange(for: Bool.self) { geometry in
                geometry.contentOffset.y + geometry.contentInsets.top < photoEndAtNavigation(width: geometry.containerSize.width)
            } action: { _, isOverPhoto in
                overPhoto = isOverPhoto
            }
        } else {
            content.coordinateSpace(name: "serviceDetailScroll")
                .onPreferenceChange(ServicePhotoBehindNavigationKey.self) { offset in
                    overPhoto = -offset < photoEndAtNavigation(width: UIScreen.main.bounds.width)
                }
        }
    }
}

private struct HomeScrollTrackingModifier: ViewModifier {
    @Binding var isScrolled: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content.onScrollGeometryChange(for: CGFloat.self) { geometry in
                geometry.contentOffset.y
            } action: { _, offset in
                isScrolled = offset > 75
            }
        } else {
            content.onPreferenceChange(HomeScrollOffsetKey.self) { isScrolled = $0 < -75 }
        }
    }
}

private struct SevamInformationPage: View {
    let title: String

    private var detail: String {
        switch title {
        case "About us":
            return "Sevam helps you explore home services and try scheduling, checkout and booking management."
        case "Privacy policy":
            return "This demo saves addresses, contact details and bookings in local app storage. Location access helps fill in an address. You can also enter an address manually."
        case "Verified demo terms":
            return "In this demo, consent applies to a simulated Verified booking. No professional is dispatched and the app does not record a visit."
        default:
            return "This version uses sample services and prices. Demo bookings do not schedule a visit or charge a payment."
        }
    }

    var body: some View {
        ScrollView {
            Text(detail)
                .font(ProntoType.font(15))
                .foregroundStyle(ProntoStyle.serviceBody)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(22)
        }
    }
}

private struct CircleBadge: View {
    let symbol: String
    let label: String?
    var foreground: Color = ProntoStyle.brandBlue
    var body: some View {
        VStack(spacing: 0) { Image(systemName: symbol).font(.system(size: 17, weight: .semibold)).frame(width: 43, height: 43).background(.white, in: Circle()); if let label { Text(label).font(.system(size: 9, weight: .black)).padding(.horizontal, 6).padding(.vertical, 2).background(.white, in: Capsule()).offset(y: -4) } }.foregroundStyle(foreground)
    }
}

private struct GridLines: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        for x in stride(from: CGFloat(-rect.height), through: rect.width, by: 30) { path.move(to: CGPoint(x: x, y: rect.height)); path.addLine(to: CGPoint(x: x + rect.height * 0.18, y: 0)) }
        for y in stride(from: CGFloat(80), through: rect.height, by: 80) { path.move(to: CGPoint(x: 0, y: y)); path.addLine(to: CGPoint(x: rect.width, y: y)) }
        return path
    }
}

private struct VerifiedJourneyConnector: Shape {
    func path(in rect: CGRect) -> Path {
        let width = rect.width
        let height = rect.height
        var path = Path()
        path.move(to: CGPoint(x: width * 0.23, y: height * 0.20))
        path.addCurve(
            to: CGPoint(x: width * 0.12, y: height * 0.52),
            control1: CGPoint(x: width * 0.20, y: height * 0.29),
            control2: CGPoint(x: width * 0.08, y: height * 0.37)
        )
        path.addCurve(
            to: CGPoint(x: width * 0.86, y: height * 0.68),
            control1: CGPoint(x: width * 0.10, y: height * 0.64),
            control2: CGPoint(x: width * 0.86, y: height * 0.60)
        )
        path.addCurve(
            to: CGPoint(x: width * 0.74, y: height * 0.90),
            control1: CGPoint(x: width * 0.90, y: height * 0.77),
            control2: CGPoint(x: width * 0.72, y: height * 0.81)
        )
        return path
    }
}

private struct WorkerIllustration: View {
    var body: some View {
        ZStack(alignment: .bottom) {
            Circle().fill(.white.opacity(0.12)).frame(width: 135, height: 135).offset(y: -24)
            VStack(spacing: 0) {
                ZStack { Circle().fill(Color(red: 0.71, green: 0.44, blue: 0.30)).frame(width: 55, height: 62); Ellipse().fill(Color(red: 0.08, green: 0.15, blue: 0.10)).frame(width: 65, height: 43).offset(y: -20); Circle().fill(Color(red: 0.70, green: 0.42, blue: 0.31)).frame(width: 38, height: 47).offset(y: 4); RoundedRectangle(cornerRadius: 9).fill(Color(red: 0.03, green: 0.36, blue: 0.23)).frame(width: 58, height: 20).offset(y: 20) }.frame(height: 75)
                ZStack { RoundedRectangle(cornerRadius: 20).fill(Color(red: 0.02, green: 0.22, blue: 0.60)).frame(width: 90, height: 93); Text("Sevam").font(.system(size: 10, weight: .bold)).foregroundStyle(.white).rotationEffect(.degrees(-7)); HStack { Ellipse().fill(Color(red: 0.92, green: 0.77, blue: 0.36)).frame(width: 30, height: 13).rotationEffect(.degrees(22)).offset(x: -55, y: 18); Ellipse().fill(Color(red: 0.92, green: 0.77, blue: 0.36)).frame(width: 30, height: 13).rotationEffect(.degrees(-22)).offset(x: 55, y: 18) } }
            }
            HStack(spacing: 6) { ForEach(0..<3) { _ in RoundedRectangle(cornerRadius: 3).fill(Color(red: 0.42, green: 0.24, blue: 0.12)).frame(width: 31, height: 31).overlay(Image(systemName: "spray.fill").font(.system(size: 16)).foregroundStyle(.white.opacity(0.75))) } }.padding(7).background(Color(red: 0.62, green: 0.35, blue: 0.18), in: RoundedRectangle(cornerRadius: 9)).overlay(alignment: .bottom) { RoundedRectangle(cornerRadius: 4).fill(Color(red: 0.84, green: 0.58, blue: 0.30)).frame(height: 6).padding(.horizontal, 4).padding(.bottom, 3) }.offset(y: 8)
        }.frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}



private struct ProntoGiftMask: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.addEllipse(in: CGRect(x: 0, y: 0, width: rect.width, height: rect.width))
        path.addRoundedRect(in: CGRect(x: rect.width * 0.08, y: rect.height * 0.65, width: rect.width * 0.84, height: rect.height * 0.35), cornerSize: CGSize(width: 8, height: 8))
        return path
    }
}

private struct SevamGatewaySignIn: View {
    let gateway: SevamGateway
    let onDone: () -> Void
    @State private var phone = ""
    @State private var sentTo: String?
    @State private var code = ""
    @State private var errorMessage: String?
    @State private var submitting = false

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Sign in to Sevam").font(ProntoType.font(20, .bold))
            if let sentTo {
                Text("Enter the code sent to \(sentTo).")
                TextField("Verification code", text: $code)
                    .keyboardType(.numberPad).textContentType(.oneTimeCode)
                    .textFieldStyle(.roundedBorder)
                Button("Use another number") { self.sentTo = nil; code = ""; errorMessage = nil }
                    .disabled(submitting)
            } else {
                Text("Enter your phone number, including the country code.")
                TextField("+91", text: $phone).keyboardType(.phonePad)
                    .textContentType(.telephoneNumber).textFieldStyle(.roundedBorder)
            }
            if let errorMessage { Text(errorMessage).foregroundStyle(.red) }
            Button(sentTo == nil ? "Send code" : "Verify code") { Task { await submit() } }
                .buttonStyle(.borderedProminent)
                .disabled(submitting || (sentTo == nil ? phone.isEmpty : code.isEmpty))
            if submitting { ProgressView() }
            Spacer()
        }.padding(22).tint(ProntoStyle.brandBlue)
    }

    @MainActor private func submit() async {
        submitting = true
        errorMessage = nil
        defer { submitting = false }
        let number = phone.filter { "+0123456789".contains($0) }
        do {
            if let sentTo {
                _ = try await gateway.verifyPhoneCode(phone: sentTo, code: code.trimmingCharacters(in: .whitespaces))
                onDone()
            } else {
                _ = try await gateway.requestPhoneCode(phone: number)
                sentTo = number
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

private struct SevamGatewayCheckoutPage: View {
    let gateway: SevamGateway
    let request: SevamGateway.CheckoutRequest?
    @Binding var pendingID: String
    let onDone: () -> Void
    let close: () -> Void
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("sevam.gatewayCheckoutAttempt") private var savedAttempt = ""
    @State private var checkout: SevamGateway.Checkout?
    @State private var submitting = false
    @State private var signedIn = false
    @State private var errorMessage: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Button(action: close) { Image(systemName: "arrow.left") }
                    .accessibilityLabel("Back").disabled(submitting)
                if signedIn {
                    Text("Checkout").font(ProntoType.font(21, .bold))
                    if let checkout {
                        Text("Total").font(ProntoType.font(15, .semibold))
                        Text((Decimal(checkout.totalPaise) / 100).formatted(.currency(code: "INR")))
                            .font(ProntoType.font(20, .semibold))
                        switch checkout.status {
                        case .awaitingPayment:
                            if let url = checkout.checkoutURL {
                                Button("Pay with Razorpay") { openURL(url) }
                                    .buttonStyle(.borderedProminent)
                            }
                            Button("Check payment status") { Task { await refresh() } }
                        case .processing:
                            Text("Your payment is being confirmed.")
                            Button("Check payment status") { Task { await refresh() } }
                        case .confirmed:
                            Text("Booking confirmed.")
                            Button("View bookings", action: onDone).buttonStyle(.borderedProminent)
                        case .expired, .failed, .cancelled:
                            Text("This checkout ended. You can request a new total.")
                            Button("Request a new total") {
                                pendingID = ""
                                savedAttempt = ""
                                self.checkout = nil
                            }
                        }
                    } else if !pendingID.isEmpty {
                        Button("Check previous checkout") { Task { await refresh() } }
                    } else if request != nil {
                        Text("Sevam will confirm the price and availability before payment.")
                        Button("Get checkout total") { Task { await create() } }.buttonStyle(.borderedProminent)
                    } else {
                        Text("The current selection cannot be quoted. Go back and check the service and time.")
                    }
                } else {
                    SevamGatewaySignIn(gateway: gateway) { signedIn = true }
                }
                if let errorMessage { Text(errorMessage).foregroundStyle(.red) }
                if submitting { ProgressView() }
            }.padding(22).frame(maxWidth: .infinity, alignment: .leading)
        }.tint(ProntoStyle.brandBlue)
            .task { signedIn = gateway.hasSession; await refresh() }
            .onChange(of: signedIn) { _, value in
                if value { Task { await refresh() } }
            }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { Task { await refresh() } }
            }
            .interactiveDismissDisabled(submitting)
    }

    @MainActor private func create() async {
        guard signedIn, !submitting, pendingID.isEmpty, let request else { return }
        submitting = true
        errorMessage = nil
        defer { submitting = false }
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.sortedKeys]
            let fingerprint = SHA256.hash(data: try encoder.encode(request)).map { String(format: "%02x", $0) }.joined()
            let stored = savedAttempt.split(separator: ":", maxSplits: 1).map(String.init)
            let requestID = stored.count == 2 && stored[0] == fingerprint ? stored[1] : UUID().uuidString
            savedAttempt = "\(fingerprint):\(requestID)"
            let response = try await gateway.createCheckout(.init(clientRequestID: requestID, mode: request.mode,
                startsAt: request.startsAt, address: request.address, items: request.items,
                passRequested: request.passRequested, verifiedRequested: request.verifiedRequested,
                tipPaise: request.tipPaise, couponCode: request.couponCode))
            pendingID = response.id
            apply(response)
        } catch {
            if error as? SevamGateway.Failure == .signInRequired { signedIn = false }
            errorMessage = error.localizedDescription
        }
    }

    @MainActor private func refresh() async {
        guard signedIn, !pendingID.isEmpty, !submitting else { return }
        submitting = true
        errorMessage = nil
        defer { submitting = false }
        do {
            apply(try await gateway.checkoutStatus(id: pendingID))
        } catch {
            if error as? SevamGateway.Failure == .signInRequired { signedIn = false }
            errorMessage = error.localizedDescription
        }
    }

    private func apply(_ result: SevamGateway.Checkout) {
        checkout = result
        if result.status == .confirmed {
            savedAttempt = ""
        }
    }
}

private struct SevamGatewayTracking: View {
    let gateway: SevamGateway
    let bookingID: String
    @State private var tracking: SevamGateway.Tracking?
    @State private var message: String?
    @State private var loading = false
    @State private var camera: MapCameraPosition = .automatic

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let tracking {
                Text(tracking.status.replacingOccurrences(of: "_", with: " ").capitalized)
                    .font(ProntoType.font(15, .semibold))
                if let eta = tracking.etaSeconds {
                    Text("Estimated arrival in \(Int(ceil(Double(eta) / 60))) min")
                }
                if tracking.professionalLocation != nil || !tracking.route.isEmpty {
                    Map(position: $camera) {
                        if let professional = tracking.professionalLocation {
                            Marker("Professional", coordinate: coordinate(professional))
                        }
                        if tracking.route.count > 1 {
                            MapPolyline(coordinates: tracking.route.map(coordinate))
                                .stroke(ProntoStyle.brandBlue, lineWidth: 4)
                        }
                    }.frame(height: 230).clipShape(RoundedRectangle(cornerRadius: 14))
                }
                Text("Updated \(tracking.updatedAt.formatted(date: .abbreviated, time: .shortened))")
                    .font(ProntoType.font(12)).foregroundStyle(ProntoStyle.muted)
            }
            if let message { Text(message).font(ProntoType.font(13)).foregroundStyle(ProntoStyle.muted) }
            Button(tracking == nil ? "Check arrival" : "Refresh arrival") {
                Task { await load() }
            }.disabled(loading)
        }
    }

    private func coordinate(_ point: SevamGateway.Coordinate) -> CLLocationCoordinate2D {
        .init(latitude: point.latitude, longitude: point.longitude)
    }

    @MainActor private func load() async {
        guard !loading else { return }
        loading = true
        message = nil
        defer { loading = false }
        do {
            tracking = try await gateway.tracking(bookingID: bookingID)
            camera = .automatic
        } catch {
            message = error.localizedDescription
        }
    }
}
