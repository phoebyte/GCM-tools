import Foundation

struct Issue: LocalizedError {
    let message: String
    init(_ s: String) { message = s }
    var errorDescription: String? { message }
}

struct Drive: Identifiable, Equatable {
    let id: String
    let token: UInt64
    let uuid: String
    let model: String
    let bytes: Int64
    var volume: String
    var mount: String
    let format: String
    let block: String?
    var size: String { ByteCountFormatter.string(fromByteCount:bytes,countStyle:.decimal) }
    func sameDevice(_ other: Drive) -> Bool {
        id == other.id && token != 0 && token == other.token && uuid == other.uuid && format == other.format
    }
}

struct Plan {
    let drive: Drive
    let name: String
    static func label(_ raw: String, _ n: Int?) -> String? {
        let s = raw.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !s.isEmpty, !s.hasPrefix("."), s.utf16.count <= 80,
              s.rangeOfCharacter(from: .controlCharacters) == nil,
              !s.contains("/"), !s.contains(":") else {return nil}
        guard let n else {return s}
        return (1...999).contains(n) ? s + String(format:"_%03d",n) : nil
    }
    func problem(_ live: [Drive]) -> String? {
        guard Plan.label(name,nil) == name || (name.utf16.count <= 84 && name.range(of:#"_[0-9]{3}$"#,options:.regularExpression) != nil && Plan.label(String(name.dropLast(4)),nil) == String(name.dropLast(4))) else { return "Check the new name." }
        guard drive.block == nil, drive.token != 0, live.filter({$0.id == drive.id}) == [drive] else {return "Drive changed. Select again."}
        if drive.volume == name { return "This volume already has that name." }
        if live.contains(where: {$0.id != drive.id && $0.volume.caseInsensitiveCompare(name) == .orderedSame}) {return "Name in use. Choose another name or number."}
        if drive.format.lowercased() == "exfat" && name.utf16.count > 15 {return "ExFAT names are limited to 15 characters."}
        if drive.format.lowercased() == "msdos" && name.utf16.count > 11 {return "FAT names are limited to 11 characters."}
        return nil
    }
}
