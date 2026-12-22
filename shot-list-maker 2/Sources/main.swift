import AppKit
import SwiftUI
if CommandLine.arguments.count==4 && CommandLine.arguments[1]=="--read"{worker(CommandLine.arguments);exit(0)}
final class Delegate:NSObject,NSApplicationDelegate{
 let job=Job()
 var window:NSWindow!
 var monitor:Any?
 func applicationShouldTerminateAfterLastWindowClosed(_ sender:NSApplication)->Bool{true}
 func applicationWillTerminate(_ notification:Notification){job.stop()}
 func applicationDidFinishLaunching(_ notification:Notification){
  let menu=NSMenu()
  func group(_ name:String,_ actions:[(String,String,String)]){
   let entry=menu.addItem(withTitle:name,action:nil,keyEquivalent:"")
   let sub=NSMenu(title:name);entry.submenu=sub
   for (title,selector,key) in actions{
    let item=sub.addItem(withTitle:title,action:NSSelectorFromString(selector),keyEquivalent:key.lowercased())
    if key != key.lowercased(){item.keyEquivalentModifierMask=[.command,.shift]}
   }
  }
  group("Shot List Maker",[("About Shot List Maker","orderFrontStandardAboutPanel:",""),("Hide Shot List Maker","hide:","h"),("Quit Shot List Maker","terminate:","q")])
  group("Edit",[("Undo","undo:","z"),("Redo","redo:","Z"),("Cut","cut:","x"),("Copy","copy:","c"),("Paste","paste:","v"),("Select All","selectAll:","a")])
  group("Window",[("Minimize","performMiniaturize:","m"),("Close","performClose:","w")])
  NSApp.mainMenu=menu
  let panel=NSHostingView(rootView:Panel(j:job))
  window=NSWindow(contentRect:NSRect(x:0,y:0,width:1000,height:735),styleMask:[.titled,.closable,.miniaturizable,.resizable],backing:.buffered,defer:false)
  window.title="Shot List Maker";window.contentView=panel;window.isReleasedWhenClosed=false
  window.minSize=NSSize(width:855,height:674)
  window.center();window.makeKeyAndOrderFront(nil);NSApp.activate(ignoringOtherApps:true)
  monitor=NSEvent.addLocalMonitorForEvents(matching:.keyDown){[weak self] e in
   guard let self=self,NSApp.keyWindow===self.window,e.modifierFlags.intersection(.deviceIndependentFlagsMask)==[.command],e.charactersIgnoringModifiers=="v",!self.job.busy else{return e}
   if self.job.pasteFile(.general){return nil}
   if !(self.window.firstResponder is NSTextView){self.job.paste();return nil}
   return e
  }
 }
}
let app=NSApplication.shared
#if TESTING
if CommandLine.arguments.contains("--verify"){try verify();exit(0)}
#endif
let delegate=Delegate()
app.setActivationPolicy(.regular);app.delegate=delegate;app.run()
