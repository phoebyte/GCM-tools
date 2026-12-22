import Foundation

struct RenameOperation {
    let scan: () throws -> [Drive]
    let apply: (Plan) throws -> Void
    let pause: () -> Void

    func perform(_ plan:Plan) throws -> Drive {
        if let issue = plan.problem(try scan()) {throw Issue(issue)}
        try apply(plan)
        for _ in 0..<12 {
            pause()
            let live = try scan()
            if let d = live.first(where:{plan.drive.sameDevice($0)}), d.volume == plan.name {return d}
        }
        throw Issue("Name could not be verified. Check Finder before retrying.")
    }
}

#if !TESTING
extension Disk {
    static func rename(_ plan:Plan) throws -> Drive {
        let op = RenameOperation(scan:scan,apply:{ request in
            let current = URL(fileURLWithPath:request.drive.mount,isDirectory:true)
            // Resolve a reference to this mounted volume before the final identity check.
            guard let ref = (current as NSURL).fileReferenceURL(),
                  let session = DASessionCreate(nil),
                  inspect(current,session:session) == request.drive else {
                throw Issue("Drive changed. Select again.")
            }
            var target = ref
            var values = URLResourceValues()
            values.volumeName = request.name
            try target.setResourceValues(values)
        },pause:{Thread.sleep(forTimeInterval:0.2)})
        return try op.perform(plan)
    }
}
#endif
