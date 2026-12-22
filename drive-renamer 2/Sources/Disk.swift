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
    var sliceToken: UInt64 = 0
    var bus = ""
    var mount = ""
    var volumeID = ""
    var size: String { ByteCountFormatter.string(fromByteCount: bytes, countStyle: .decimal) }
}
struct Plan: Identifiable, Equatable {
    let drive: Drive
    let name: String
    var id: String { drive.id }
    var phrase: String { "ERASE " + id + (drive.uuid.isEmpty ? "" : " " + drive.uuid.suffix(6)) }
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
    private enum Query {
        case external, info(String), media(UUID)
    }
    private static func plist(_ query: Query) throws -> Info {
        let p = Process(), pipe = Pipe()
        p.executableURL = URL(fileURLWithPath: "/usr/sbin/diskutil")
        switch query {
        case .external: p.arguments = ["list","-plist","external","physical"]
        case .media(let uuid): p.arguments = ["info","-plist",uuid.uuidString]
        case .info(let name):
            guard name.range(of: #"^disk[1-9][0-9]*(s[1-9][0-9]*)?$"#,options:.regularExpression) != nil else {
                throw Issue("Invalid device identifier")
            }
            p.arguments = ["info","-plist",name]
        }
        p.standardOutput = pipe
        p.standardError = pipe
        try p.run()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        guard p.terminationStatus == 0 else {
            throw Issue(String(decoding: data.suffix(350), as: UTF8.self))
        }
        guard let d = try PropertyListSerialization.propertyList(from: data, format: nil) as? Info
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
    static func excluded(_ info: Info) -> Bool {
        let flags = ["Virtual","SystemImage","Bootable","APFSDisk","OSInternalMedia","Encrypted","RAIDMaster","RAIDSlice","Fusion","Recovery","StartupDisk"]
        return flags.contains { info[$0] != nil && info[$0] as? Bool != false } ||
            ["RAIDSetUUID","BooterDeviceIdentifier","APFSContainerReference","APFSVolumeUUID","RecoveryDeviceIdentifier"].contains { info[$0] != nil }
    }
    static func whole(_ d: Info, _ expected: Bool) -> Bool {
        let keys = ["WholeDisk","Whole"].filter { d[$0] != nil }
        return !keys.isEmpty && keys.allSatisfy { d[$0] as? Bool == expected }
    }
    static func safeHardware(_ w: Info, id: String) -> Bool {
        id.range(of: #"^disk[1-9][0-9]*$"#, options:.regularExpression) != nil &&
        w["Ejectable"] as? Bool == true && w["RemovableMedia"] as? Bool == true &&
        w["DeviceIdentifier"] as? String == id &&
        whole(w,true) && w["Internal"] as? Bool == false &&
        w["Writable"] as? Bool == true && w["VirtualOrPhysical"] as? String == "Physical" &&
        ["USB","Thunderbolt"].contains(w["BusProtocol"] as? String ?? "") &&
        !excluded(w)
    }
    static func dataPartition(_ row: Info, id: String) -> String? {
        guard row["Content"] as? String == "GUID_partition_scheme", !excluded(row), row["DeviceIdentifier"] as? String == id,
              let size = (row["Size"] as? NSNumber)?.int64Value, size > 0,
              let parts = row["Partitions"] as? [Info], (1...2).contains(parts.count) else { return nil }
        var total: Int64 = 0
        var data: String?
        var seen = Set<String>()
        for part in parts {
            guard let child = part["DeviceIdentifier"] as? String,
                  child.range(of:"^" + id + "s[1-9][0-9]*$", options:.regularExpression) != nil,
                  seen.insert(child).inserted, !excluded(part),
                  let content = part["Content"] as? String,
                  let bytes = (part["Size"] as? NSNumber)?.int64Value,
                  bytes > 0, bytes <= size - total else { return nil }
            total += bytes
            if content == "EFI" { continue }
            guard data == nil, ["Microsoft Basic Data","Apple_HFS","Windows_FAT_32","Windows_FAT_16","DOS_FAT_32","DOS_FAT_16"].contains(content),
                  bytes >= size - size / 20 else { return nil }
            data = child
        }
        return data
    }
    static func empty(_ files: [String], trash: [String]? = nil) -> Bool {
        if files.contains(".Trashes") && trash?.isEmpty != true { return false }
        let metadata: Set<String> = [".Spotlight-V100",".Trashes",".fseventsd",".DS_Store"]
        return files.allSatisfy { metadata.contains($0) }
    }
    static func resolves(_ v: Info, to d: Drive) -> Bool {
        v["DeviceIdentifier"] as? String == d.partition &&
        (v["DiskUUID"] as? String)?.uppercased() == d.uuid &&
        (v["VolumeUUID"] as? String) == d.volumeID &&
        v["Internal"] as? Bool == false && whole(v,false) &&
        v["ParentWholeDisk"] as? String == d.id && v["MountPoint"] as? String == d.mount &&
        v["Writable"] as? Bool == true && !excluded(v)
    }
    static func inspect(_ row: Info, id: String, verifying: Bool = false) -> Drive {
        let start = token(id)
        var slice:UInt64 = 0, mount = "", bus = "", volumeID = ""
        var model = "External disk", title = "", part = "", uuid = "", fs = ""
        let size = (row["Size"] as? NSNumber)?.int64Value ?? 0
        func result(_ block: String?) -> Drive {
            Drive(id:id, token:start, model:model, bytes:size, volume:title, partition:part, uuid:uuid, format:fs, block:block, sliceToken:slice, bus:bus, mount:mount, volumeID:volumeID)
        }
        do {
            let w = try plist(.info(id))
            model = (w["MediaName"] as? String) ?? model
            bus = w["BusProtocol"] as? String ?? ""
            guard row["Content"] as? String == "GUID_partition_scheme" else {return result("Requires an existing GUID partition map")}
            guard w["Ejectable"] as? Bool == true, w["RemovableMedia"] as? Bool == true else {return result("Fixed or unverified media • protected")}
            guard start != 0, size > 0, safeHardware(w,id:id) else { return result("Hardware identity or write access unverified") }
            guard let child = dataPartition(row,id:id) else {return result("Unsupported or ambiguous partition map")}
            part = child
            slice = token(child)
            let v = try plist(.info(child))
            title = v["VolumeName"] as? String ?? ""
            guard let media = v["DiskUUID"] as? String, let parsed = UUID(uuidString:media),
                  slice != 0, whole(v,false) else { return result("Cannot verify partition UUID") }
            uuid = parsed.uuidString
            volumeID = v["VolumeUUID"] as? String ?? ""
            fs = v["FilesystemType"] as? String ?? ""
            guard v["ParentWholeDisk"] as? String == id, v["DeviceIdentifier"] as? String == child,
                  v["Internal"] as? Bool == false, v["Writable"] as? Bool == true,
                  ["exfat","msdos","hfs"].contains(fs.lowercased()),
                  !title.isEmpty, let path = v["MountPoint"] as? String,
                  URL(fileURLWithPath:path).deletingLastPathComponent().path == "/Volumes",
                  !excluded(v), !volumeID.isEmpty, URL(fileURLWithPath:path).resolvingSymlinksInPath().path == path
            else { return result("Needs a mounted, writable ExFAT, FAT or HFS+ volume") }
            mount = path
            guard confirmed(result(nil)) else {return result("External identity or startup disk unverified")}
            if v["Journaled"] as? Bool == true || v["FilesystemName"] as? String == "Journaled HFS+" { fs = "JHFS+" }
            if verifying { return result(nil) }
            let files = try FileManager.default.contentsOfDirectory(atPath:path)
            var trash: [String]?
            if files.contains(".Trashes") {
                let dir = URL(fileURLWithPath:path).appendingPathComponent(".Trashes")
                let attrs = try FileManager.default.attributesOfItem(atPath:dir.path)
                guard attrs[.type] as? FileAttributeType == .typeDirectory else { return result("Unverified Trash") }
                trash = try FileManager.default.contentsOfDirectory(atPath:dir.path)
            }
            guard empty(files,trash:trash) else { return result("Files or Trash entries found • protected") }
            if title.range(of: #"_[0-9]{3}$"#, options:.regularExpression) != nil {
                return result("Already numbered • protected")
            }
            guard token(child) == slice, token(id) == start else { return result("Connection changed") }
            return result(nil)
        } catch { return result("Can’t inspect this disk • protected") }
    }
    static func scan() throws -> [Drive] {
        let data = try plist(.external)
        guard let list = data["AllDisksAndPartitions"] as? [Info] else { throw Issue("Disk list unavailable.") }
        return list.compactMap { row in
            guard let id = row["DeviceIdentifier"] as? String,
                  id.range(of: #"^disk[1-9][0-9]*$"#,options:.regularExpression) != nil else { return nil }
            return inspect(row,id:id)
        }
    }

    #if !TESTING
    static func prepare(_ plan: Plan, checked: Bool, input: String) throws {
        let operation = Preparation(scan: scan, resolve: { d in
            guard !FileManager.default.fileExists(atPath:"/Volumes/"+plan.name),
                  let uuid = UUID(uuidString:d.uuid) else { return false }
            let v = try plist(.media(uuid))
            guard resolves(v,to:d) else {return false}
            let listing = try plist(.external)
            guard let rows = listing["AllDisksAndPartitions"] as? [Info],
                  let row = rows.first(where: {$0["DeviceIdentifier"] as? String == d.id}),
                  inspect(row,id:d.id) == d else {return false}
            return confirmed(d) && !FileManager.default.fileExists(atPath:"/Volumes/"+plan.name)
        }, format: { name, uuid in
            // Only the checked GPT partition UUID can reach diskutil. No whole-disk fallback.
            let p = Process(), pipe = Pipe()
            p.executableURL = URL(fileURLWithPath:"/usr/sbin/diskutil")
            p.arguments = ["eraseVolume","JHFS+",name,uuid.uuidString]
            p.standardOutput = pipe
            p.standardError = pipe
            p.standardInput = FileHandle.nullDevice
            try p.run()
            let output = pipe.fileHandleForReading.readDataToEndOfFile()
            p.waitUntilExit()
            guard p.terminationReason == .exit, p.terminationStatus == 0 else {
                throw Issue("Check Disk Utility before retrying. " + String(decoding:output.suffix(220),as:UTF8.self))
            }
        }, verify: { request in
            for _ in 0..<12 {
                Thread.sleep(forTimeInterval:0.7)
                guard token(request.id) == request.drive.token else {return false}
                let result = try plist(.external)
                if let rows = result["AllDisksAndPartitions"] as? [Info],
                   let row = rows.first(where: {$0["DeviceIdentifier"] as? String == request.id}),
                   Preparation.matches(request,inspect(row,id:request.id,verifying:true)) {return true}
            }
            return false
        })
        try operation.perform(plan,checked:checked,input:input)
    }
    #endif
}
