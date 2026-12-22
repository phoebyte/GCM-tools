import AppKit
import SwiftUI
struct InputFile:Identifiable{
 let id=UUID()
 let url:URL
 var range=""
 var status="Ready — tap GO"
 var error=false
 var lines=[String]()
 var clipboard:Data?=nil
 var supportsRange:Bool{["pdf","pptx"].contains(url.pathExtension.lowercased())}
}
enum Clean {
 static func typing(_ s:String)->String{s.replacingOccurrences(of:" ",with:"_").replacingOccurrences(of:"\t",with:"_").replacingOccurrences(of:" ",with:"_")}
 static func replace(_ s:String,_ p:String,_ with:String="")->String{s.replacingOccurrences(of:p,with:with,options:.regularExpression)}
 static func instructions(_ s:String)->[String]{
  s.lowercased().replacingOccurrences(of:" and ",with:";").components(separatedBy:CharacterSet(charactersIn:";,\n.")).map{$0.trimmingCharacters(in:.whitespacesAndNewlines)}.filter{!$0.isEmpty}
 }
 static func unknown(_ s:String)->[String]{
  instructions(s).filter{item in !["ignore page numbers","remove page numbers","ignore slide numbers","remove slide numbers","keep talent names","keep numbers","keep shot numbers","lowercase","uppercase","remove bullets","remove leading numbers","ignore blank lines","keep capitalization","dedupe","merge vertical/horizontal"].contains(item) && !item.hasPrefix("skip lines containing ") && !item.hasPrefix("only lines containing ")}
 }
 static func list(_ lines:[String],_ commands:String="")->String{
  let rules=instructions(commands)
  var output=[String](),seen=Set<String>()
  let trim=CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn:"_"))
  for original in lines{
   var v=original.trimmingCharacters(in:trim)
   if v.isEmpty{continue}
   if rules.contains(where:{$0.contains("page numbers") || $0.contains("slide numbers")}) {
    if v.range(of:#"(?i)^(?:(?:page|slide)[ _.:#-]*)?\d+(?:[ _]*(?:of|/)[ _]*\d+)?$"#,options:.regularExpression) != nil{continue}
    v=replace(v,#"(?i)(?:[ _|–-]+(?:page|slide)[ _.:#-]*\d+(?:[ _]*(?:of|/)[ _]*\d+)?)$"#)
   }
   let plain=v.lowercased().replacingOccurrences(of:"_",with:" ")
   if rules.contains(where:{($0.hasPrefix("skip lines containing ") && plain.contains(String($0.dropFirst("skip lines containing ".count)))) || ($0.hasPrefix("only lines containing ") && !plain.contains(String($0.dropFirst("only lines containing ".count))))}){continue}
   if rules.contains("remove leading numbers"){v=replace(v,#"^\d+[.)_ -]+"#)}
   v=replace(v,#"^[•▪◦●]+[\s_]*"#)
   let cleaned=replace(replace(v,#"(?i)^[\[(]?(?:vertical|horizontal)[\])]?[ _–—/|:-]+"#),#"(?i)(?:[ _–—/|:-]+[\[(]?(?:vertical|horizontal)[\])]?)+$"#)
   if !cleaned.isEmpty{v=cleaned}
   v=replace(v,#"[\s_/:\\\x00-\x1F]+"#,"_").trimmingCharacters(in:trim)
   if v.isEmpty || v=="." || v==".."{continue}
   if rules.contains("lowercase"){v=v.lowercased()}else if rules.contains("uppercase"){v=v.uppercased()}
   if seen.insert(v.precomposedStringWithCanonicalMapping.lowercased()).inserted{output.append(v)}
  }
  return output.joined(separator:"\n")
 }
 static func save(_ text:String,to url:URL)throws{
  let final=list(text.components(separatedBy:.newlines))
  guard !final.isEmpty else{throw Failure("No names to save.")}
  try Data((final+"\n").utf8).write(to:url,options:.atomic)
 }
}
final class Job:ObservableObject {
 @Published var help=false
 @Published var files=[InputFile]()
 @Published var pasted=""
 @Published var rules=""
 @Published var result=""
 @Published var status="Add files or type a list to begin."
 @Published var busy=false
 @Published var ran=false
 @Published var seconds=0
 @Published var phase=""
 @Published var changed=false
 @Published var warn=false
 var proc:Process?
 var token=UUID(),index=0
 var clock:Timer?
 var started=ProcessInfo.processInfo.systemUptime
 var last=ProcessInfo.processInfo.systemUptime
 var temp:URL?
 var timeout=85.0
 var hasText:Bool{!pasted.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty}
 var count:Int{result.split(separator:"\n").count}
 var ready:Bool{hasText || !files.isEmpty}
 func refresh(){if !busy{warn=false;status=ready ? "Ready — tap GO":"Add files or type a list to begin."}}
 func stage(_ urls:[URL]){
  guard !busy else{return}
  for u in urls where u.isFileURL && !files.contains(where:{$0.url==u}){files.append(InputFile(url:u))}
  refresh()
 }
 func pasteFile(_ pb:NSPasteboard)->Bool{
  guard !busy else{return false}
  if let urls=pb.readObjects(forClasses:[NSURL.self],options:[.urlReadingFileURLsOnly:true]) as? [URL],!urls.isEmpty{stage(urls);return true}
  for type in [NSPasteboard.PasteboardType.png,.tiff] {
   if let data=pb.data(forType:type){
    let name="Pasted screenshot \(files.count+1)."+(type == .png ? "png":"tiff")
    files.append(InputFile(url:FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathComponent(name),clipboard:data));refresh();return true
   }
  }
  return false
 }
 func choose(){
  let panel=NSOpenPanel();panel.allowsMultipleSelection=true;panel.canChooseDirectories=false
  panel.prompt="Stage files";panel.message="Images, PDF, TXT, DOCX or PPTX"
  if panel.runModal() == .OK {stage(panel.urls)}
 }
 func save(){
  let panel=NSSavePanel();panel.allowedContentTypes=[.plainText];panel.nameFieldStringValue="Shot_List.txt"
  guard panel.runModal() == .OK,let url=panel.url else{return}
  do{try Clean.save(result,to:url);changed=false;warn=false;status="Saved "+url.lastPathComponent}catch{warn=true;status=error.localizedDescription}
 }
 func preview(){
  result=Clean.list(pasted.components(separatedBy:.newlines)+files.flatMap{$0.lines},rules)
  changed=false
 }
 func go(){
  guard !busy,ready else{return}
  if changed && !result.isEmpty{
   let alert=NSAlert();alert.messageText="Replace your edited list?";alert.informativeText="Running again rebuilds the list from the inputs."
   alert.addButton(withTitle:"Run again");alert.addButton(withTitle:"Cancel")
   if alert.runModal() != .alertFirstButtonReturn{return}
  }
  seconds=0;started=ProcessInfo.processInfo.systemUptime;last=started
  busy=true;ran=true;index=0;warn=false;status="Loading reader";phase="";token=UUID()
  for i in files.indices{files[i].lines=[];files[i].error=false;files[i].status="Queued"}
  preview()
  clock=Timer(timeInterval:0.2,repeats:true){[weak self] _ in self?.tick()}
  RunLoop.main.add(clock!,forMode:.common)
  next()
 }
 func tick(){
  guard busy else{return}
  let now=ProcessInfo.processInfo.systemUptime;seconds=Int(now-started)
  if now-last>=timeout && index<files.count{
   terminate();files[index].error=true;files[index].status="Timed out — try a shorter range";advance()
  }
 }
 func terminate(){
  token=UUID()
  if let p=proc,p.isRunning{kill(p.processIdentifier,SIGKILL)}
  proc=nil
  if let tmp=temp{try? FileManager.default.removeItem(at:tmp);temp=nil}
 }
 func stop(){
  guard busy else{return}
  terminate();clock?.invalidate()
  for i in index..<files.count{files[i].status="Stopped — tap GO to retry"}
  busy=false;phase="";status="Stopped · \(count) names kept"
 }
 func advance(){
  terminate();index+=1;preview();let run=token
  DispatchQueue.main.async{[weak self] in if self?.token==run && self?.busy==true{self?.next()}}
 }
 func next(){
  guard index<files.count else{
   clock?.invalidate();busy=false;phase="";let issues=files.filter{$0.error}.count
   warn=issues>0 || count==0;status="\(count) names"+(issues>0 ? " · \(issues) file(s) need attention":count==0 ? " · Check the inputs":" · Ready to save");return
  }
  let f=files[index],run=UUID();token=run
  status="Reading \(index+1) of \(files.count)";phase="Loading reader";files[index].status=phase;last=ProcessInfo.processInfo.systemUptime
  let p=Process(),pipe=Pipe()
  do{
   if let data=f.clipboard{
    let folder=f.url.deletingLastPathComponent()
    try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true,attributes:[.posixPermissions:0o700])
    temp=folder;try data.write(to:f.url)
   }
   p.executableURL=Bundle.main.executableURL
   p.arguments=["--read",f.url.path,f.range];p.standardOutput=pipe;p.standardError=FileHandle.nullDevice
   try p.run();proc=p
  }catch{files[index].error=true;files[index].status=error.localizedDescription;advance();return}
  DispatchQueue.global(qos:.userInitiated).async{ [weak self] in
   let handle=pipe.fileHandleForReading
   var pending=Data()
   while true{
    let part=handle.availableData
    if part.isEmpty{break}
    pending.append(part)
    while let pos=pending.firstIndex(of:10){
     let line=pending.prefix(upTo:pos)
     if let event=try? JSONDecoder().decode(Event.self,from:line){
      DispatchQueue.main.async{[weak self] in self?.receive(event,run)}
     }
     pending.removeSubrange(...pos)
    }
   }
   p.waitUntilExit()
   DispatchQueue.main.async{[weak self] in self?.receive(Event(status:"Failed",error:"Reader exited. Try another file."),run)}
  }
 }
 func receive(_ event:Event,_ run:UUID){
  guard busy,token==run,index<files.count else{return}
  if phase != event.status {last=ProcessInfo.processInfo.systemUptime}
  phase=event.status;files[index].status=phase
  if event.lines != nil || event.error != nil{
   files[index].lines=event.lines ?? []
   files[index].error=event.error != nil
   files[index].status=event.error ?? "Read · \(files[index].lines.count) lines"
   advance()
  }
 }
}
