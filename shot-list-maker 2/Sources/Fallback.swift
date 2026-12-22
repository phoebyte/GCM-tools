import AppKit
// A small CPU-only fallback for clean, high-contrast, horizontal type.
enum PrintReader {
 struct Glyph { var symbol:String; var pixels:[Float]; var ratio:Float; var height:Float }
 static func raster(_ image:CGImage)->([UInt8],Int,Int) {
  let w=image.width,h=image.height
  var bytes=[UInt8](repeating:255,count:w*h)
  bytes.withUnsafeMutableBytes { p in
   guard let c=CGContext(data:p.baseAddress,width:w,height:h,bitsPerComponent:8,bytesPerRow:w,space:CGColorSpaceCreateDeviceGray(),bitmapInfo:0) else { return }
   c.draw(image,in:CGRect(x:0,y:0,width:w,height:h))
  }
  if bytes.reduce(0,{$0+Int($1)}) < bytes.count*127 { for i in bytes.indices {bytes[i]=255-bytes[i]} }
  return (bytes,w,h)
 }
 static func spans(_ indices:Range<Int>,_ hit:(Int)->Bool)->[Range<Int>]{
  var out=[Range<Int>](),start:Int?
  for i in indices { if hit(i){ if start==nil{start=i} }else if let a=start{out.append(a..<i);start=nil} }
  if let a=start{out.append(a..<indices.upperBound)}
  return out
 }
 static func feature(_ bytes:[UInt8],_ w:Int,_ x:Range<Int>,_ y:Range<Int>,_ scale:Float,_ text:String="")->Glyph?{
  let active=spans(y){j in x.contains{bytes[j*w+$0]<156}}
  guard let a=active.first?.lowerBound,let b=active.last?.upperBound else{return nil}
  let wide=x.count, high=b-a
  var pixels=[Float](repeating:0,count:16*20)
  for j in 0..<20 {for i in 0..<16 {
   let xx=x.lowerBound+min(wide-1,(2*i+1)*wide/32)
   let yy=a+min(high-1,(2*j+1)*high/40)
   pixels[j*16+i]=Float(255-bytes[yy*w+xx])/255
  }}
  return Glyph(symbol:text,pixels:pixels,ratio:Float(wide)/Float(high),height:Float(high)/scale)
 }
 static func font(_ name:String, size:CGFloat)->NSFont {
  NSFont(name:name,size:size) ?? NSFont.systemFont(ofSize:size)
 }
 static let samples:[Glyph]={
  var out=[Glyph]()
  for f in [NSFont.systemFont(ofSize:32),NSFont.systemFont(ofSize:28),NSFont.systemFont(ofSize:22),NSFont.boldSystemFont(ofSize:32),font("Arial",size:32),font("Helvetica Neue",size:26),NSFont.monospacedSystemFont(ofSize:28,weight:.regular)] {
   for ch in "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_&.,()/#+".map({String($0)}) + ["Ta","Te","To","Tu","Ty","Tr","Ti","Tw","Va","Vo","Wa","Wo","Ya","Yo","Fa","Pa","ro","ra","re","ri","ru","rt","ry","rn","fi","ff","fl","ft","tt","st","th","ch","sh","oo","an","nt","Av","AT","VA","WA"] {
    guard let c=CGContext(data:nil,width:72,height:72,bitsPerComponent:8,bytesPerRow:0,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue) else { continue }
    c.setFillColor(gray:1,alpha:1);c.fill(CGRect(x:0,y:0,width:72,height:72))
    let line=CTLineCreateWithAttributedString(NSAttributedString(string:String(ch),attributes:[.font:f,.foregroundColor:NSColor.black]))
    c.textPosition=CGPoint(x:10,y:20);CTLineDraw(line,c)
    guard let image=c.makeImage() else { continue }
    let (r,w,h)=raster(image)
    let xs=spans(0..<w){i in (0..<h).contains{r[$0*w+i]<156}}
    if let l=xs.first?.lowerBound,let u=xs.last?.upperBound,let g=feature(r,w,l..<u,0..<h,Float(f.capHeight),String(ch)){out.append(g)}
   }
  }
  return out
 }()
 static func read(_ image:CGImage)->[String]{
  let (r,w,h)=raster(image)
  guard !samples.isEmpty else {return []}
  let bands=spans(0..<h){j in (0..<w).contains{r[j*w+$0]<156}}
  var out=[String]()
  for band in bands where band.count>=7 && band.count<240{
   let cols=spans(0..<w){i in band.contains{r[$0*w+i]<156}}
   if cols.count>350 || cols.count<2 {continue}
   var last=cols[0].lowerBound,line="",sum:Float=0
   for x in cols{
    guard let g=feature(r,w,x,band,Float(band.count)) else{continue}
    var best:Float=10,symbol=""
    for sample in samples {
     let ratio=abs(log(g.ratio/sample.ratio))
     if ratio>0.55 {continue}
     var distance=ratio*0.075+abs(g.height-sample.height)*0.14
     for i in sample.pixels.indices {let v=g.pixels[i]-sample.pixels[i];distance+=v*v/320}
     if distance<best{symbol=sample.symbol;best=distance}
    }
    if x.lowerBound-last>Int(Double(band.count)*0.31){line+=" "}
    if symbol=="I",line.last?.isLowercase==true{symbol="l"};line+=symbol;last=x.upperBound;sum+=best
   }
   if sum/Float(cols.count)<0.17 && !line.isEmpty {out.append(line)}
  }
  return out
 }
}
