import Std

/-!
# 第 14 週習題｜冰湖小車最短路徑

參考 ccc-lean/leanai 的 World.FrozenLake。自行實作確定型移動、BFS 與最短性證明。
在本目錄執行 lake exe icepath，或用 lean --run Main.lean。
-/

namespace IcePath

/-! ## 1. 固定 4 × 4 的格子世界 -/

/-- 座標從 0 開始。Fin 4 只容許 0、1、2、3。 -/
structure Cell where
  row : Fin 4
  col : Fin 4
  deriving DecidableEq, Repr

inductive Dir where
  | down | right | up | left
  deriving DecidableEq, Repr

abbrev Board := List Cell  -- 列出地圖上所有的洞

def start : Cell := ⟨0, 0⟩
def goal  : Cell := ⟨3, 3⟩
def lake : Board := [⟨1, 1⟩, ⟨1, 3⟩, ⟨2, 3⟩, ⟨3, 0⟩]
def detour : Board := ⟨2, 1⟩ :: lake
def sealedLake : Board := ⟨0, 1⟩ :: ⟨1, 0⟩ :: lake

def nextIndex (i : Fin 4) : Fin 4 := ⟨min (i.val + 1) 3, by omega⟩
def prevIndex (i : Fin 4) : Fin 4 := ⟨i.val - 1, by omega⟩

/-- 撞到邊界時留在原格。Nat 的減法在 0 截斷。 -/
def move (p : Cell) : Dir → Cell
  | .down  => { p with row := nextIndex p.row }
  | .right => { p with col := nextIndex p.col }
  | .up    => { p with row := prevIndex p.row }
  | .left  => { p with col := prevIndex p.col }

def terminal (b : Board) (p : Cell) : Bool := b.contains p || p == goal

/-- 掉進洞或已到終點後，往後所有動作都不改變位置。 -/
def step (b : Board) (p : Cell) (d : Dir) : Cell :=
  if terminal b p then p else move p d

def walk (b : Board) (p : Cell) : List Dir → Cell
  | [] => p
  | d :: ds => walk b (step b p d) ds

/-! ## 2. 廣度優先搜尋。每次取出佇列最前端的格子。 -/

structure Node where
  pos : Cell
  revPath : List Dir  -- 反向保存路徑，加入新動作用常數時間

def directions : List Dir := [.down, .right, .up, .left]

/-- 在入列時就記錄已發現的格子，避免重複入列，也排除洞。 -/
def enqueue (b : Board) (cur : Node)
    (acc : List Node × List Cell) (d : Dir) : List Node × List Cell :=
  let (queue, seen) := acc
  let p := step b cur.pos d
  if b.contains p || seen.contains p then acc
  else (queue ++ [⟨p, d :: cur.revPath⟩], p :: seen)

/-- fuel 限制取出節點的次數，不是限制一條路線的長度。 -/
def search (b : Board) : Nat → List Node → List Cell → Option (List Dir)
  | 0, _, _ => none
  | _ + 1, [], _ => none
  | n + 1, cur :: rest, seen =>
    if cur.pos == goal then some cur.revPath.reverse
    else
      let (queue, found) := directions.foldl (enqueue b cur) (rest, seen)
      search b n queue found

/-- 4 × 4 只有 16 個座標。每格至多入列一次，16 次取出已足夠。 -/
def bfs (b : Board) : Option (List Dir) :=
  if b.contains start || b.contains goal then none
  else search b 16 [⟨start, []⟩] [start]

/-! ## 3. 用 Lean 證明步數下限，再驗證這張地圖的 BFS 結果。 -/

/-- 終止位置具有吸收性。對任意長度的後續指令皆成立。 -/
theorem stays_terminal (b : Board) (p : Cell) (h : terminal b p = true)
    (ds : List Dir) : walk b p ds = p := by
  induction ds with
  | nil => rfl
  | cons d ds ih => simp [walk, step, h, ih]

/-- 在這張座標系中，起點的座標和為 0，終點為 6。 -/
def rank (p : Cell) : Nat := p.row.val + p.col.val

theorem one_step_bound (b : Board) (p : Cell) (d : Dir) :
    rank (step b p d) ≤ rank p + 1 := by
  unfold step
  split
  · omega
  · cases d <;> simp [move, rank, nextIndex, prevIndex] <;> omega

/-- 對指令串做歸納。每一步最多把座標和增加 1。 -/
theorem walk_bound (b : Board) (p : Cell) (ds : List Dir) :
    rank (walk b p ds) ≤ rank p + ds.length := by
  induction ds generalizing p with
  | nil => simp [walk]
  | cons d ds ih =>
    have first := one_step_bound b p d
    have rest := ih (step b p d)
    simp only [walk, List.length_cons]
    omega

/-- 這個下限對任何洞的位置和任何長度的指令串都成立。 -/
theorem at_least_six (b : Board) (ds : List Dir) (h : walk b start ds = goal) :
    6 ≤ ds.length := by
  have bound := walk_bound b start ds
  rw [h] at bound
  change 6 ≤ 0 + ds.length at bound
  simpa using bound

