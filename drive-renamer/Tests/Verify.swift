import Foundation
@main struct Verify {
    @MainActor static func main() async throws {
        precondition(Plan.label("  Shoot A ",1) == "Shoot A_001")
        for bad in ["","   ","-flag","A/B","A:B","\n","a\nb"] { precondition(Plan.label(bad,2) == nil) }
        precondition(Plan.label("Job",1000) == nil)
        precondition(!Disk.empty([".hidden"]) && !Disk.empty(["DCIM"]) && Disk.empty([".DS_Store"]))
        var info: Info = ["DeviceIdentifier":"disk5","Whole":true,"Internal":false,"Writable":true,"VirtualOrPhysical":"Physical","BusProtocol":"USB"]
        precondition(Disk.safeHardware(info,id:"disk5"))
        for (key,value) in ["Internal":true,"Whole":false,"Writable":false,"BusProtocol":"Secure Digital","VirtualOrPhysical":"Virtual"] as Info {
            var changed = info; changed[key] = value
            precondition(!Disk.safeHardware(changed,id:"disk5"))
        }
        info.removeValue(forKey:"Internal")
        precondition(!Disk.safeHardware(info,id:"disk5"))
        print("PASS naming, hidden files, hardware restrictions")
        let d = Desk()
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
