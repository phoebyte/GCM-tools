import AppKit
import SwiftUI
func verify()throws{
 let substitute = PrintReader.font("MissingFont-5C3AE533", size:26)
 precondition(substitute.fontName == NSFont.systemFont(ofSize:26).fontName && substitute.pointSize == 26)
 print("PASS missing font substitution")
 let dir=FileManager.default.temporaryDirectory.appendingPathComponent("ShotListTests-"+UUID().uuidString)
 try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
 print("Testing in",dir.path)
 let shot=dir.appendingPathComponent("Screenshot.png")
 let input="Girl in tub\nDog in pool\nPerson with small bottle\nTalent 4\nTalent 6 with product"
 let expected="Girl_in_tub\nDog_in_pool\nPerson_with_small_bottle\nTalent_4\nTalent_6_with_product"
 let w=NSWindow(contentRect:NSRect(x:0,y:0,width:620,height:265),styleMask:[.titled],backing:.buffered,defer:false)
 let t=NSTextView(frame:w.contentView!.bounds)
 t.backgroundColor = .white;t.textColor = .black;t.font = .systemFont(ofSize:32);t.textContainerInset=NSSize(width:25,height:18)
 t.string=input;w.contentView!.addSubview(t);t.layoutManager?.ensureLayout(for:t.textContainer!)
 let rep=t.bitmapImageRepForCachingDisplay(in:t.bounds)!
 t.cacheDisplay(in:t.bounds,to:rep)
 try rep.representation(using:.png,properties:[:])!.write(to:shot)
 let j=Job()
 func wait(){
  let end=Date().addingTimeInterval(25)
  while j.busy && Date()<end {RunLoop.main.run(until:Date().addingTimeInterval(0.02))}
  print("Result",j.files.map{$0.status},j.result)
  precondition(!j.busy)
 }
 func expect(_ value:Bool,_ name:String){
  guard value else{print("FAIL",name);exit(2)}
  print("PASS",name)
 }
 let v=NameView(frame:t.bounds);v.isRichText=false;w.contentView!.addSubview(v)
 for c in "Girl in tub"{v.insertText(String(c),replacementRange:v.selectedRange())}
 expect(v.string=="Girl_in_tub","live underscores")
 v.insertText(" new",replacementRange:NSRange(location:4,length:0))
 expect(v.string=="Girl_new_in_tub","middle insertion")
 j.stage([shot]);expect(j.files.first?.status=="Ready — tap GO" && !j.busy && j.proc==nil && j.result.isEmpty,"stage only")
 j.go();wait()
 let out=dir.appendingPathComponent("names.txt")
 try Clean.save(j.result,to:out)
 let saved=try String(contentsOf:out,encoding:.utf8)
 expect(saved==expected+"\n","PNG screenshot through GO and UTF-8 save")
 j.files=[];j.pasted=Clean.typing("Girl in tub Vertical\nGirl in tub - Horizontal\nGirl in tub\nTalent 4\nPage 7\n6")
 j.rules="ignore page numbers, keep talent names";j.go();wait()
 expect(j.result=="Girl_in_tub\nTalent_4","pairs, duplicates and page numbers")
 j.pasted="";j.rules=""
 let pdf=dir.appendingPathComponent("mixed.pdf")
 var box=CGRect(x:0,y:0,width:620,height:265)
 let cg=CGContext(pdf as CFURL,mediaBox:&box,nil)!
 for line in ["Skip this","Studio Table",""]{
  cg.beginPDFPage(nil)
  if line.isEmpty{cg.draw(rep.cgImage!,in:box)}
  else{cg.textPosition=CGPoint(x:30,y:150);CTLineDraw(CTLineCreateWithAttributedString(NSAttributedString(string:line,attributes:[.font:NSFont.systemFont(ofSize:32)])),cg)}
  cg.endPDFPage()
 }
 cg.closePDF()
 let bad=dir.appendingPathComponent("broken.png")
 try Data("broken".utf8).write(to:bad)
 j.stage([bad,pdf,shot]);j.files[1].range="2-3";j.go();wait()
 expect(j.files[0].error && !j.files[2].error,"bad file isolation")
 expect(!j.files[1].error && j.files[1].lines.count==6 && j.result=="Studio_Table\n"+expected,"range, native PDF text and image-only page")
 j.go();j.stop();expect(!j.busy && j.proc==nil,"Stop")
 j.files=[];j.stage([shot]);j.timeout=0;j.go();j.tick();wait();expect(j.files[0].status.contains("Timed out"),"watchdog")
 print("All checks passed")
}
