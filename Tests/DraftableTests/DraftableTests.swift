import Draftable
import Foundation
import Testing

// A sample value type that exercises each property kind `@Draftable` treats
// differently: required (no default), already-optional, and defaulted.
@Draftable
struct Contact: Equatable {
    var id: Int              // required  → optional in Draft, guarded by validated()
    var name: String         // required  → optional in Draft, guarded by validated()
    var nickname: String?    // optional  → carried through unchanged
    var tags: [String] = []  // defaulted → carried through, keeps its default
}

/// Codes a subset of itself: `blob` is an extraction artifact that travels beside the JSON rather than in it,
/// and `Marker` isn't `Codable` at all — so neither appears in `CodingKeys`, and the draft has to inherit that
/// list rather than synthesize one from its own properties.
@Draftable
struct Record: Codable, Equatable {
    var reference: String
    var issued: Date
    var note: String?
    var blob: Data?
    var marker: Marker = .unset

    enum CodingKeys: String, CodingKey {
        case reference, issued, note
    }
}

enum Marker: Equatable {
    case unset
    case set
}

@Draftable
struct Tag: Hashable {
    var label: String
}

/// No conformances at all — the draft's inheritance clause has to disappear rather than trail a colon.
@Draftable
struct Bare {
    var value: Int
}

protocol Labelled {
    var name: String { get }
}

/// `Labelled` is not something a draft could satisfy — its `name` is optional — so it must be left off.
@Draftable
struct Person: Labelled, Sendable {
    var name: String
}

@Suite("Draftable")
struct DraftableTests {
    @Test("A fresh draft is blank and does not validate")
    func freshDraftIsBlankAndIncomplete() {
        let draft = Contact.Draft()
        #expect(draft.id == nil)
        #expect(draft.name == nil)
        #expect(draft.nickname == nil)
        #expect(draft.tags == [])
        #expect(draft.validated() == nil)
    }

    @Test("validated() returns nil until every required field is present")
    func validatesOnlyWhenComplete() {
        var draft = Contact.Draft()
        draft.id = 7
        #expect(draft.validated() == nil)   // `name` still missing

        draft.name = "Ada"
        #expect(draft.validated() == Contact(id: 7, name: "Ada", nickname: nil, tags: []))
    }

    @Test("Optional and defaulted fields are carried into the rebuilt value")
    func carriesOptionalAndDefaultedFields() {
        var draft = Contact.Draft()
        draft.id = 1
        draft.name = "Grace"
        draft.nickname = "Amazing Grace"
        draft.tags = ["navy", "compilers"]

        #expect(draft.validated() == Contact(id: 1, name: "Grace", nickname: "Amazing Grace", tags: ["navy", "compilers"]))
    }

    @Test("A draft codes through the type's own CodingKeys, so both publish the same shape")
    func draftSharesTheTypesCodingKeys() throws {
        var draft = Record.Draft()
        draft.reference = "R-1"
        draft.issued = Date(timeIntervalSince1970: 0)
        draft.note = "kept"
        draft.blob = Data([0xFF])   // an artifact: excluded from the keys, so it must not reach the JSON

        let data = try JSONEncoder().encode(draft)
        let object = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(Set(object.keys) == ["reference", "issued", "note"])

        let record = try #require(draft.validated())
        let canonical = try #require(JSONSerialization.jsonObject(with: try JSONEncoder().encode(record)) as? [String: Any])
        #expect(Set(object.keys) == Set(canonical.keys))
    }

    @Test("A draft decodes back, leaving the excluded properties untouched")
    func draftRoundTrips() throws {
        var draft = Record.Draft()
        draft.reference = "R-2"
        draft.issued = Date(timeIntervalSince1970: 0)

        let decoded = try JSONDecoder().decode(Record.Draft.self, from: try JSONEncoder().encode(draft))
        #expect(decoded.reference == "R-2")
        #expect(decoded.blob == nil)
        #expect(decoded.marker == .unset)
    }

    @Test("A hashable type yields a hashable draft")
    func hashableTypeYieldsHashableDraft() {
        var first = Tag.Draft()
        first.label = "swift"
        var second = Tag.Draft()
        second.label = "swift"
        #expect(Set([first, second]).count == 1)
    }

    @Test("A type with no conformances still yields a working draft")
    func bareTypeYieldsPlainDraft() {
        var draft = Bare.Draft()
        #expect(draft.validated() == nil)
        draft.value = 3
        #expect(draft.validated()?.value == 3)
    }

    @Test("Conformances a draft could not satisfy are left off")
    func unsupportedConformancesAreNotMirrored() {
        #expect(!((Person.Draft() as Any) is any Labelled))
    }
}
