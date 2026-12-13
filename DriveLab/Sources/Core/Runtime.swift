import Foundation

public enum Runtime {
    /// "extensão" quando o código roda na extensão de widgets, "app" no app.
    public static var process: String { Bundle.main.bundleURL.pathExtension == "appex" ? "extensão" : "app" }
}
