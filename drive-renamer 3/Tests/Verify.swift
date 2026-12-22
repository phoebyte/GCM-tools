import Foundation

@main struct Verify {
    @MainActor static func main() async throws {
        func visible(_ path:String = "/Volumes/Client", local:Bool? = true, inside:Bool? = false, root:Bool? = false, bus:String = "USB") -> Bool {
            Disk.visible(path:path,local:local,internalMedia:inside,startup:root,bus:bus)
        }
        precondition(visible() && visible(bus:"Thunderbolt") && visible(bus:"PCI-Express"))
        precondition(!visible("/") && !visible("/System/Volumes/Data") && !visible("/Volumes/A/Files"))
        precondition(!visible(root:true) && !visible(inside:true) && !visible(inside:nil) && !visible(local:false) && !visible(bus:"Disk Image"))
        print("PASS mounted external scope and internal, system, network and virtual exclusions")
        let d = Desk()
        d.job = "Location"; d.counts = [:]
        d.toggle()
        let samples = d.drives
        precondition(samples.first?.format == "APFS" && d.next == 1 && !d.ready)
        func finish() async throws {
            d.submit()
            while d.busy {try await Task.sleep(nanoseconds:10_000_000)}
        }
        for i in [1,2,3] {
            d.select(samples[i-1])
            precondition(d.ready && d.label == "Studio_00" + String(i))
            try await finish()
            precondition(d.selected == nil && d.next == i+1 && d.drives[i-1].volume == "Studio_00" + String(i))
        }
        print("PASS APFS and ExFAT simulation, sequential labels and clearing selection")
        d.numbered = false; d.job = "studio_002"; d.select(d.drives[0])
        precondition(!d.ready)
        d.job = "On Set"; precondition(d.ready)
        try await finish()
        precondition(d.drives.first?.volume == "On Set")
        for raw in ["  ","Bad/Name","Bad:Name","bad\nname",".hidden"] { precondition(Plan.label(raw,nil) == nil) }
        precondition(Plan.label("Photo",1000) == nil)
        print("PASS custom names, duplicates, invalid characters and counter limit")
        d.toggle()
        precondition(d.job == "Location" && d.next == 1 && d.numbered)
        var live = Drive(id:"disk9s1",token:45,uuid:"test",model:"Fixed SSD",bytes:1000,volume:"Untitled",mount:"/Volumes/Untitled",format:"APFS",block:nil)
        let original = live
        var connected = [live]
        var attempts = 0
        let operation = RenameOperation(scan:{connected},apply:{ request in
            attempts += 1
            live.volume = request.name
            live.mount = "/Volumes/" + request.name
            connected = [live]
        },pause:{})
        d.update(connected); d.select(live)
        d.update([])
        precondition(d.selected == nil && !d.ready)
        d.update(connected); d.select(live)
        d.testAction = {try operation.perform($0)}
        connected = []
        try await finish()
        precondition(d.next == 1 && attempts == 0)
        let replacement = Drive(id:live.id,token:98,uuid:live.uuid,model:live.model,bytes:1000,volume:live.volume,mount:live.mount,format:live.format,block:nil)
        connected = [replacement]
        d.select(original); try await finish()
        precondition(d.next == 1 && attempts == 0)
        connected = [original]
        d.select(original); try await finish()
        precondition(d.next == 2 && attempts == 1 && live.volume == "Location_001")
        print("PASS drive removal, reused device number, successful verified rename")
        d.testAction = { _ in throw Issue("Permission denied") }
        d.select(live); try await finish()
        precondition(d.next == 2)
        d.testAction = {try RenameOperation(scan:{connected},apply:{_ in},pause:{}).perform($0)}
        d.select(live); try await finish()
        precondition(d.next == 2)
        d.job = "Different"; precondition(d.next == 1)
        print("PASS counter held on denied or unverified rename and isolated per job")
    }
}
