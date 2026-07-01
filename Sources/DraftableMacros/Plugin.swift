import SwiftCompilerPlugin
import SwiftSyntaxMacros

@main
struct DraftableMacrosPlugin: CompilerPlugin {
    let providingMacros: [Macro.Type] = [DraftableMacro.self]
}
