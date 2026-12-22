import Foundation
import IOKit

struct Issue: LocalizedError {
    let message: String
    init(_ s: String) { message = s }
    var errorDescription: String? { message }
}
struct Drive: Identifiable, Equatable {
    let id: String
    let token: UInt64
    let model: String
    let bytes: Int64
    let volume: String
    let partition: String
    let uuid: String
    let format: String
    let block: String?
    var size: String { ByteCountFormatter.string(fromByteCount: bytes, countStyle: .decimal) }
}
struct Plan: Identifiable, Equatable {
    let drive: Drive
    let name: String
    var id: String { drive.id }
    var phrase: String { "ERASE " + id }
    static func label(_ raw: String, _ n: Int) -> String? {
        let s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty, s.utf16.count <= 80, !s.hasPrefix("."), !s.hasPrefix("-"),
              s.range(of: #"[^\p{L}\p{M}\p{N} _().-]"#, options: .regularExpression) == nil,
              n > 0, n < 1000 else { return nil }
        return s + String(format: "_%03d", n)
    }
    func authorized(_ checked: Bool, _ input: String, _ live: [Drive]) -> Bool {
        checked && input == phrase && drive.block == nil && drive.token != 0 &&
        live.filter { $0.id == drive.id } == [drive] &&
        !live.contains { $0.volume.caseInsensitiveCompare(name) == .orderedSame }
    }
}
typealias Info = [String:Any]
enum Disk {
    static func run(_ args: [String]) throws -> Data {
        let p = Process(), pipe = Pipe()
        p.executableURL = URL(fileURLWithPath: "/usr/sbin/diskutil")
        p.arguments = args
        p.standardOutput = pipe
        p.standardError = pipe
        try p.run()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        guard p.terminationStatus == 0 else {
            throw Issue(String(decoding: data.suffix(350), as: UTF8.self))
        }
        return data
    }
    static func plist(_ args: [String]) throws -> Info {
        guard let d = try PropertyListSerialization.propertyList(from: run(args), format: nil) as? Info
        else { throw Issue("Couldn’t read the disk information.") }
        return d
    }
    static func token(_ id: String) -> UInt64 {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOBSDNameMatching(kIOMainPortDefault, 0, id))
        guard service != 0 else { return 0 }
        defer { IOObjectRelease(service) }
        var number: UInt64 = 0
        guard IORegistryEntryGetRegistryEntryID(service, &number) == KERN_SUCCESS else { return 0 }
        return number
    }
    static func safeHardware(_ w: Info, id: String) -> Bool {
        w["DeviceIdentifier"] as? String == id &&
        w["Whole"] as? Bool == true && w["Internal"] as? Bool == false &&
        w["Writable"] as? Bool == true && w["VirtualOrPhysical"] as? String == "Physical" &&
        ["USB","Thunderbolt","PCI-Express","FireWire","SATA"].contains(w["BusProtocol"] as? String ?? "") &&
        w["OSInternalMedia"] as? Bool != true && w["RAIDSetUUID"] == nil
    }
    static func empty(_ files: [String]) -> Bool {
        let metadata: Set<String> = [".Spotlight-V100",".Trashes",".fseventsd",".DS_Store"]
        return files.allSatisfy { metadata.contains($0) }
    }
    static func inspect(_ row: Info, id: String) -> Drive {
        let start = token(id)
        var model = "External disk", title = "", part = "", uuid = "", fs = ""
        let size = (row["Size"] as? NSNumber)?.int64Value ?? 0
        func result(_ block: String?) -> Drive {
            Drive(id:id, token:start, model:model, bytes:size, volume:title, partition:part, uuid:uuid, format:fs, block:block)
        }
        do {
            let w = try plist(["info","-plist",id])
            model = (w["MediaName"] as? String) ?? model
            guard start != 0, size > 0, safeHardware(w,id:id) else { return result("Hardware identity or write access unverified") }
            guard let parts = row["Partitions"] as? [Info] else { return result("No readable partition map") }
            let main = parts.filter { $0["Content"] as? String != "EFI" }
            guard main.count == 1, parts.count <= 2, let first = main.first,
                  let child = first["DeviceIdentifier"] as? String,
                  child.range(of: "^" + id + "s[0-9]+$", options: .regularExpression) != nil,
                  Double((first["Size"] as? NSNumber)?.int64Value ?? 0) >= Double(size)*0.95
            else { return result("Requires one full-size data partition") }
            part = child
            let v = try plist(["info","-plist",child])
            title = v["VolumeName"] as? String ?? ""
            uuid = v["VolumeUUID"] as? String ?? v["DiskUUID"] as? String ?? ""
            fs = v["FilesystemType"] as? String ?? ""
            guard v["ParentWholeDisk"] as? String == id, v["DeviceIdentifier"] as? String == child,
                  v["Internal"] as? Bool == false, v["Writable"] as? Bool == true,
                  ["exfat","msdos","hfs"].contains(fs.lowercased()),
                  !title.isEmpty, let path = v["MountPoint"] as? String,
                  URL(fileURLWithPath:path).deletingLastPathComponent().path == "/Volumes",
                  v["Encrypted"] as? Bool != true, v["BooterDeviceIdentifier"] == nil
            else { return result("Needs a mounted, writable ExFAT, FAT or HFS+ volume") }
            if v["Journaled"] as? Bool == true || v["FilesystemName"] as? String == "Journaled HFS+" { fs = "JHFS+" }
            let files = try FileManager.default.contentsOfDirectory(atPath:path)
            if files.contains(".Trashes") {
                let trash = path + "/.Trashes/" + String(getuid())
                if FileManager.default.fileExists(atPath:trash) {
                    guard try FileManager.default.contentsOfDirectory(atPath:trash).isEmpty else {
                        return result("Trash contains files • protected")
                    }
                }
            }
            guard empty(files) else { return result("Files or folders found • protected") }
            if title.range(of: #"_[0-9]{3}$"#, options:.regularExpression) != nil {
                return result("Already numbered • protected")
            }
            guard token(id) == start else { return result("Connection changed") }
            return result(nil)
        } catch { return result("Can’t inspect this disk • protected") }
    }
    static func scan() throws -> [Drive] {
        let data = try plist(["list","-plist","external","physical"])
        guard let list = data["AllDisksAndPartitions"] as? [Info] else { throw Issue("Disk list unavailable.") }
        return list.compactMap { row in
            guard let id = row["DeviceIdentifier"] as? String,
                  id.range(of: #"^disk[1-9][0-9]*$"#,options:.regularExpression) != nil else { return nil }
            return inspect(row,id:id)
        }
    }
    #if !TESTING
    static func prepare(_ plan: Plan, checked: Bool, input: String) throws {
        let fresh = try scan()
        guard plan.authorized(checked,input,fresh),
              !FileManager.default.fileExists(atPath:"/Volumes/"+plan.name),
              token(plan.id) == plan.drive.token else { throw Issue("Disk, contents or name changed. Review again.") }
        _ = try run(["eraseDisk","JHFS+",plan.name,"GPT",plan.id])
        for _ in 0..<8 {
            Thread.sleep(forTimeInterval: 0.6)
            if let d = try? scan().first(where: { $0.id == plan.id }),
               d.volume == plan.name, d.format == "JHFS+", d.bytes == plan.drive.bytes,
               d.model == plan.drive.model, d.block == "Already numbered • protected" { return }
        }
        throw Issue("Format returned but verification failed. Check Disk Utility before continuing.")
    }
    #endif
}
