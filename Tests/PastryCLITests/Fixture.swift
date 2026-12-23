import Foundation

enum Fixture {
    /// The same shape the app writes: dates as seconds since 2001, ids as UUID strings.
    static func historyJSON(now: Date) -> Data {
        let board = "11111111-1111-1111-1111-111111111111"
        let json = """
            {"pinboards":[{"id":"\(board)","name":"Work","colorIndex":0}],
             "clips":[
               {"id":"AAAAAAAA-0000-0000-0000-000000000001","kind":"text","date":\(now.timeIntervalSinceReferenceDate - 60),
                "text":"SELECT u.id FROM users u\\nJOIN orders o","sourceAppName":"DataGrip","pinboardIDs":["\(board)"]},
               {"id":"BBBBBBBB-0000-0000-0000-000000000002","kind":"link","date":\(now.timeIntervalSinceReferenceDate - 7200),
                "text":"https://swift.org","linkTitle":"Swift","sourceAppName":"Safari"},
               {"id":"CCCCCCCC-0000-0000-0000-000000000003","kind":"text","date":\(now.timeIntervalSinceReferenceDate - 30),
                "text":"123456","sourceAppName":"Bank","expiresAt":\(now.timeIntervalSinceReferenceDate + 60)},
               {"id":"DDDDDDDD-0000-0000-0000-000000000004","kind":"image","date":\(now.timeIntervalSinceReferenceDate - 3 * 86400),
                "imageName":"shot.png","recognizedText":"Invoice total 42"}
             ]}
            """
        return Data(json.utf8)
    }
}
