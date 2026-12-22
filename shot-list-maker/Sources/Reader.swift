import AppKit
import Vision
import PDFKit

struct Failure:LocalizedError{
 let message:String
 init(_ s:String){message=s}
 var errorDescription:String?{message}
}
struct Event:Codable{
 let status:String
 var lines:[String]?=nil
 var error:String?=nil
}
func send(_ s:String,_ lines:[String]?=nil,error:String?=nil){
 if var d=try? JSONEncoder().encode(Event(status:s,lines:lines,error:error)){d.append(10);FileHandle.standardOutput.write(d)}
}
func pages(_ range:String,_ count:Int)throws->[Int]{
 guard count>0 else{throw Failure("No pages in file")}
 let r=range.replacingOccurrences(of:" ",with:"").replacingOccurrences(of:"–",with:"-")
 if r.isEmpty || r.lowercased()=="all"{return Array(1...count)}
 var picked=IndexSet()
 for part in r.components(separatedBy:","){
  let v=part.components(separatedBy:"-")
  guard v.count<=2,let a=Int(v.first!),let b=Int(v.last!),a>0,b>=a,b<=count else{throw Failure("Invalid range. Choose pages 1–\(count).")}
  picked.insert(integersIn:a...b)
 }
 return Array(picked)
}
func ocr(_ img:CGImage,_ label:String)throws->[String]{
 send(label+" · Scanning — 0%")
 let request=VNRecognizeTextRequest()
 request.recognitionLevel = .accurate
 request.recognitionLanguages=["en-US"]
 request.usesLanguageCorrection=false
 request.progressHandler={_,v,_ in send(label+" · Scanning — \(Int(v*100))%")}
 do{
  try VNImageRequestHandler(cgImage:img,options:[:]).perform([request])
  let results=(request.results ?? []).sorted{$0.boundingBox.midY > $1.boundingBox.midY}
  var groups=[[VNRecognizedTextObservation]]()
  for r in results{
   if let q=groups.last?.first,abs(q.boundingBox.midY-r.boundingBox.midY)<min(q.boundingBox.height,r.boundingBox.height)*0.45{groups[groups.count-1].append(r)}
   else{groups.append([r])}
  }
  let found=groups.flatMap{$0.sorted{$0.boundingBox.minX<$1.boundingBox.minX}.compactMap{$0.topCandidates(1).first?.string}}
  if !found.isEmpty{send(label+" · Scanning — 100%");return found}
 }catch{}
 send(label+" · Reading printed text")
 let found=PrintReader.read(img)
 guard !found.isEmpty else{throw Failure("No readable text. Try a sharper crop.")}
 send(label+" · Scanning — 100%")
 return found
}
func image(_ url:URL)throws->[String]{
 guard let src=CGImageSourceCreateWithURL(url as CFURL,nil),
 let im=CGImageSourceCreateThumbnailAtIndex(src,0,[kCGImageSourceCreateThumbnailFromImageAlways:true,kCGImageSourceCreateThumbnailWithTransform:true,kCGImageSourceThumbnailMaxPixelSize:3600] as CFDictionary)
 else{throw Failure("Couldn’t open this image.")}
 return try ocr(im,"Image")
}
func pdf(_ url:URL,_ range:String)throws->[String]{
 guard let doc=PDFDocument(url:url), !doc.isLocked else{throw Failure("Unreadable or locked PDF.")}
 let pagesToRead=try pages(range,doc.pageCount)
 var all=[String](),skipped=[String]()
 for (i,n) in pagesToRead.enumerated(){
  let label="Page \(n) (\(i+1) of \(pagesToRead.count))"
  send(label+" · Extracting text")
  do{let lines:[String]=try autoreleasepool {
   guard let p=doc.page(at:n-1) else{throw Failure("Missing page")}
   let body=(p.string ?? "").trimmingCharacters(in:.whitespacesAndNewlines)
   if !body.isEmpty && body.range(of:#"^(?i:page\s*)?\d+(?:\s*/\s*\d+)?$"#,options:.regularExpression)==nil{return body.components(separatedBy:.newlines)}
   let bounds=p.bounds(for:.cropBox),size=max(bounds.width,bounds.height)
   guard size.isFinite,size>0 else{throw Failure("Bad page size")}
   let scale=min(3,3000/size)
   let thumb=p.thumbnail(of:NSSize(width:bounds.width*scale,height:bounds.height*scale),for:.cropBox)
   guard let im=thumb.cgImage(forProposedRect:nil,context:nil,hints:nil) else{throw Failure("Page rendering failed")}
   return try ocr(im,label)
  };all+=lines}catch{skipped.append(String(n))}
 }
 if !skipped.isEmpty{send("Skipped unreadable pages "+skipped.joined(separator:", "),all,error:"Skipped pages "+skipped.joined(separator:", "));exit(0)}
 return all
}
final class Paragraphs:NSObject,XMLParserDelegate{
 var lines=[String](),line="",active=false
 func parser(_ parser:XMLParser,didStartElement e:String,namespaceURI:String?,qualifiedName:String?,attributes:[String:String]){
  if e=="w:t" || e=="a:t"{active=true}
  if ["w:br","a:br","w:p","a:p"].contains(e){flush()}
  if e=="w:tab"{line+=" "}
 }
 func parser(_ parser:XMLParser,foundCharacters text:String){if active{line+=text}}
 func parser(_ parser:XMLParser,didEndElement e:String,namespaceURI:String?,qualifiedName:String?){
  if e=="w:t" || e=="a:t"{active=false}
  if e=="w:p" || e=="a:p"{flush()}
 }
 func flush(){if !line.isEmpty{lines.append(line);line=""}}
}
func unpack(_ args:[String])throws->Data{
 let p=Process(),pipe=Pipe()
 p.executableURL=URL(fileURLWithPath:"/usr/bin/unzip");p.arguments=args
 p.standardOutput=pipe;p.standardError=FileHandle.nullDevice;p.standardInput=FileHandle.nullDevice
 try p.run()
 var d=Data()
 while let part=try pipe.fileHandleForReading.read(upToCount:65536),!part.isEmpty{
  d+=part
  if d.count>32*1024*1024{p.terminate();throw Failure("Office text too large.")}
 }
 p.waitUntilExit();guard p.terminationStatus==0 else{throw Failure("Invalid or protected Office file.")}
 return d
}
func office(_ url:URL,_ range:String)throws->[String]{
 let deck=url.pathExtension.lowercased()=="pptx"
 var files=["word/document.xml"]
 if deck{
  let contents=String(decoding:try unpack(["-Z1",url.path]),as:UTF8.self).components(separatedBy:.newlines)
  files=contents.filter{$0.range(of:#"^ppt/slides/slide[0-9]+\.xml$"#,options:.regularExpression) != nil}.sorted{$0.localizedStandardCompare($1) == .orderedAscending}
  if let doc=try? XMLDocument(data:unpack(["-p",url.path,"ppt/presentation.xml"]),options:.nodeLoadExternalEntitiesNever),
     let rels=try? XMLDocument(data:unpack(["-p",url.path,"ppt/_rels/presentation.xml.rels"]),options:.nodeLoadExternalEntitiesNever){
   let rel=(try? rels.nodes(forXPath:"//*[local-name()='Relationship']")) ?? []
   var paths=[String:String]()
   for case let r as XMLElement in rel{if let id=r.attribute(forName:"Id")?.stringValue,let t=r.attribute(forName:"Target")?.stringValue{paths[id]="ppt/"+t}}
   var ordered=[String]()
   for case let slide as XMLElement in (try? doc.nodes(forXPath:"//*[local-name()='sldId']")) ?? []{
    if let id=slide.attributes?.first(where:{$0.name=="r:id"})?.stringValue,let path=paths[id],files.contains(path){ordered.append(path)}
   }
   if ordered.count==files.count{files=ordered}
  }
 }
 var lines=[String]()
 for i in try pages(range,files.count){
  send(deck ? "Reading slide \(i)":"Reading Word text")
  let p=XMLParser(data:try unpack(["-p",url.path,files[i-1]])),d=Paragraphs()
  p.shouldResolveExternalEntities=false;p.delegate=d
  guard p.parse() else{throw Failure("Couldn’t parse Office text.")}
  lines+=d.lines
 }
 return lines
}
func worker(_ args:[String]){
 send("Loading reader")
 do{
  let url=URL(fileURLWithPath:args[2]),range=args[3]
  let lines:[String]
  switch url.pathExtension.lowercased(){
  case "pdf":lines=try pdf(url,range)
  case "docx","pptx":lines=try office(url,range)
  case "txt":lines=try String(contentsOf:url,encoding:.utf8).components(separatedBy:.newlines)
  default:lines=try image(url)
  }
  let clean=lines.filter{!$0.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty}
  guard !clean.isEmpty else{throw Failure("No text found. Export image-only slides to PDF.")}
  send("Read",clean)
 }catch{send("Failed",error:error.localizedDescription)}
}
