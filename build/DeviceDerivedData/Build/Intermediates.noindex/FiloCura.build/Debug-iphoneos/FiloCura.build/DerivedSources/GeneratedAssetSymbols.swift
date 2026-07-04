import Foundation
#if canImport(AppKit)
import AppKit
#endif
#if canImport(UIKit)
import UIKit
#endif
#if canImport(SwiftUI)
import SwiftUI
#endif
#if canImport(DeveloperToolsSupport)
import DeveloperToolsSupport
#endif

#if SWIFT_PACKAGE
private let resourceBundle = Foundation.Bundle.module
#else
private class ResourceBundleClass {}
private let resourceBundle = Foundation.Bundle(for: ResourceBundleClass.self)
#endif

// MARK: - Color Symbols -

@available(iOS 17.0, macOS 14.0, tvOS 17.0, watchOS 10.0, *)
extension DeveloperToolsSupport.ColorResource {

}

// MARK: - Image Symbols -

@available(iOS 17.0, macOS 14.0, tvOS 17.0, watchOS 10.0, *)
extension DeveloperToolsSupport.ImageResource {

    /// The "FiloCuraLogoHorizontal" asset catalog image resource.
    static let filoCuraLogoHorizontal = DeveloperToolsSupport.ImageResource(name: "FiloCuraLogoHorizontal", bundle: resourceBundle)

    /// The "FiloCuraMark" asset catalog image resource.
    static let filoCuraMark = DeveloperToolsSupport.ImageResource(name: "FiloCuraMark", bundle: resourceBundle)

    /// The "OnboardingAgenda" asset catalog image resource.
    static let onboardingAgenda = DeveloperToolsSupport.ImageResource(name: "OnboardingAgenda", bundle: resourceBundle)

    /// The "OnboardingAreas" asset catalog image resource.
    static let onboardingAreas = DeveloperToolsSupport.ImageResource(name: "OnboardingAreas", bundle: resourceBundle)

    /// The "OnboardingFamily" asset catalog image resource.
    static let onboardingFamily = DeveloperToolsSupport.ImageResource(name: "OnboardingFamily", bundle: resourceBundle)

    /// The "OnboardingMedications" asset catalog image resource.
    static let onboardingMedications = DeveloperToolsSupport.ImageResource(name: "OnboardingMedications", bundle: resourceBundle)

    /// The "OnboardingUpdates" asset catalog image resource.
    static let onboardingUpdates = DeveloperToolsSupport.ImageResource(name: "OnboardingUpdates", bundle: resourceBundle)

    /// The "SpaceCreationOnboarding1" asset catalog image resource.
    static let spaceCreationOnboarding1 = DeveloperToolsSupport.ImageResource(name: "SpaceCreationOnboarding1", bundle: resourceBundle)

    /// The "SpaceCreationOnboarding2" asset catalog image resource.
    static let spaceCreationOnboarding2 = DeveloperToolsSupport.ImageResource(name: "SpaceCreationOnboarding2", bundle: resourceBundle)

    /// The "SpaceCreationOnboarding3" asset catalog image resource.
    static let spaceCreationOnboarding3 = DeveloperToolsSupport.ImageResource(name: "SpaceCreationOnboarding3", bundle: resourceBundle)

    /// The "SpaceCreationOnboarding4" asset catalog image resource.
    static let spaceCreationOnboarding4 = DeveloperToolsSupport.ImageResource(name: "SpaceCreationOnboarding4", bundle: resourceBundle)

}

// MARK: - Color Symbol Extensions -

#if canImport(AppKit)
@available(macOS 14.0, *)
@available(macCatalyst, unavailable)
extension AppKit.NSColor {

}
#endif

#if canImport(UIKit)
@available(iOS 17.0, tvOS 17.0, *)
@available(watchOS, unavailable)
extension UIKit.UIColor {

}
#endif

#if canImport(SwiftUI)
@available(iOS 17.0, macOS 14.0, tvOS 17.0, watchOS 10.0, *)
extension SwiftUI.Color {

}

@available(iOS 17.0, macOS 14.0, tvOS 17.0, watchOS 10.0, *)
extension SwiftUI.ShapeStyle where Self == SwiftUI.Color {

}
#endif

// MARK: - Image Symbol Extensions -

#if canImport(AppKit)
@available(macOS 14.0, *)
@available(macCatalyst, unavailable)
extension AppKit.NSImage {

    /// The "FiloCuraLogoHorizontal" asset catalog image.
    static var filoCuraLogoHorizontal: AppKit.NSImage {
#if !targetEnvironment(macCatalyst)
        .init(resource: .filoCuraLogoHorizontal)
#else
        .init()
#endif
    }

