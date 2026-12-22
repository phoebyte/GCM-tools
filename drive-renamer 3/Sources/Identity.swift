import Foundation
import DiskArbitration
import IOKit

enum Disk {
    static func visible(path:String, local:Bool?, internalMedia:Bool?, startup:Bool?, bus:String) -> Bool {
        let dir = URL(fileURLWithPath:path).standardizedFileURL
        return dir.deletingLastPathComponent().path == "/Volumes" && dir.path == path &&
            local == true && internalMedia == false && startup == false &&
            !["virtual interface","virtual","disk image","file","apple fabric"].contains(bus.lowercased())
    }

    static let keys:Set<URLResourceKey> = [.volumeIsLocalKey,.volumeIsInternalKey,.volumeIsRootFileSystemKey,
        .volumeIsReadOnlyKey,.volumeSupportsRenamingKey,.volumeNameKey,.volumeUUIDStringKey,.volumeTotalCapacityKey]

    static func inspect(_ url: URL, session: DASession) -> Drive? {
        guard let v = try? url.resourceValues(forKeys:keys),
              let name = v.volumeName, !name.isEmpty,
              let disk = DADiskCreateFromVolumePath(nil,session,url as CFURL),
              let raw = DADiskGetBSDName(disk),
              let desc = DADiskCopyDescription(disk) as? [String:Any] else { return nil }
        let id = String(cString:raw)
        let bus = desc[kDADiskDescriptionDeviceProtocolKey as String] as? String ?? ""
        guard visible(path:url.path,local:v.volumeIsLocal,internalMedia:v.volumeIsInternal,
                      startup:v.volumeIsRootFileSystem,bus:bus),
              desc[kDADiskDescriptionDeviceInternalKey as String] as? Bool != true,
              let mounted = desc[kDADiskDescriptionVolumePathKey as String] as? URL,
              mounted.path == url.path else {return nil}
        let media = DADiskCopyIOMedia(disk)
        var token: UInt64 = 0
        if media != 0 {
            defer { IOObjectRelease(media) }
            if IORegistryEntryGetRegistryEntryID(media,&token) != KERN_SUCCESS { token = 0 }
        }
        let fs = desc[kDADiskDescriptionVolumeKindKey as String] as? String ?? ""
        let model = desc[kDADiskDescriptionDeviceModelKey as String] as? String ?? bus
        var reason: String?
        if token == 0 {reason = "Identity unavailable"}
        else if v.volumeIsReadOnly != false {reason = "Read only"}
        else if v.volumeSupportsRenaming != true {reason = "Renaming unavailable"}
        return Drive(id:id,token:token,uuid:v.volumeUUIDString ?? "",model:model,bytes:Int64(v.volumeTotalCapacity ?? 0),
                     volume:name,mount:url.path,format:fs.uppercased(),block:reason)
    }

    static func scan() throws -> [Drive] {
        guard let session = DASessionCreate(nil),
              let urls = FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys:Array(keys),options:.skipHiddenVolumes)
        else {throw Issue("Cannot read mounted volumes. Try Refresh.")}
        return urls.filter { $0.path.hasPrefix("/Volumes/") }.compactMap {inspect($0,session:session)}
            .sorted { $0.id.localizedStandardCompare($1.id) == .orderedAscending }
    }
}