/-- 指定路線只用於核對結果，搜尋演算法不讀取這個值。 -/
def witness : List Dir := [.down, .down, .right, .down, .right, .right]

theorem bfs_result : bfs lake = some witness := by decide
theorem replay_ok : walk lake start witness = goal := by decide

/-- 本地圖的 BFS 回傳路線確實可達，且不比任何其他成功路線長。 -/
theorem bfs_shortest (ds : List Dir) (h : bfs lake = some ds) :
    walk lake start ds = goal ∧
    ∀ other : List Dir, walk lake start other = goal → ds.length ≤ other.length := by
  rw [bfs_result] at h
  cases h
  refine ⟨replay_ok, ?_⟩
  intro other success
  exact at_least_six lake other success

/-! ## 4. 操作介面與測試 -/

def letter : Dir → String
  | .down => "D" | .right => "R" | .up => "U" | .left => "L"

def parseDir : Char → Option Dir
  | 'D' => some .down | 'R' => some .right
  | 'U' => some .up   | 'L' => some .left
  | _ => none

def parse (s : String) : Option (List Dir) := s.toUpper.toList.mapM parseDir

def showCell (p : Cell) : String := s!"({p.row.val},{p.col.val})"

def outcome (b : Board) (p : Cell) : String :=
  if b.contains p then "掉進洞，獎勵 0"
  else if p == goal then "到達終點，獎勵 1"
  else "尚未到達終點，獎勵 0"

/-- 顯示實際執行的步數。若中途終止，就忽略剩下的指令。 -/
def replay (b : Board) (ds : List Dir) : IO Unit := do
  IO.println s!"指令  {String.join (ds.map letter)}"
  let mut p := start
  let mut n := 0
  let mut points := [showCell start]
  for d in ds do
    if terminal b p then break
    p := step b p d
    n := n + 1
    points := showCell p :: points
  IO.println ("座標  " ++ String.intercalate " → " points.reverse)
  IO.println s!"結果  {n} 步，{outcome b p}"
  if n < ds.length then IO.println s!"已忽略後續 {ds.length - n} 個指令。"

def plan (b : Board) : IO Unit := do
  match bfs b with
  | none => IO.println "無可行路徑。"
  | some ds => replay b ds

def checks : List (String × Bool) :=
  [ ("起點向上、向左不會越界", walk lake start [.up, .left] == start),
    ("右下邊界不會越界", move goal .down == goal && move goal .right == goal),
    ("空指令停在起點", walk lake start [] == start),
    ("DR 掉進第一個洞", walk lake start [.down, .right] == ⟨1, 1⟩),
    ("掉進洞後不能繼續走", walk lake start [.down, .right, .right, .down] == ⟨1, 1⟩),
    ("預設地圖找到 DDRDRR", bfs lake == some witness),
    ("回放成功，抵達後忽略後續指令", walk lake start (witness ++ [.left]) == goal),
    ("封住 (2,1) 後改走 RRDDDR",
      bfs detour == some [.right, .right, .down, .down, .down, .right]),
    ("起點兩個出口都封住，搜尋回傳 none", (bfs sealedLake).isNone),
    ("起點或終點是洞會回報無解", (bfs [start]).isNone && (bfs [goal]).isNone),
    ("可以讀取小寫指令", parse "ddrdrr" == some witness),
    ("拒絕未知的指令", (parse "DxR").isNone) ]

def testAll : IO UInt32 := do
  let mut passed := 0
  for (name, ok) in checks do
    if ok then
      passed := passed + 1
      IO.println ("[PASS] " ++ name)
    else
      IO.println ("[FAIL] " ++ name)
  IO.println s!"{passed}/{checks.length} 項測試通過"
  return if passed == checks.length then 0 else 1

end IcePath

open IcePath

def main (args : List String) : IO UInt32 := do
  match args with
  | [] =>
    IO.println "【冰湖小車】4 × 4，不打滑。座標為 (列,欄)，從 0 開始。"
    IO.println "D 下  R 右  U 上  L 左"
    IO.println "\n[1] 預設地圖，自動尋路"
    plan lake
    IO.println "\n[2] 嘗試直接向下再向右"
    replay lake [.down, .right]
    IO.println "\n[3] 新增洞 (2,1)，重新尋路"
    plan detour
    IO.println "\n[4] 封住起點的兩個出口"
    plan sealedLake
  | ["--test"] => return ← testAll
  | ["--help"] => IO.println "用法  lake exe icepath [--test | --help | DDRDRR]"
  | [commands] =>
    match parse commands with
    | some ds => replay lake ds
    | none =>
      IO.eprintln "指令只能包含 D、R、U、L，例如 DDRDRR。"
      return 2
  | _ =>
    IO.eprintln "請將所有動作合併為一個參數，例如 lake exe icepath DDRDRR"
    return 2
  return 0
