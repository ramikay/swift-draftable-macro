/// Generates a nested `Draft` type with every required (non-optional, no-default) stored property
/// made optional, plus `Draft.validated()` that rebuilds the canonical value when all required
/// fields are present. Already-optional and defaulted properties are carried through as-is.
@attached(member, names: named(Draft))
public macro Draftable() = #externalMacro(module: "DraftableMacros", type: "DraftableMacro")
