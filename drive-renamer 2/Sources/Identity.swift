import Foundation
import DiskArbitration
import IOKit

extension Disk {
    // Independently tie the mounted directory and partition to the selected whole device.
    static func confirmed(_ d: Drive) -> Bool {
        guard let session = DASessionCreate(nil),
              let root = DADiskCreateFromVolumePath(nil,session,URL(fileURLWithPath:"/") as CFURL),
              let startup = DADiskCopyDescription(root) as? [String:Any],
              startup[kDADiskDescriptionDeviceInternalKey as String] as? Bool == true,
              let part = DADiskCreateFromVolumePath(nil,session,URL(fileURLWithPath:d.mount) as CFURL),
              let whole = DADiskCopyWholeDisk(part),
              let childName = DADiskGetBSDName(part), String(cString:childName) == d.partition,
              let parentName = DADiskGetBSDName(whole), String(cString:parentName) == d.id,
              let hw = DADiskCopyDescription(whole) as? [String:Any],
              hw[kDADiskDescriptionDeviceInternalKey as String] as? Bool == false,
              hw[kDADiskDescriptionMediaWholeKey as String] as? Bool == true,
              hw[kDADiskDescriptionMediaEjectableKey as String] as? Bool == true,
              hw[kDADiskDescriptionMediaWritableKey as String] as? Bool == true,
              hw[kDADiskDescriptionDeviceProtocolKey as String] as? String == d.bus,
              let child = DADiskCopyDescription(part) as? [String:Any],
              child[kDADiskDescriptionDeviceInternalKey as String] as? Bool == false,
              child[kDADiskDescriptionMediaWholeKey as String] as? Bool == false,
              child[kDADiskDescriptionMediaWritableKey as String] as? Bool == true,
              let path = child[kDADiskDescriptionVolumePathKey as String] as? URL,
              path.path == d.mount else { return false }
        let media = DADiskCopyIOMedia(whole)
        guard media != 0 else { return false }
        defer { IOObjectRelease(media) }
        var registry: UInt64 = 0
        guard IORegistryEntryGetRegistryEntryID(media,&registry) == KERN_SUCCESS,
              registry == d.token, registry != 0 else { return false }
        // Reject cloned media IDs anywhere in the I/O registry.
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault,IOServiceMatching("IOMedia"),&iterator) == KERN_SUCCESS else {return false}
        defer { IOObjectRelease(iterator) }
        var matches = [UInt64]()
        while true {
            let node = IOIteratorNext(iterator)
            if node == 0 { break }
            defer { IOObjectRelease(node) }
            if let uuid = IORegistryEntryCreateCFProperty(node,"UUID" as CFString,nil,0)?.takeRetainedValue() as? String,
               uuid.uppercased() == d.uuid {
                var entry: UInt64 = 0
                guard IORegistryEntryGetRegistryEntryID(node,&entry) == KERN_SUCCESS else {return false}
                matches.append(entry)
            }
        }
        return IOIteratorIsValid(iterator) != 0 && matches == [d.sliceToken] &&
            d.sliceToken != 0 && token(d.partition) == d.sliceToken && token(d.id) == d.token
    }
}
