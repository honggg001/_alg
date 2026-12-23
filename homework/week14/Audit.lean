import Main

/-!
# 進階驗證
先執行 lake build，再執行 lake env lean Audit.lean。
固定起點和終點為安全格，另外 14 格各有兩種可能，總計 2^14 張地圖。
本檔使用獨立的距離表做對照，並檢查 7 個定理的公理依賴。
-/

open IcePath
namespace Audit

/-- 以 4 * row + col 為格子編號，範圍為 0 到 15。第 0 與 15 格保留。 -/
def blocked (mask i : Nat) : Bool :=
  i != 0 && i != 15 && mask.testBit (i - 1)

def boardOf (mask : Nat) : Board :=
  (List.finRange 4).flatMap fun r =>
    (List.finRange 4).filterMap fun c =>
      if blocked mask (4 * r.val + c.val) then some ⟨r, c⟩ else none

def gap (i j : Nat) : Nat := max i j - min i j

/-- 只用編號的行列差建立鄰接關係，不呼叫主程式的 move 或 step。 -/
def edges : List (Nat × Nat) :=
  (List.range 16).flatMap fun i =>
    (List.range 16).filterMap fun j =>
      let near := gap (i / 4) (j / 4) + gap (i % 4) (j % 4) == 1
      if near then some (i, j) else none

/-- 從終點反向更新距離。16 代表無法到達，最短簡單路徑最多走 15 步。 -/
def referenceDistance (mask : Nat) : Option Nat := Id.run do
  let mut dist := (Array.replicate 16 16).set! 15 0
  for _ in [0:15] do
    let mut next := dist
    for (i, j) in edges do
      if !blocked mask i && dist[j]! + 1 < next[i]! then
        next := next.set! i (dist[j]! + 1)
    if next == dist then break
    dist := next
  return if dist[0]! == 16 then none else some dist[0]!

def verifyAll : IO Unit := do
  let mut reachable := 0
  let total := 2 ^ 14
  for mask in [0:total] do
    let b := boardOf mask
    let expected := referenceDistance mask
    let actual := bfs b
    if actual.map List.length != expected then
      throw (IO.userError s!"地圖 {mask} 的最短距離不符合參考結果")
    if let some ds := actual then
      if walk b start ds != goal then
        throw (IO.userError s!"地圖 {mask} 的路徑回放失敗")
      reachable := reachable + 1
  IO.println s!"{total} 張地圖全部通過。可達 {reachable} 張，無解 {total - reachable} 張。"

#eval verifyAll

end Audit

#print axioms IcePath.stays_terminal
#print axioms IcePath.one_step_bound
#print axioms IcePath.walk_bound
#print axioms IcePath.at_least_six
#print axioms IcePath.bfs_result
#print axioms IcePath.replay_ok
#print axioms IcePath.bfs_shortest
