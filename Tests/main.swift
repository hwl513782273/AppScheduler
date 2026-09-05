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

// —— BUG 修复核心：重开 App（启动时刻=此刻，今天已过的规则）不应补触发 ——
// 规则 23:06，启动时刻 23:30（已过），now=23:30:05
let relaunchFire = Scheduler.dailyShouldFire(prev: at(23,30), now: at(23,30).addingTimeInterval(5),
                                            target: at(23,6), lastFiredDate: "", today: today)

// 正常运行中跨过目标时刻：prev 23:05:50, now 23:06:10 → 触发
let normalFire = Scheduler.dailyShouldFire(prev: at(23,5).addingTimeInterval(50), now: at(23,6).addingTimeInterval(10),
                                           target: at(23,6), lastFiredDate: "", today: today)

// 当天已触发过去重（lastFiredDate==today）→ 不重复触发
let dedup = Scheduler.dailyShouldFire(prev: at(23,5).addingTimeInterval(50), now: at(23,6).addingTimeInterval(10),
                                      target: at(23,6), lastFiredDate: today, today: today)

// 改时间到未来 23:15，跨过触发（旧 key 不锁死）
let changeFuture = Scheduler.dailyShouldFire(prev: at(23,14).addingTimeInterval(55), now: at(23,15).addingTimeInterval(5),
                                             target: at(23,15), lastFiredDate: "", today: today)

// 改时间到过去 23:05（now 23:10）：prev(23:10) > target(23:05) → 不补触发（避免重开全触发的有意行为）
let changePast = Scheduler.dailyShouldFire(prev: at(23,10), now: at(23,10).addingTimeInterval(5),
                                           target: at(23,5), lastFiredDate: "", today: today)

// —— 倒计时 ——
let base: TimeInterval = 1_000_000
// 启动后跨过 fireAt 触发
let cdFire = Scheduler.countdownShouldFire(prev: Date(timeIntervalSince1970: base - 3), now: Date(timeIntervalSince1970: base), fireAt: base - 1)
// 重开时 fireAt 已过（prev > fireAt）→ 不触发
let cdRelaunch = Scheduler.countdownShouldFire(prev: Date(timeIntervalSince1970: base), now: Date(timeIntervalSince1970: base + 5), fireAt: base - 10)
// 还没到时间（fireAt > now）→ 不触发
let cdNotYet = Scheduler.countdownShouldFire(prev: Date(timeIntervalSince1970: base), now: Date(timeIntervalSince1970: base + 1), fireAt: base + 10)

print("1) 重开不补触发(已过规则):", relaunchFire, "(期望 false)  ← BUG 修复点")
print("2) 运行会话跨过触发:", normalFire, "(期望 true)")
print("3) 当天去重:", dedup, "(期望 false)")
print("4) 改到未来时间触发:", changeFuture, "(期望 true)")
print("5) 改到过去不补触发:", changePast, "(期望 false)")
print("6) 倒计时跨过触发:", cdFire, "(期望 true)")
print("7) 倒计时过期重开不触发:", cdRelaunch, "(期望 false)")
print("8) 倒计时未到点不触发:", cdNotYet, "(期望 false)")

let ok = !relaunchFire && normalFire && !dedup && changeFuture && !changePast && cdFire && !cdRelaunch && !cdNotYet
print(ok ? "ALL PASS ✅" : "FAIL ❌")
exit(ok ? 0 : 1)
