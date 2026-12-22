import Combine
import SwiftUI
import AppKit

@MainActor final class Desk: ObservableObject {
    @Published var demo = false
    @Published var job = UserDefaults.standard.string(forKey:"job") ?? ""
    @Published var numbered = true
    @Published var drives = [Drive]()
    @Published var selected: Drive?
    @Published var busy = false
    @Published var status = "Looking for external drives…"
    @Published var scanning = false
    @Published var counts = UserDefaults.standard.dictionary(forKey:"counts") as? [String:Int] ?? [:]
    @Published var practiceCounts = [String:Int]()
    @Published var receipts = [String]()
    var saved = ""
    var savedMode = true
    var key: String {job.trimmingCharacters(in:.whitespacesAndNewlines).lowercased()}
    var next: Int {(demo ? practiceCounts : counts)[key] ?? 1}
    var label: String? {Plan.label(job,numbered ? next : nil)}
    var plan: Plan? {
        guard let selected, let label else {return nil}
        return Plan(drive:selected,name:label)
    }
    var hint:String {
        if numbered && next > 999 {return "Sequence complete. Choose another name."}
        if label == nil {return "Enter a name without / or : (up to 80 characters)."}
        guard let plan else {return "Select a mounted external volume."}
        return plan.problem(drives) ?? "Only the selected volume’s name will change."
    }
    var ready:Bool {
        guard let plan, !busy, !scanning else {return false}
        return plan.problem(drives) == nil
    }
    func toggle() {
        guard !busy, !scanning else {return}
        selected = nil; receipts = []; drives = []
        demo.toggle()
        if demo {
            saved = job; savedMode = numbered
            job = "Studio"; numbered = true; practiceCounts = [:]
            for i in 1...3 {
                drives.append(Drive(id:"demo\(i)",token:UInt64(i),uuid:"sample-\(i)",model:"Sample SSD \(i)",bytes:1_000_000_000_000,volume:"Untitled \(i)",mount:"/Volumes/Untitled \(i)",format:i == 3 ? "EXFAT" : "APFS",block:nil))
            }
            status = "Practice mode • Simulated drives only"
        } else { job = saved; numbered = savedMode; status = "Looking for external drives…"; scan() }
    }
    func update(_ live:[Drive]) {
        if let selected, !live.contains(selected) {
            self.selected = nil; status = "Drive changed. Select again."
        } else if status.hasPrefix("Looking") || status.hasPrefix("Scan failed") {
            status = "Monitoring external drives"
        }
        if live != drives {drives = live}
    }
    func scan() {
        #if !TESTING
        guard !demo, !busy, !scanning else {return}
        scanning = true
        Task {
            defer { scanning = false }
            do {update(try await Task.detached { try Disk.scan() }.value)}
            catch {selected = nil; drives = []; status = "Scan failed • " + error.localizedDescription}
        }
        #endif
    }
    func select(_ d:Drive) {
        guard !busy, d.block == nil, drives.contains(d) else {return}
        selected = selected == d ? nil : d
    }
    #if TESTING
    var testAction: ((Plan) throws -> Drive)?
    #endif
    func submit() {
        guard ready, let request = plan, demo == request.drive.id.hasPrefix("demo") else {return}
        let counter = next, jobKey = key, sequence = numbered
        busy = true
        status = "Renaming " + request.drive.volume + "…"
        Task {
            do {
                let result: Drive
                if demo {
                    var sample = request.drive
                    sample.volume = request.name; sample.mount = "/Volumes/" + request.name
                    result = sample
                } else {
                    #if TESTING
                    guard let testAction else {throw Issue("Test device unavailable")}
                    result = try testAction(request)
                    #else
                    result = try await Task.detached {try Disk.rename(request)}.value
                    #endif
                }
                guard result.sameDevice(request.drive), result.volume == request.name else {throw Issue("Check the name in Finder.")}
                if let i = drives.firstIndex(of:request.drive) {drives[i] = result}
                if demo {
                    if sequence {practiceCounts[jobKey] = counter+1}
                } else {
                    if sequence {counts[jobKey] = counter+1}
                    #if !TESTING
                    UserDefaults.standard.set(counts,forKey:"counts")
                    UserDefaults.standard.set(job,forKey:"job")
                    #endif
                }
                receipts.insert("✓  " + request.drive.volume + "  →  " + request.name + (demo ? "  ·  simulated" : ""),at:0)
                status = demo ? "Practice rename complete" : "Renamed to " + request.name
            } catch {
                status = "Rename unverified • Number held"
                receipts.insert("Check Finder • " + error.localizedDescription,at:0)
            }
            busy = false; selected = nil; scan()
        }
    }
}
#if !TESTING
let amber = Color(red:1,green:0.57,blue:0.22)
let ink = Color(red:0.085,green:0.09,blue:0.10)
extension View {
    func card() -> some View {self.padding(16).background(Color.white.opacity(0.055),in:RoundedRectangle(cornerRadius:14))}
    func eyebrow() -> some View {self.font(.system(size:11,weight:.bold,design:.monospaced)).tracking(1.2).foregroundStyle(.secondary)}
}
struct Panel:View {
    @StateObject var d = Desk()
    let timer = Timer.publish(every:3,on:.main,in:.common).autoconnect()
    var body:some View {
        VStack(alignment:.leading,spacing:17) {
            HStack(spacing:13) {
                Image(nsImage:NSApp.applicationIconImage).resizable().frame(width:56,height:56)
                VStack(alignment:.leading,spacing:3) {
                    Text("Drive Renamer").font(.system(size:27,weight:.bold))
                    Text("GREY CAT MEDIA    /    VOLUME NAMES").eyebrow()
                }
                Spacer()
                Button(d.demo ? "Exit practice" : "Try 3 sample drives"){d.toggle()}.disabled(d.busy || d.scanning)
            }
            Label(d.demo ? "PRACTICE   •   Simulated volumes only" : "Rename only   •   Files and disk format stay in place.",systemImage:d.demo ? "play.circle" : "externaldrive.badge.checkmark")
                .font(.headline).foregroundStyle(amber).frame(maxWidth:.infinity,alignment:.leading).padding(12).background(amber.opacity(0.1),in:RoundedRectangle(cornerRadius:9))
            HStack(spacing:20) {
                VStack(alignment:.leading,spacing:9) {
                    Text("DRIVE NAME").eyebrow()
                    TextField("Client_Job",text:$d.job).textFieldStyle(.plain).font(.title2).padding(10).background(.white.opacity(0.94),in:RoundedRectangle(cornerRadius:8)).foregroundColor(.black).environment(\.colorScheme,.light)
                    Toggle("Add sequential numbers  •  _001, _002, …",isOn:$d.numbered).toggleStyle(.checkbox)
                }
                Divider().frame(height:90)
                VStack(alignment:.leading,spacing:8) {
                    Text("NEW NAME").eyebrow()
                    Text(d.label ?? "—").font(.system(size:22,weight:.semibold,design:.monospaced)).foregroundStyle(amber).lineLimit(2).minimumScaleFactor(0.5).textSelection(.enabled)
                    Text(d.selected.map{"Currently " + $0.volume} ?? "No volume selected").foregroundStyle(.secondary).lineLimit(2)
                }.frame(width:300,alignment:.leading)
            }.card().disabled(d.busy)
            HStack {
                Text("EXTERNAL VOLUMES   /   \(d.drives.count)").eyebrow()
                Spacer()
                Button {d.scan()} label:{Image(systemName:"arrow.clockwise")}.disabled(d.busy || d.demo || d.scanning)
            }
            ScrollView {
                VStack(spacing:8) {
                    if d.drives.isEmpty {
                        VStack(spacing:9) {
                            Image(systemName:"externaldrive.badge.plus").font(.system(size:36)).foregroundStyle(.secondary)
                            Text("No external volumes detected").font(.headline)
                            Text("Connect a drive and check that it appears in Finder.").foregroundStyle(.secondary)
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
                    Text(d.status).font(.headline).lineLimit(2)
                    Text(d.hint).foregroundStyle(.secondary)
                }
                Spacer()
                Button {d.submit()} label:{Text(d.busy ? "Renaming…" : d.demo ? "Simulate rename" : "Rename drive").font(.headline).padding(.horizontal,10).padding(.vertical,6)}
                .buttonStyle(.borderedProminent).tint(amber).foregroundStyle(.black).controlSize(.large).disabled(!d.ready)
            }
        }.padding(25).background(ink).frame(minWidth:800,minHeight:620).preferredColorScheme(.dark)
        .onAppear{d.scan()}.onReceive(timer){_ in d.scan()}
    }
    func row(_ disk:Drive)->some View {
        let chosen = d.selected == disk
        return Button {d.select(disk)} label:{
            HStack(spacing:14) {
                Image(systemName:disk.block != nil ? "lock.fill" : chosen ? "checkmark.circle.fill" : "circle").font(.title2).foregroundStyle(chosen ? amber : Color.secondary)
                VStack(alignment:.leading,spacing:4) {
                    Text(disk.volume).font(.headline)
                    Text([disk.model,disk.size,disk.id,disk.format].filter{!$0.isEmpty}.joined(separator:"  ·  ")).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                if let blocked = disk.block {Text(blocked).foregroundStyle(.secondary)}
                else if chosen {Text(d.label ?? "Enter a name").font(.headline.monospaced()).foregroundStyle(amber).lineLimit(2)}
                else {Text("Select").foregroundStyle(.secondary)}
            }.card().contentShape(Rectangle())
        }.buttonStyle(.plain).disabled(d.busy || disk.block != nil)
    }
}
@main struct Renamer:App {
    var body:some Scene {
        Window("Drive Renamer",id:"main"){ Panel() }.defaultSize(width:860,height:695).windowStyle(.hiddenTitleBar)
    }
}
#endif
