import SwiftSyntax
import SwiftSyntaxMacros

public enum DraftableMacro: MemberMacro {
    public static func expansion(
        of node: AttributeSyntax,
        providingMembersOf declaration: some DeclGroupSyntax,
        conformingTo protocols: [TypeSyntax],
        in context: some MacroExpansionContext
    ) throws -> [DeclSyntax] {
        guard let structDecl = declaration.as(StructDeclSyntax.self) else {
            throw MacroError("@Draftable can only be applied to a struct")
        }
        let typeName = structDecl.name.text

        var fieldLines: [String] = []
        var requiredNames: [String] = []
        var initArguments: [String] = []

        for member in structDecl.memberBlock.members {
            guard let variable = member.decl.as(VariableDeclSyntax.self) else { continue }
            if variable.modifiers.contains(where: { $0.name.tokenKind == .keyword(.static) }) { continue }

            for binding in variable.bindings {
                // Skip computed properties (those with a getter); keep stored ones (incl. observers).
                if let accessorBlock = binding.accessorBlock {
                    switch accessorBlock.accessors {
                    case .getter:
                        continue
                    case let .accessors(accessors):
                        if accessors.contains(where: { $0.accessorSpecifier.tokenKind == .keyword(.get) }) {
                            continue
                        }
                    }
                }

                guard let name = binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.text,
                      let type = binding.typeAnnotation?.type
                else {
                    continue
                }

                let typeText = type.trimmedDescription
                let isOptional = type.is(OptionalTypeSyntax.self)
                    || type.is(ImplicitlyUnwrappedOptionalTypeSyntax.self)

                if let initializer = binding.initializer {
                    // Defaulted → carried through unchanged.
                    fieldLines.append("public var \(name): \(typeText) = \(initializer.value.trimmedDescription)")
                    initArguments.append("\(name): \(name)")
                } else if isOptional {
                    // Already optional → carried through unchanged.
                    fieldLines.append("public var \(name): \(typeText)")
                    initArguments.append("\(name): \(name)")
                } else {
                    // Required → optionalized in the draft, guarded when rebuilding.
                    fieldLines.append("public var \(name): \(typeText)?")
                    requiredNames.append(name)
                    initArguments.append("\(name): \(name)")
                }
            }
        }

        let guardClause = requiredNames.isEmpty
            ? ""
            : "guard " + requiredNames.map { "let \($0)" }.joined(separator: ", ") + " else { return nil }\n            "

        let draft: DeclSyntax = """
        public struct Draft: Equatable, Sendable {
            \(raw: fieldLines.joined(separator: "\n    "))

            public init() {}

            public func validated() -> \(raw: typeName)? {
                \(raw: guardClause)return \(raw: typeName)(
                    \(raw: initArguments.joined(separator: ",\n            "))
                )
            }
        }
        """

        return [draft]
    }
}

struct MacroError: Error, CustomStringConvertible {
    let description: String
    init(_ description: String) { self.description = description }
}
