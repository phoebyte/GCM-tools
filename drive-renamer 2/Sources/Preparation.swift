import Foundation

struct Preparation {
    let scan: () throws -> [Drive]
    let resolve: (Drive) throws -> Bool
    let format: (String, UUID) throws -> Void
    let verify: (Plan) throws -> Bool

    func perform(_ plan: Plan, checked: Bool, input: String) throws {
        let d = plan.drive
        guard checked, input == plan.phrase, d.block == nil, d.token != 0, d.sliceToken != 0,
              d.id.range(of:#"^disk[1-9][0-9]*$"#, options:.regularExpression) != nil,
              d.partition.range(of:"^" + d.id + "s[1-9][0-9]*$",options:.regularExpression) != nil,
              let target = UUID(uuidString:d.uuid), target.uuidString == d.uuid,
              d.uuid != "00000000-0000-0000-0000-000000000000",
              plan.name.count > 4, let n = Int(plan.name.suffix(3)),
              Plan.label(String(plan.name.dropLast(4)),n) == plan.name
        else {throw Issue("Missing confirmation or invalid drive identity.")}
        let fresh = try scan()
        guard plan.authorized(checked,input,fresh), fresh.filter({$0.uuid == d.uuid}).count == 1,
              try resolve(d) else {throw Issue("Drive, files or mount changed. Select again.")}
        try format(plan.name,target)
        guard try verify(plan) else {
            throw Issue("Format may have completed. Verify in Disk Utility before continuing.")
        }
    }
    static func matches(_ plan: Plan, _ d: Drive) -> Bool {
        d.token == plan.drive.token && d.id == plan.id && d.bytes == plan.drive.bytes &&
        d.model == plan.drive.model && d.bus == plan.drive.bus && d.partition == plan.drive.partition &&
        d.volume == plan.name && d.format == "JHFS+" && d.uuid == plan.drive.uuid &&
        d.mount == "/Volumes/" + plan.name && d.block == nil
    }
}
