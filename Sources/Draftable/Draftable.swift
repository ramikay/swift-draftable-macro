/// Generates a nested `Draft` type with every required (non-optional, no-default) stored property
/// made optional, plus `Draft.validated()` that rebuilds the canonical value when all required
/// fields are present. Already-optional and defaulted properties are carried through as-is.
///
/// The draft mirrors whichever of `Codable`, `Decodable`, `Encodable`, `Equatable`, `Hashable` and `Sendable`
/// the type itself declares — the conformances the compiler can derive from the draft's own properties — and
/// nothing else.
@attached(member, names: named(Draft))
public macro Draftable() = #externalMacro(module: "DraftableMacros", type: "DraftableMacro")
