#if os(macOS)
import CoreWLAN
import WSCore

public enum SecurityMapping {
    public static func map(_ security: CWSecurity) -> WiFiSecurity {
        switch security {
        case .none: .open
        case .WEP, .dynamicWEP: .wep
        case .wpaPersonal, .wpaPersonalMixed: .wpaPersonal
        case .wpa2Personal, .personal: .wpa2Personal
        case .wpa3Personal: .wpa3Personal
        case .wpa3Transition: .wpa2wpa3Transition
        case .wpaEnterprise, .wpaEnterpriseMixed: .wpaEnterprise
        case .wpa2Enterprise, .enterprise: .wpa2Enterprise
        case .wpa3Enterprise: .wpa3Enterprise
        default: .unknown  // .unknown, OWE and future modes
        }
    }

    /// Strongest first: the first mode the scanned AP supports wins.
    private static let scanOrder: [CWSecurity] = [
        .wpa3Enterprise, .wpa2Enterprise, .enterprise, .wpaEnterprise, .wpaEnterpriseMixed,
        .wpa3Transition, .wpa3Personal, .wpa2Personal, .personal, .wpaPersonal, .wpaPersonalMixed,
        .dynamicWEP, .WEP, .none,
    ]

    /// For `CWNetwork`, which only offers `supportsSecurity(_:)`.
    public static func mapScan(supports: (CWSecurity) -> Bool) -> WiFiSecurity {
        scanOrder.first(where: supports).map(map) ?? .unknown
    }
}
#endif