    /// The "FiloCuraMark" asset catalog image.
    static var filoCuraMark: AppKit.NSImage {
#if !targetEnvironment(macCatalyst)
        .init(resource: .filoCuraMark)
#else
        .init()
#endif
    }

    /// The "OnboardingAgenda" asset catalog image.
    static var onboardingAgenda: AppKit.NSImage {
#if !targetEnvironment(macCatalyst)
        .init(resource: .onboardingAgenda)
#else
        .init()
#endif
    }

    /// The "OnboardingAreas" asset catalog image.
    static var onboardingAreas: AppKit.NSImage {
#if !targetEnvironment(macCatalyst)
        .init(resource: .onboardingAreas)
#else
        .init()
#endif
    }

    /// The "OnboardingFamily" asset catalog image.
    static var onboardingFamily: AppKit.NSImage {
#if !targetEnvironment(macCatalyst)
        .init(resource: .onboardingFamily)
#else
        .init()
#endif
    }

    /// The "OnboardingMedications" asset catalog image.
    static var onboardingMedications: AppKit.NSImage {
#if !targetEnvironment(macCatalyst)
        .init(resource: .onboardingMedications)
#else
        .init()
#endif
    }

    /// The "OnboardingUpdates" asset catalog image.
    static var onboardingUpdates: AppKit.NSImage {
#if !targetEnvironment(macCatalyst)
        .init(resource: .onboardingUpdates)
#else
        .init()
#endif
    }

    /// The "SpaceCreationOnboarding1" asset catalog image.
    static var spaceCreationOnboarding1: AppKit.NSImage {
#if !targetEnvironment(macCatalyst)
        .init(resource: .spaceCreationOnboarding1)
#else
        .init()
#endif
    }

    /// The "SpaceCreationOnboarding2" asset catalog image.
    static var spaceCreationOnboarding2: AppKit.NSImage {
#if !targetEnvironment(macCatalyst)
        .init(resource: .spaceCreationOnboarding2)
#else
        .init()
#endif
    }

    /// The "SpaceCreationOnboarding3" asset catalog image.
    static var spaceCreationOnboarding3: AppKit.NSImage {
#if !targetEnvironment(macCatalyst)
        .init(resource: .spaceCreationOnboarding3)
#else
        .init()
#endif
    }

    /// The "SpaceCreationOnboarding4" asset catalog image.
    static var spaceCreationOnboarding4: AppKit.NSImage {
#if !targetEnvironment(macCatalyst)
        .init(resource: .spaceCreationOnboarding4)
#else
        .init()
#endif
    }

}
#endif

#if canImport(UIKit)
@available(iOS 17.0, tvOS 17.0, *)
@available(watchOS, unavailable)
extension UIKit.UIImage {

    /// The "FiloCuraLogoHorizontal" asset catalog image.
    static var filoCuraLogoHorizontal: UIKit.UIImage {
#if !os(watchOS)
        .init(resource: .filoCuraLogoHorizontal)
#else
        .init()
#endif
    }

    /// The "FiloCuraMark" asset catalog image.
    static var filoCuraMark: UIKit.UIImage {
#if !os(watchOS)
        .init(resource: .filoCuraMark)
#else
        .init()
#endif
    }

    /// The "OnboardingAgenda" asset catalog image.
    static var onboardingAgenda: UIKit.UIImage {
#if !os(watchOS)
        .init(resource: .onboardingAgenda)
#else
        .init()
#endif
    }

    /// The "OnboardingAreas" asset catalog image.
    static var onboardingAreas: UIKit.UIImage {
#if !os(watchOS)
        .init(resource: .onboardingAreas)
#else
        .init()
#endif
    }

    /// The "OnboardingFamily" asset catalog image.
    static var onboardingFamily: UIKit.UIImage {
#if !os(watchOS)
        .init(resource: .onboardingFamily)
#else
        .init()
#endif
    }

    /// The "OnboardingMedications" asset catalog image.
    static var onboardingMedications: UIKit.UIImage {
#if !os(watchOS)
        .init(resource: .onboardingMedications)
#else
        .init()
#endif
    }

    /// The "OnboardingUpdates" asset catalog image.
    static var onboardingUpdates: UIKit.UIImage {
#if !os(watchOS)
        .init(resource: .onboardingUpdates)
#else
        .init()
#endif
    }

