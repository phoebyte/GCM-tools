import Combine
import SwiftUI
import AppKit

@MainActor final class Desk: ObservableObject {
    @Published var demo = false
    @Published var job = UserDefaults.standard.string(forKey:"job") ?? ""
    @Published var drives = [Drive]()
    @Published var queue = [Drive]()
    @Published var review: Plan?
    @Published var busy = false
    @Published var status = "Looking for external drives…"
    @Published var scanning = false
    @Published var counts = UserDefaults.standard.dictionary(forKey:"counts") as? [String:Int] ?? [:]
    @Published var practiceNext = 1
    @Published var receipts = [String]()
    var saved = ""
    var key: String { job.trimmingCharacters(in:.whitespacesAndNewlines).lowercased() }
    var next: Int { demo ? practiceNext : counts[key] ?? 1 }
    func label(_ offset:Int = 0) -> String? { Plan.label(job,next+offset) }
    func toggle() {
        guard !busy, !scanning, review == nil else {return}
        queue = []; receipts = []; drives = []
        demo.toggle()
        if demo {
            saved = job
            job = "Studio"; practiceNext = 1
            for i in 1...3 {
                drives.append(Drive(id:"demo\(i)",token:UInt64(i),model:"Sample SSD \(i)",bytes:1_000_000_000_000,volume:"Untitled \(i)",partition:"",uuid:"",format:"ExFAT",block:nil))
            }
            status = "Practice mode • Simulated drives only"
        } else { job = saved; scan() }
    }
    func scan() {
        #if !TESTING
        guard !demo, !busy, !scanning else {return}
        scanning = true
        Task {
            defer { scanning = false }
            do {
                let result = try await Task.detached { try Disk.scan() }.value
                guard !busy else { return }
                if !queue.allSatisfy(result.contains) {
                    queue = []; review = nil; status = "Drive changed. Select again."
                } else if drives != result || status.hasPrefix("Looking") || status.hasPrefix("Scan failed") {
                    status = "Monitoring external drives"
                }
                drives = result
            } catch {
                guard !busy else {return}
                queue = []; drives = []; review = nil
                status = "Scan failed • " + error.localizedDescription
            }
        }
        #endif
    }
    func select(_ d:Drive) {
        guard !busy, review == nil, d.block == nil else {return}
        if queue.contains(d) {queue.removeAll { $0 == d }} else {queue.append(d)}
    }
    func submit(_ plan:Plan, checked: Bool, input:String) {
        guard !busy, review == plan, queue.first == plan.drive, label() == plan.name,
              plan.authorized(checked,input,drives) else {return}
        busy = true; review = nil
        status = demo ? "Simulating…" : "Preparing \(plan.name) • Keep this drive connected"
        Task {
            do {
                if demo {
                    try await Task.sleep(nanoseconds:450_000_000)
                } else {
                    #if TESTING
                    throw Issue("Hardware unavailable in tests")
                    #else
                    try await Task.detached { try Disk.prepare(plan,checked:checked,input:input) }.value
                    #endif
                }
                if demo { practiceNext += 1 } else {
                    counts[key] = next + 1
                    UserDefaults.standard.set(counts,forKey:"counts")
                    UserDefaults.standard.set(job,forKey:"job")
                }
                queue.removeFirst()
                drives.removeAll { $0.id == plan.id }
                receipts.insert("✓  " + plan.name + (demo ? "   ·   simulated" : "   ·   verified"),at:0)
                status = queue.isEmpty ? "Queue complete" : "Review the next drive when ready"
            } catch {
                receipts.insert("Stopped • \(plan.name) • " + error.localizedDescription,at:0)
                queue = []; status = "Number held • Check the disk before continuing"
            }
            busy = false; scan()
        }
    }
}
#if !TESTING
let amber = Color(red:1,green:0.57,blue:0.22)
let ink = Color(red:0.085,green:0.09,blue:0.10)
extension View {
    func card() -> some View { self.padding(16).background(Color.white.opacity(0.055),in:RoundedRectangle(cornerRadius:14)) }
    func eyebrow() -> some View { self.font(.system(size:11,weight:.bold,design:.monospaced)).tracking(1.2).foregroundStyle(.secondary) }
}
final class Gate:ObservableObject {
    @Published var checked = false
    @Published var final = false
    @Published var phrase = ""
}
struct Warning:View {
    @ObservedObject var desk:Desk
    let plan:Plan
    @StateObject var gate = Gate()
    @Environment(\.dismiss) var dismiss
    var body:some View {
        VStack(alignment:.leading,spacing:18) {
            Label((desk.demo ? "PRACTICE   /   " : "") + (gate.final ? "FINAL WARNING   2 / 2" : "BRAND NEW DRIVES ONLY   1 / 2"),systemImage:"exclamationmark.triangle.fill").font(.headline).foregroundStyle(gate.final ? Color.red : amber)
            Text(gate.final ? "Erase this entire disk?" : "Check the physical drive").font(.largeTitle.bold())
            Text("All partitions and files on this drive will be erased. This cannot be undone. An empty volume does not prove a drive is new. Check the drive and Trash first.").fixedSize(horizontal:false,vertical:true)
            VStack(alignment:.leading,spacing:7) {
                Text(plan.drive.model + "  •  " + plan.drive.size + "  •  " + plan.id).foregroundStyle(.secondary)
                Text(plan.drive.volume + "  →  " + plan.name).font(.title3.monospaced().bold()).textSelection(.enabled)
                Text("Mac OS Extended (Journaled)   /   GUID Partition Map")
            }.frame(maxWidth:.infinity,alignment:.leading).card()
            if gate.final {
                Text("Type **\(plan.phrase)** to confirm this disk.").font(.headline)
                TextField("Confirmation phrase",text:$gate.phrase).textFieldStyle(.roundedBorder).font(.title3.monospaced())
            } else {
                Toggle("I checked this physical drive. It’s brand new, unused and safe to erase.",isOn:$gate.checked).toggleStyle(.checkbox)
            }
            HStack {
                Button("Cancel"){dismiss()}.keyboardShortcut(.cancelAction)
                Spacer()
                if gate.final {
                    Button(desk.demo ? "Simulate erase" : "Erase & format",role:.destructive) {
                        desk.submit(plan,checked:gate.checked,input:gate.phrase)
                    }.buttonStyle(.borderedProminent).tint(.red).disabled(!desk.canSubmit(plan,gate.checked,gate.phrase))
                } else {
                    Button("Continue to final warning"){gate.final = true}.disabled(!gate.checked)
                }
            }.controlSize(.large)
        }.padding(28).frame(width:540).background(ink)
    }
}
extension Desk {
    func canSubmit(_ plan:Plan,_ check:Bool,_ input:String)->Bool {
        !busy && plan.authorized(check,input,drives)
    }
}
struct Panel:View {
    @StateObject var d = Desk()
    let timer = Timer.publish(every:5,on:.main,in:.common).autoconnect()
    var body:some View {
        VStack(alignment:.leading,spacing:17) {
            HStack(spacing:13) {
                Image(nsImage:NSApp.applicationIconImage).resizable().frame(width:56,height:56)
                VStack(alignment:.leading,spacing:3) {
                    Text("Drive Renamer").font(.system(size:27,weight:.bold))
                    Text("GREY CAT MEDIA    /    DRIVE PREP").eyebrow()
                }
                Spacer()
                Button(d.demo ? "Exit practice" : "Try 3 sample drives"){d.toggle()}.disabled(d.busy || d.scanning)
            }
            Label(d.demo ? "PRACTICE MODE   •   No real disks will be touched." : "BRAND NEW DRIVES ONLY   •   Formatting erases the entire disk.",systemImage:"exclamationmark.triangle.fill")
                .font(.headline).foregroundStyle(amber).frame(maxWidth:.infinity,alignment:.leading).padding(12).background(amber.opacity(0.1),in:RoundedRectangle(cornerRadius:9))
            HStack(spacing:20) {
                VStack(alignment:.leading,spacing:8) {
                    Text("DRIVE NAME").eyebrow()
                    TextField("Client_Job",text:$d.job).textFieldStyle(.plain).font(.title2).padding(10).background(.white.opacity(0.94),in:RoundedRectangle(cornerRadius:8)).foregroundColor(.black).environment(\.colorScheme,.light)
                    Text(d.next > 999 ? "Sequence complete. Choose another job." : "Up to 80 characters • Letters, numbers, spaces, _ ( ) . -").font(.caption).foregroundStyle(.secondary)
                }
                Divider().frame(height:75)
                VStack(alignment:.leading,spacing:8) {
                    Text("NEXT DRIVE").eyebrow()
                    Text(d.label() ?? "—").font(.system(size:22,weight:.semibold,design:.monospaced)).foregroundStyle(amber).lineLimit(2).minimumScaleFactor(0.5).textSelection(.enabled)
                    Text("Mac OS Extended (Journaled)  ·  GUID").foregroundStyle(.secondary)
                }.frame(width:310,alignment:.leading)
            }.card().disabled(d.busy)
            HStack {
                Text("EXTERNAL DRIVES   /   \(d.drives.count)").eyebrow()
                Spacer()
                Text("Select in numbering order").foregroundStyle(.secondary)
                Button { d.scan() } label:{Image(systemName:"arrow.clockwise")}.disabled(d.busy || d.demo || d.scanning)
            }
            ScrollView {
                VStack(spacing:8) {
                    if d.drives.isEmpty {
                        VStack(spacing:9) {
                            Image(systemName:"externaldrive.badge.plus").font(.system(size:36)).foregroundStyle(.secondary)
                            Text(d.demo ? "Practice complete" : "Connect a brand new external drive").font(.headline)
                            Text("Nothing is erased when a drive connects.").foregroundStyle(.secondary)
                        }.padding(.vertical,28)
                    }
                    ForEach(d.drives) { disk in row(disk) }
                    ForEach(Array(d.receipts.enumerated()),id:\.offset) { _,line in
                        Text(line).font(.callout.monospaced()).foregroundStyle(line.hasPrefix("✓") ? Color.mint : amber).frame(maxWidth:.infinity,alignment:.leading).padding(8).textSelection(.enabled)
                    }
                }.frame(maxWidth:.infinity)
            }
            Divider()
            HStack(spacing:14) {
                VStack(alignment:.leading,spacing:4){
                    Text(d.status).font(.headline).lineLimit(3).textSelection(.enabled)
                    Text("\(d.queue.count) queued   •   Confirm each drive separately").foregroundStyle(.secondary)
                }
                Spacer()
                Button { if let first = d.queue.first, let name = d.label() {d.review = Plan(drive:first,name:name)} }
                label:{Text(d.busy ? "Working…" : "Review next drive  →").font(.headline).padding(.horizontal,10).padding(.vertical,6)}
                .buttonStyle(.borderedProminent).tint(amber).foregroundStyle(.black).controlSize(.large).disabled(d.queue.isEmpty || d.label() == nil || d.busy)
            }
        }.padding(25).background(ink).frame(minWidth:810,minHeight:660).preferredColorScheme(.dark)
        .sheet(item:$d.review){plan in Warning(desk:d,plan:plan).preferredColorScheme(.dark)}
        .onAppear{d.scan()}.onReceive(timer){_ in d.scan()}
    }
    func row(_ disk:Drive)->some View {
        let index = d.queue.firstIndex(of:disk)
        return Button {d.select(disk)} label:{
            HStack(spacing:14) {
                Image(systemName:disk.block != nil ? "lock.fill" : index == nil ? "square" : "checkmark.square.fill").font(.title2).foregroundStyle(index == nil ? Color.secondary : amber)
                VStack(alignment:.leading,spacing:4) {
                    Text(disk.volume.isEmpty ? disk.model : disk.volume).font(.headline)
                    Text([disk.model,disk.size,disk.id,disk.format].filter{!$0.isEmpty}.joined(separator:"  ·  ")).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                if let blocked = disk.block {Text(blocked).foregroundStyle(.secondary).multilineTextAlignment(.trailing)}
                else if let i = index {Text(d.label(i) ?? "Check name or sequence").font(.headline.monospaced()).foregroundStyle(amber).lineLimit(2)}
                else {Text("Select").foregroundStyle(.secondary)}
            }.card().contentShape(Rectangle())
        }.buttonStyle(.plain).disabled(d.busy || disk.block != nil)
    }
}
@main struct Renamer:App {
    var body:some Scene {
        Window("Drive Renamer",id:"main"){ Panel() }.defaultSize(width:880,height:720).windowStyle(.hiddenTitleBar)
    }
}

#endif
