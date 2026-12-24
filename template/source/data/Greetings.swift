import Core

/// Where the app's data comes from: network, database, files. Screens know only the protocol, so a test can hand them another one.
public protocol GreetingRepository {
    func greeting() -> String
}

public struct LocalGreetings: GreetingRepository {
    public init() {}
    public func greeting() -> String { welcome() }
}