    /// The "SpaceCreationOnboarding1" asset catalog image.
    static var spaceCreationOnboarding1: UIKit.UIImage {
#if !os(watchOS)
        .init(resource: .spaceCreationOnboarding1)
#else
        .init()
#endif
    }

    /// The "SpaceCreationOnboarding2" asset catalog image.
    static var spaceCreationOnboarding2: UIKit.UIImage {
#if !os(watchOS)
        .init(resource: .spaceCreationOnboarding2)
#else
        .init()
#endif
    }

    /// The "SpaceCreationOnboarding3" asset catalog image.
    static var spaceCreationOnboarding3: UIKit.UIImage {
#if !os(watchOS)
        .init(resource: .spaceCreationOnboarding3)
#else
        .init()
#endif
    }

    /// The "SpaceCreationOnboarding4" asset catalog image.
    static var spaceCreationOnboarding4: UIKit.UIImage {
#if !os(watchOS)
        .init(resource: .spaceCreationOnboarding4)
#else
        .init()
#endif
    }

}
#endif

// MARK: - Thinnable Asset Support -

@available(iOS 17.0, macOS 14.0, tvOS 17.0, watchOS 10.0, *)
@available(watchOS, unavailable)
extension DeveloperToolsSupport.ColorResource {

    private init?(thinnableName: Swift.String, bundle: Foundation.Bundle) {
#if canImport(AppKit) && os(macOS)
        if AppKit.NSColor(named: NSColor.Name(thinnableName), bundle: bundle) != nil {
            self.init(name: thinnableName, bundle: bundle)
        } else {
            return nil
        }
#elseif canImport(UIKit) && !os(watchOS)
        if UIKit.UIColor(named: thinnableName, in: bundle, compatibleWith: nil) != nil {
            self.init(name: thinnableName, bundle: bundle)
        } else {
            return nil
        }
#else
        return nil
#endif
    }

}

#if canImport(UIKit)
@available(iOS 17.0, tvOS 17.0, *)
@available(watchOS, unavailable)
extension UIKit.UIColor {

    private convenience init?(thinnableResource: DeveloperToolsSupport.ColorResource?) {
#if !os(watchOS)
        if let resource = thinnableResource {
            self.init(resource: resource)
        } else {
            return nil
        }
#else
        return nil
#endif
    }

}
#endif

#if canImport(SwiftUI)
@available(iOS 17.0, macOS 14.0, tvOS 17.0, watchOS 10.0, *)
extension SwiftUI.Color {

    private init?(thinnableResource: DeveloperToolsSupport.ColorResource?) {
        if let resource = thinnableResource {
            self.init(resource)
        } else {
            return nil
        }
    }

}

@available(iOS 17.0, macOS 14.0, tvOS 17.0, watchOS 10.0, *)
extension SwiftUI.ShapeStyle where Self == SwiftUI.Color {

    private init?(thinnableResource: DeveloperToolsSupport.ColorResource?) {
        if let resource = thinnableResource {
            self.init(resource)
        } else {
            return nil
        }
    }

}
#endif

@available(iOS 17.0, macOS 14.0, tvOS 17.0, watchOS 10.0, *)
@available(watchOS, unavailable)
extension DeveloperToolsSupport.ImageResource {

    private init?(thinnableName: Swift.String, bundle: Foundation.Bundle) {
#if canImport(AppKit) && os(macOS)
        if bundle.image(forResource: NSImage.Name(thinnableName)) != nil {
            self.init(name: thinnableName, bundle: bundle)
        } else {
            return nil
        }
#elseif canImport(UIKit) && !os(watchOS)
        if UIKit.UIImage(named: thinnableName, in: bundle, compatibleWith: nil) != nil {
            self.init(name: thinnableName, bundle: bundle)
        } else {
            return nil
        }
#else
        return nil
#endif
    }

}

#if canImport(AppKit)
@available(macOS 14.0, *)
@available(macCatalyst, unavailable)
extension AppKit.NSImage {

    private convenience init?(thinnableResource: DeveloperToolsSupport.ImageResource?) {
#if !targetEnvironment(macCatalyst)
        if let resource = thinnableResource {
            self.init(resource: resource)
        } else {
            return nil
        }
#else
        return nil
#endif
    }

}
#endif

#if canImport(UIKit)
@available(iOS 17.0, tvOS 17.0, *)
@available(watchOS, unavailable)
extension UIKit.UIImage {

    private convenience init?(thinnableResource: DeveloperToolsSupport.ImageResource?) {
#if !os(watchOS)
        if let resource = thinnableResource {
            self.init(resource: resource)
        } else {
            return nil
        }
#else
        return nil
#endif
    }

}
#endif

