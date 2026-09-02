import Foundation

let cal = Calendar.current
func at(_ h: Int, _ m: Int) -> Date {
    var c = cal.dateComponents([.year, .month, .day], from: Date())
    c.hour = h; c.minute = m; c.second = 0
    return cal.date(from: c)!
}
func dayStr(_ d: Date) -> String {
    let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; return f.string(from: d)
}
let today = dayStr(Date())
let s = Scheduler()

// 1) 添加 app 设 23:06，当前 23:10（已过）→ 触发
var r = Rule(appPath: "/Applications/X.app", appName: "X", hour: 23, minute: 6, enabled: true)
r.id = "SAME-ID"
let fired1  = s.shouldFire(r, now: at(23,10), today: today)
let fired1b = s.shouldFire(r, now: at(23,10), today: today)   // 同时间再查：去重

// 2) BUG 修复核心：用户「更改时间」到 23:15（id 不变），时间走到 23:16 → 应触发（旧 key 不锁死）
var r2 = r; r2.hour = 23; r2.minute = 15
let firedAfterChangeFuture = s.shouldFire(r2, now: at(23,16), today: today)

// 3) 改时间到「已过去」的 23:05（当前 23:10）→ 立即补触发
var r3 = r; r3.hour = 23; r3.minute = 5
let firedAfterChangePast = s.shouldFire(r3, now: at(23,10), today: today)

// 4) 边界：22:00 查 23:15 规则 → 未到不触发
let notYet = s.shouldFire(r2, now: at(22,0), today: today)

// 5) 跨天重置：不同 today → 可再触发
let firedNextDay = s.shouldFire(r2, now: at(23,16), today: "2099-01-01")

print("1) 首次 23:06(23:10查)触发:", fired1, "(期望 true)")
print("2) 同时间再去重:", fired1b, "(期望 false)")
print("3) 改到未来23:15(23:16查)触发:", firedAfterChangeFuture, "(期望 true，修复点)")
print("4) 改到过去23:05(23:10查)补触发:", firedAfterChangePast, "(期望 true)")
print("5) 22:00<23:15未到:", notYet, "(期望 false)")
print("6) 跨天重置可再触发:", firedNextDay, "(期望 true)")

// 7) 第一次添加不启动：今天 9:00 已过，add 时 suppressToday → 今天不触发，明天触发
var r4 = Rule(appPath: "/Applications/Y.app", appName: "Y", hour: 9, minute: 0, enabled: true)
r4.id = "NEW-ID"
s.suppressToday(r4)
let suppressedToday = s.shouldFire(r4, now: at(23,0), today: today)
let suppressedNextDay = s.shouldFire(r4, now: at(23,0), today: "2099-01-02")
print("7) 添加当天(9:00已过)抑制不触发:", suppressedToday, "(期望 false)")
print("8) 跨天后正常触发:", suppressedNextDay, "(期望 true)")

let ok = fired1 && !fired1b && firedAfterChangeFuture && firedAfterChangePast && !notYet && firedNextDay && !suppressedToday && suppressedNextDay
print(ok ? "ALL PASS ✅" : "FAIL ❌")
exit(ok ? 0 : 1)
