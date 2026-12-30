import Foundation

/// Everything read from the chip. Values are kept exactly as the card stores them, except dates.
public struct CardDocument: Equatable {
    public enum Kind: String {
        case residencePermit = "RP"
        case foreignerID = "IF"
        case citizenID = "ID"
    }

    public var kind: Kind = .residencePermit

    public var surname = ""
    public var givenName = ""
    public var parentName = ""
    public var nationality = ""
    public var dateOfBirth = ""
    public var placeOfBirth = ""
    public var communityOfBirth = ""
    public var stateOfBirth = ""
    public var sex = ""
    public var personalNumber = ""
    public var purposeOfStay = ""
    public var note = ""

    public var state = ""
    public var community = ""
    public var place = ""
    public var street = ""
    public var houseNumber = ""
    public var houseLetter = ""
    public var entrance = ""
    public var floor = ""
    public var apartment = ""
    public var addressDate = ""
    public var addressLabel = ""

    public var documentName = ""
    public var issuer = ""
    public var documentNumber = ""
    public var issuingDate = ""
    public var expiryDate = ""

    public var photo: Data?
    public var photoExtension = "jpg"
    public var warnings: [ReadWarning] = []

    public init() {}

    public var fullPlaceOfBirth: String {
        joined([placeOfBirth, communityOfBirth, stateOfBirth])
    }

    public var fullAddress: String {
        var line = street
        if !(houseNumber + houseLetter + entrance).isEmpty {
            line += " " + houseNumber + houseLetter
            if !floor.isEmpty { line += "/" + floor }
            if !apartment.isEmpty { line += "/" + apartment }
        }
        let address = joined([place, community, line])
        return kind == .foreignerID ? joined([state, address]) : address
    }

    private func joined(_ parts: [String]) -> String {
        parts.filter { !$0.isEmpty }.joined(separator: ", ")
    }

    /// Sample data for previews and tests. Not a real person.
    public static var sample: CardDocument {
        var d = CardDocument()
        d.surname = "PETROV"
        d.givenName = "IVAN"
        d.nationality = "RUSKA FEDERACIJA"
        d.dateOfBirth = "01.02.1990."
        d.placeOfBirth = "MURMANSK"
        d.stateOfBirth = "RUSKA FEDERACIJA"
        d.sex = "M"
        d.personalNumber = "0000000000000"
        d.purposeOfStay = "RAD - ZAPOŠLJAVANJE"
        d.note = "JEDINSTVENA DOZVOLA"
        d.state = "SRBIJA"
        d.community = "NOVI SAD"
        d.place = "NOVI SAD"
        d.street = "PRIMER ULICA"
        d.houseNumber = "12"
        d.houseLetter = "A"
        d.floor = "3"
        d.apartment = "7"
        d.addressDate = "15.03.2026."
        d.documentName = "DOZVOLA ZA PRIVREMENI BORAVAK I RAD"
        d.issuer = "MUP R SRBIJE"
        d.documentNumber = "000000000"
        d.issuingDate = "10.01.2026."
        d.expiryDate = "10.01.2029."
        return d
    }
}

public enum ReadWarning: Equatable {
    /// Part of the text data could not be read.
    case incompleteData(detail: String)
    /// The photo file could not be read.
    case photoUnreadable(detail: String)
    /// The photo file was read, but its format is unknown.
    case photoUnknownFormat(detail: String)
}
