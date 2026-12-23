/// Logic without a screen. Its tests are in tests/core.
public func tapped(_ count: Int) -> String { "Tapped \(count) times" }

/// The same call everywhere; `platformName` comes from the folder of the platform being built.
public func welcome() -> String { "Swift on \(platformName)" }
