import Texts

/// What a token may be used for, in people's words and in the server's.
public enum Scope {
    public static func words(_ raw: String) -> String {
        switch raw {
        case "api": T.scopeApi
        case "read_api": T.scopeReadApi
        case "read_repository": T.scopeReadCode
        case "write_repository": T.scopeWriteCode
        case "read_registry": T.scopeReadImages
        case "write_registry": T.scopeWriteImages
        case "read_package_registry": T.scopeReadPackages
        case "write_package_registry": T.scopeWritePackages
        case "create_runner": T.scopeNewRunner
        case "manage_runner": T.scopeRunner
        case "ai_features": T.scopeDuo
        case "k8s_proxy": T.scopeCluster
        default: raw
        }
    }
}
