import AppKit
import SwiftUI
import UniformTypeIdentifiers

private let ink=Color(red:0.115,green:0.125,blue:0.135)
private let muted=Color(red:0.36,green:0.38,blue:0.4)
private let accent=Color(red:0.80,green:0.19,blue:0.14)
private let edge=Color(white:0.865)
private let paper=Color(red:0.965,green:0.965,blue:0.956)

final class NameView:NSTextView {
 var files:((NSPasteboard)->Bool)?
 override func insertText(_ string:Any,replacementRange:NSRange){
  if let s=string as? String{super.insertText(Clean.typing(s),replacementRange:replacementRange)}
  else if let s=string as? NSAttributedString{super.insertText(Clean.typing(s.string),replacementRange:replacementRange)}
  else{super.insertText(string,replacementRange:replacementRange)}
 }
 override func paste(_ sender:Any?){
  if files?(.general)==true{return}
  if let s=NSPasteboard.general.string(forType:.string){insertText(s,replacementRange:selectedRange())}
 }
}
struct Editor:NSViewRepresentable{
 @Binding var value:String
 var editable:Bool
 let job:Job
 final class Bridge:NSObject,NSTextViewDelegate{
  var parent:Editor
  init(_ p:Editor){parent=p}
  func textDidChange(_ obj:Notification){
   guard let tv=obj.object as? NSTextView else{return}
   let clean=Clean.typing(tv.string)
   if clean != tv.string{let selection=tv.selectedRange();tv.string=clean;tv.setSelectedRange(selection)}
   parent.value=clean
  }
 }
 func makeCoordinator()->Bridge{Bridge(self)}
 func makeNSView(context:Context)->NSScrollView{
  let scroll=NSScrollView()
  scroll.hasVerticalScroller=true;scroll.autohidesScrollers=true;scroll.borderType = .noBorder
  let tv=NameView(frame:scroll.contentView.bounds)
  tv.isRichText=false;tv.allowsUndo=true;tv.isAutomaticQuoteSubstitutionEnabled=false;tv.isAutomaticDashSubstitutionEnabled=false
  tv.isAutomaticSpellingCorrectionEnabled=false;tv.isContinuousSpellCheckingEnabled=false
  tv.font = .monospacedSystemFont(ofSize:14,weight:.regular)
  tv.textContainerInset=NSSize(width:10,height:10)
  tv.textColor=NSColor(white:0.12,alpha:1);tv.backgroundColor = .white;tv.insertionPointColor = .black
  tv.minSize=NSSize(width:0,height:0);tv.maxSize=NSSize(width:CGFloat.greatestFiniteMagnitude,height:CGFloat.greatestFiniteMagnitude)
  tv.isVerticallyResizable=true;tv.isHorizontallyResizable=false;tv.autoresizingMask=[.width]
  tv.textContainer?.containerSize=NSSize(width:scroll.contentSize.width,height:CGFloat.greatestFiniteMagnitude)
  tv.textContainer?.widthTracksTextView=true;tv.delegate=context.coordinator
  tv.files={ [weak job] pb in job?.pasteFile(pb) ?? false }
  scroll.documentView=tv;return scroll
 }
 func updateNSView(_ scroll:NSScrollView,context:Context){
  context.coordinator.parent=self
  if let tv=scroll.documentView as? NameView{
   if tv.string != value{tv.string=value;tv.undoManager?.removeAllActions(withTarget:tv)}
   tv.isEditable=editable
  }
 }
}
struct DropBox:NSViewRepresentable {
 let job:Job
 class Target:NSView{
  var job:Job!
  override func draggingEntered(_ sender:NSDraggingInfo)->NSDragOperation{job.busy ? []:.copy}
  override func performDragOperation(_ sender:NSDraggingInfo)->Bool{job.pasteFile(sender.draggingPasteboard)}
  override func mouseDown(with event:NSEvent){if !job.busy{job.choose()}}
  override func resetCursorRects(){addCursorRect(bounds,cursor:.pointingHand)}
 }
 func makeNSView(context:Context)->Target{let t=Target();t.job=job;t.registerForDraggedTypes([.fileURL,.png,.tiff]);return t}
 func updateNSView(_ v:Target,context:Context){}
}
struct Action:ButtonStyle{
 let color:Color
 func makeBody(configuration:Configuration)->some View{configuration.label.font(.system(size:15,weight:.semibold)).frame(maxWidth:.infinity,minHeight:44).foregroundColor(.white).background(color.opacity(configuration.isPressed ? 0.75:1)).cornerRadius(9)}
}
extension View {
 func card()->some View{background(Color.white).clipShape(RoundedRectangle(cornerRadius:12)).overlay(RoundedRectangle(cornerRadius:12).stroke(edge))}
}
struct Panel:View{
 @ObservedObject var j:Job
 func label(_ s:String)->some View{Text(s).font(.system(size:15,weight:.semibold)).foregroundColor(ink)}
 var entry:Binding<String>{Binding(get:{j.pasted},set:{j.pasted=$0;j.refresh()})}
 var output:Binding<String>{Binding(get:{j.result},set:{j.result=$0;j.changed=true})}
 var drop:some View{
  VStack(spacing:6){
   HStack{Image(systemName:"square.and.arrow.down").foregroundColor(accent);label("Drop files here or click to browse")}
   Text("Images  ·  PDF  ·  TXT  ·  DOCX  ·  PPTX").foregroundColor(muted)
  }.frame(maxWidth:.infinity,minHeight:74).background(paper).overlay(RoundedRectangle(cornerRadius:9).strokeBorder(Color.gray.opacity(0.5),style:StrokeStyle(lineWidth:1,dash:[5,4]))).overlay(DropBox(job:j)).opacity(j.busy ? 0.55:1)
 }
 var queue:some View{
  ScrollView{
   LazyVStack(spacing:0){
    ForEach($j.files){$file in
     VStack(alignment:.leading,spacing:5){
      HStack{
       Image(systemName:"doc").foregroundColor(muted)
       Text(file.url.lastPathComponent).fontWeight(.medium).lineLimit(1).truncationMode(.middle)
       Spacer()
       Button{let id=file.id;j.files.removeAll{$0.id==id};j.refresh()}label:{Image(systemName:"xmark.circle.fill").foregroundColor(muted)}.buttonStyle(.plain).disabled(j.busy).help("Remove file")
      }
      if file.supportsRange{
       HStack{Text("Pages / slides").foregroundColor(muted);TextField("All or 2–5, 8",text:$file.range).textFieldStyle(.roundedBorder).disabled(j.busy)}
      }
      Text(file.status).font(.system(size:12,weight:.medium)).foregroundColor(file.error ? accent:muted).fixedSize(horizontal:false,vertical:true)
     }.padding(.vertical,8)
     Divider()
    }
   }
  }.frame(minHeight:82,idealHeight:128,maxHeight:180)
 }
 var left:some View{
  VStack(alignment:.leading,spacing:11){
   HStack{label("Sources");Spacer();Button{j.paste()}label:{Label("Paste",systemImage:"doc.on.clipboard")}.disabled(j.busy)}
   drop
   if !j.files.isEmpty{queue}
   HStack{label("Type or paste names");Spacer();if j.hasText{Button("Clear"){j.pasted="";j.refresh()}.buttonStyle(.link).disabled(j.busy)}}
   Editor(value:entry,editable:!j.busy,job:j).frame(minHeight:70,maxHeight:.infinity).card().overlay(alignment:.topLeading){
    if j.pasted.isEmpty{Text("One shot per line…").foregroundColor(.gray).padding(.horizontal,15).padding(.vertical,11).allowsHitTesting(false)}
   }
   Text("Spaces become underscores as you type.").font(.system(size:12)).foregroundColor(muted)
   HStack{label("Instructions");Text("Optional").foregroundColor(muted);Spacer()
    Button{j.help.toggle()}label:{Image(systemName:"questionmark.circle")}.buttonStyle(.plain).popover(isPresented:$j.help){VStack(alignment:.leading,spacing:10){
     label("Local cleanup rules")
     Text("Separate instructions with commas. Names, spelling and shot numbers are kept by default.")
     Text("Ignore page numbers\nIgnore slide numbers\nKeep talent names\nRemove leading numbers\nLowercase or uppercase\nSkip lines containing notes\nOnly lines containing talent").textSelection(.enabled)
     Text("Use your own word after “containing”. Other requests are flagged for manual review.").foregroundColor(muted)
    }.padding(20).frame(width:320)}
   }
   TextField("Ignore page numbers, keep talent names",text:$j.rules,axis:.vertical).lineLimit(1...3).textFieldStyle(.plain).padding(10).card().disabled(j.busy)
   if !Clean.unknown(j.rules).isEmpty{Text("Unrecognized · "+Clean.unknown(j.rules).joined(separator:", ")).foregroundColor(accent).font(.caption).lineLimit(2)}
   if j.busy{
    Button{j.stop()}label:{Label("Stop reading",systemImage:"stop.fill")}.buttonStyle(Action(color:accent)).keyboardShortcut(.cancelAction)
   }else{
    Button{j.go()}label:{HStack{Text(j.ran ? "Run again":"GO");Image(systemName:"arrow.right")}}.buttonStyle(Action(color:j.ready ? accent:.gray)).keyboardShortcut(.return,modifiers:.command).disabled(!j.ready)
   }
  }.padding(18).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.top).card()
 }
 var right:some View{
  VStack(alignment:.leading,spacing:12){
   HStack{label("Folder names");Spacer();Text("\(j.count) shots").monospacedDigit().foregroundColor(muted)}
   Divider()
   Editor(value:output,editable:!j.busy,job:j).overlay{
    if j.result.isEmpty{
     VStack(spacing:12){
      Image(systemName:"folder").font(.system(size:37,weight:.light)).foregroundColor(muted)
      label(j.busy ? "Reading your sources…":"Your list will appear here")
      Text("Review and edit names before saving.").foregroundColor(muted)
     }.allowsHitTesting(false)
    }
   }
   Divider()
   HStack{Text("Duplicates and orientation pairs merge on save.").font(.system(size:12)).foregroundColor(muted);Spacer()
    Button("Copy"){let p=NSPasteboard.general;p.clearContents();p.setString(Clean.list(j.result.components(separatedBy:.newlines)),forType:.string);j.status="Copied folder names"}.disabled(j.busy || j.result.isEmpty)}
   Button{j.save()}label:{Label("Save .txt",systemImage:"square.and.arrow.down")}.buttonStyle(Action(color:j.result.isEmpty || j.busy ? .gray:ink)).keyboardShortcut("s").disabled(j.busy || j.result.isEmpty)
  }.padding(18).frame(maxWidth:.infinity,maxHeight:.infinity).card()
 }
 var body:some View{
  VStack(spacing:16){
   HStack(spacing:12){
    Image(systemName:"text.viewfinder").font(.system(size:30,weight:.medium)).foregroundColor(accent)
    Text("Shot List Maker").font(.system(size:27,weight:.bold)).tracking(-0.8)
    Spacer()
    Label("Offline",systemImage:"lock.fill").font(.system(size:12,weight:.medium)).foregroundColor(muted)
    Button("New list"){j.reset()}.disabled(j.busy)
   }
   HStack(spacing:16){left;right}
   HStack(spacing:8){
    Circle().fill(j.warn || j.busy ? accent:Color(red:0.16,green:0.5,blue:0.33)).frame(width:8,height:8)
    Text(j.status).fontWeight(.medium);if !j.phase.isEmpty{Text("·  "+j.phase).foregroundColor(muted)}
    Spacer();Text("\(j.seconds)s").monospacedDigit().foregroundColor(muted)
   }.font(.system(size:13)).frame(minHeight:20)
  }.padding(22).frame(minWidth:850,minHeight:650).background(paper).foregroundColor(ink).preferredColorScheme(.light)
 }
}
extension Job{
 func paste(){
  if pasteFile(.general){return}
  if let s=NSPasteboard.general.string(forType:.string){pasted+=(pasted.isEmpty ? "":"\n")+Clean.typing(s);refresh()}
  else{status="Copy a file, screenshot or text first."}
 }
 func reset(){
  if ready || !result.isEmpty{
   let a=NSAlert();a.messageText="Clear this list and all staged sources?";a.addButton(withTitle:"Clear");a.addButton(withTitle:"Cancel")
   if a.runModal() != .alertFirstButtonReturn{return}
  }
  files=[];result="";pasted="";rules="";seconds=0;ran=false;changed=false;refresh()
 }
}
