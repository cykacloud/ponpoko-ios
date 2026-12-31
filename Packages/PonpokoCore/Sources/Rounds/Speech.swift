import Foundation
import Texts
import Vault

extension Tongues {
    /// Where the app and its widgets both see them, and in the app's own folder when there is no such place.
    public static let here: Tongues = {
        let folder = (Common.shared?.folder ?? .applicationSupportDirectory.appending(path: "Ponpoko")).appending(path: "Languages")
        #if DEBUG
        // a portal on this computer signs with a key of its own
        if let own = ProcessInfo.processInfo.environment["PONPOKO_PACK_KEY"].flatMap({ Data(base64Encoded: $0) }) { return Tongues(folder, key: own) }
        #endif
        return Tongues(folder)
    }()

    /// Every process begins with this, and a widget with every look: the language may have been changed in the app since.
    public func settle() {
        if chosen == nil, T.language == Lexicon.preferred() { return }
        T.speak(lexicon())
    }
}
