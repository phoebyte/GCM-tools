import Foundation
@main struct Verify {
    @MainActor static func main() async throws {
        precondition(Plan.label("  Shoot A ",1) == "Shoot A_001")
        for bad in ["","   ","-flag","A/B","A:B","\n","a\nb"] { precondition(Plan.label(bad,2) == nil) }
        precondition(Plan.label("Job",1000) == nil)
        precondition(!Disk.empty([".hidden"]) && !Disk.empty(["DCIM"]) && Disk.empty([".DS_Store"]))
        var info: Info = ["DeviceIdentifier":"disk5","Ejectable":true,"RemovableMedia":true,"Whole":true,"Internal":false,"Writable":true,"VirtualOrPhysical":"Physical","BusProtocol":"USB"]
        precondition(Disk.safeHardware(info,id:"disk5"))
        for (key,value) in ["StartupDisk":true,"Virtual":true,"APFSDisk":true,"Bootable":true,"Recovery":true,"OSInternalMedia":true,"Ejectable":false,"RemovableMedia":false,"SystemImage":true,"Internal":true,"Whole":false,"Writable":false,"BusProtocol":"Secure Digital","VirtualOrPhysical":"Virtual"] as Info {
            var changed = info; changed[key] = value
            precondition(!Disk.safeHardware(changed,id:"disk5"))
        }
        for key in info.keys {
            var missing = info
            missing.removeValue(forKey:key)
            precondition(!Disk.safeHardware(missing,id:"disk5"))
        }
        info["DeviceIdentifier"] = "disk0"
        precondition(!Disk.safeHardware(info,id:"disk0"))
        info["DeviceIdentifier"] = "disk5"
        info.removeValue(forKey:"Internal")
        precondition(!Disk.safeHardware(info,id:"disk5"))
        print("PASS naming, hidden files, hardware restrictions")
        func partition(_ bytes:Int,_ kind:String="Microsoft Basic Data") -> Info {
            ["DeviceIdentifier":"disk5s1","Size":bytes,"Content":kind]
        }
        func eligible(_ parts:[Info]) -> Bool {
            Disk.dataPartition(["Content":"GUID_partition_scheme","DeviceIdentifier":"disk5","Size":1000,"Partitions":parts],id:"disk5") != nil
        }
        precondition(eligible([partition(950)]) && eligible([partition(1000,"Apple_HFS")]))
        for n in [900,949,1001] {precondition(!eligible([partition(n)]))}
        for kind in ["Apple_APFS","Apple_Boot","Apple_CoreStorage","Recovery","Microsoft_Reserved","Unknown",""] {
            precondition(!eligible([partition(1000,kind)]))
        }
        precondition(!eligible([]) && !eligible([partition(950),partition(50)]))
        precondition(!Disk.empty([".Trashes"]) && !Disk.empty([".Trashes"],trash:["502"]))
        precondition(Disk.empty([".Trashes"],trash:[]))
        print("PASS 95% boundary, partition types, missing flags and other users’ Trash")
        precondition(Disk.whole(["WholeDisk":true],true))
        precondition(!Disk.whole(["WholeDisk":false,"Whole":true],true))
        precondition(!Disk.whole([:],false))
        precondition(Disk.dataPartition(["Content":"FDisk_partition_scheme","DeviceIdentifier":"disk5","Size":1000,"Partitions":[partition(1000)]], id:"disk5") == nil)
        let uuid = "F4BC46C0-2428-4C43-93EE-F5A8A3D5E366"
        func sample(_ id:String = "disk5", token:UInt64 = 34, blocked:String? = nil, name:String = "Untitled", fs:String = "exfat") -> Drive {
            Drive(id:id,token:token,model:"Test",bytes:1000,volume:name,partition:id+"s1",uuid:uuid,format:fs,block:blocked,sliceToken:36,bus:"USB",mount:"/Volumes/"+name,volumeID:"source")
        }
        let disk = sample()
        let request = Plan(drive:disk,name:"Test_001")
        let resolved: Info = ["DeviceIdentifier":"disk5s1","DiskUUID":uuid,"VolumeUUID":"source",
            "Internal":false,"WholeDisk":false,"ParentWholeDisk":"disk5","MountPoint":"/Volumes/Untitled","Writable":true]
        precondition(Disk.resolves(resolved,to:disk))
        for field in resolved.keys {
            var missing = resolved; missing.removeValue(forKey:field)
            precondition(!Disk.resolves(missing,to:disk))
        }
        for (field,value) in ["Internal":true,"WholeDisk":true,"DeviceIdentifier":"disk0s1",
            "ParentWholeDisk":"disk0","VolumeUUID":"new","MountPoint":"/","DiskUUID":"other",
            "StartupDisk":true,"RAIDMaster":true,"Writable":false] as Info {
            var changed = resolved; changed[field] = value
            precondition(!Disk.resolves(changed,to:disk))
        }
        print("PASS UUID lookup refuses missing, internal, system, read-only or changed targets")
        var live = [disk]
        var resolves = true
        var outcome = sample(name:"Test_001",fs:"JHFS+")
        var calls = 0
        let engine = Preparation(scan:{live},resolve:{_ in resolves},format:{name,target in
            precondition(target.uuidString == uuid && name == request.name)
            calls += 1
        },verify:{Preparation.matches($0,outcome)})
        func refused(_ checked:Bool = true,_ phrase:String? = nil) -> Bool {
            do {try engine.perform(request,checked:checked,input:phrase ?? request.phrase); return false}
            catch {return true}
        }
        precondition(refused(false) && refused(true,"ERASE disk5"))
        var swapped = disk; swapped.sliceToken += 1
        for change in [[],[sample(token:55)],[swapped],[sample(blocked:"New files")],[disk,sample("disk6")],[sample("disk0")]] {
            live = change
            precondition(refused())
        }
        live = [disk]; resolves = false
        precondition(refused() && calls == 0)
        resolves = true
        precondition(!refused() && calls == 1)
        outcome = sample(name:"Test_001",fs:"exfat")
        precondition(refused() && calls == 2)
        outcome = sample(token:54,name:"Test_001",fs:"JHFS+")
        precondition(refused() && calls == 3)
        print("PASS simulated UUID-only format, cancellation, duplicate ID, late identity change, replacement and post-format verification")
        let d = Desk()
        d.job = "Test"; d.counts = [:]
        func submitTest() async throws {
            d.drives = [disk]; d.select(disk); d.review = request
            d.submit(request,checked:true,input:request.phrase)
            precondition(d.busy)
            while d.busy { try await Task.sleep(nanoseconds:10_000_000) }
        }
        d.testAction = { p in try engine.perform(p,checked:true,input:p.phrase) }
        try await submitTest()
        precondition(d.next == 1 && d.queue.isEmpty)
        outcome = sample(name:"Test_001",fs:"JHFS+")
        try await submitTest()
        precondition(d.next == 2 && d.queue.isEmpty)
        d.job = "Other"
        precondition(d.next == 1)
        print("PASS counter held on verification error, incremented on success, isolated per job")
        d.toggle()
        let disks = d.drives
        for i in [2,0,1] { d.select(disks[i]) }
        precondition(d.queue.map(\.id) == ["demo3","demo1","demo2"])
        for i in 1...3 {
            let disk = d.queue[0]
            let plan = Plan(drive:disk,name:d.label()!)
            precondition(plan.name == "Studio_00" + String(i))
            let swap = Drive(id:disk.id,token:99,model:disk.model,bytes:disk.bytes,volume:disk.volume,partition:"",uuid:"",format:disk.format,block:nil)
            precondition(!plan.authorized(true,plan.phrase,[swap]))
            precondition(!plan.authorized(true,plan.phrase,[]))
            d.review = plan
            d.submit(plan,checked:false,input:plan.phrase)
            d.submit(plan,checked:true,input:"ERASE wrong")
            d.review = nil
            d.submit(plan,checked:true,input:plan.phrase)
            precondition(!d.busy && d.next == i)
            d.review = plan
            d.submit(plan,checked:true,input:plan.phrase)
            precondition(d.busy)
            while d.busy {try await Task.sleep(nanoseconds:20_000_000)}
            precondition(d.next == i+1)
        }
        precondition(d.queue.isEmpty && d.receipts.count == 3)
        print("PASS three simulations, cancellation, warnings, disconnection, replacement and numbering")
    }
}
