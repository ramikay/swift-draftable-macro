import SwiftSyntax
import SwiftSyntaxMacros

public enum DraftableMacro: MemberMacro {
    /// The conformances a generated `Draft` can honour: the compiler synthesizes each of these from the draft's
    /// own stored properties, or — for `Sendable` — derives it. Anything else the annotated type conforms to is
    /// its author's own to satisfy, and cannot be mirrored onto a type they never wrote.
    static let mirrorable: Set<String> = [
        "Codable", "Decodable", "Encodable", "Equatable", "Hashable", "Sendable"
    ]

    static let codingProtocols: Set<String> = ["Codable", "Decodable", "Encodable"]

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

        let conformances = structDecl.mirroredConformances
        let inheritance = conformances.isEmpty ? "" : ": " + conformances.joined(separator: ", ")

        // The draft carries properties the type's own `CodingKeys` deliberately leaves out, so it has to code
        // through that same list: synthesizing keys from the draft's own properties would publish a different
        // shape, and would fail outright on anything the type omitted precisely because it isn't codable.
        let forwardsCodingKeys = structDecl.declaresCodingKeys
            && conformances.contains { codingProtocols.contains($0.unqualified) }
        let codingKeys = forwardsCodingKeys ? "typealias CodingKeys = \(typeName).CodingKeys\n\n    " : ""

        let draft: DeclSyntax = """
        public struct Draft\(raw: inheritance) {
            \(raw: codingKeys)\(raw: fieldLines.joined(separator: "\n    "))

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

private extension DeclGroupSyntax {
    /// The type's own conformances, narrowed to the ones a generated draft can carry. Kept as written, so
    /// `Swift.Equatable` is matched by its last component and re-emitted qualified.
    var mirroredConformances: [String] {
        inheritanceClause?.inheritedTypes
            .map { $0.type.trimmedDescription }
            .filter { DraftableMacro.mirrorable.contains($0.unqualified) } ?? []
    }

    /// Whether the type nests its own `CodingKeys`, as an enum or as an alias to one.
    var declaresCodingKeys: Bool {
        memberBlock.members.contains { member in
            if let enumDecl = member.decl.as(EnumDeclSyntax.self) {
                return enumDecl.name.text == "CodingKeys"
            }
            if let alias = member.decl.as(TypeAliasDeclSyntax.self) {
                return alias.name.text == "CodingKeys"
            }
            return false
        }
    }
}

private extension String {
    /// The last component of a dotted type name — `Swift.Equatable` names the same protocol as `Equatable`.
    var unqualified: String {
        split(separator: ".").last.map(String.init) ?? self
    }
}

struct MacroError: Error, CustomStringConvertible {
    let description: String
    init(_ description: String) { self.description = description }
}
